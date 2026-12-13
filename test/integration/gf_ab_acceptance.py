"""Same-runner, same-workload GF performance A/B on isolated exact revisions."""
from __future__ import annotations

import hashlib
import json
import math
import platform
import subprocess
import tarfile
from pathlib import Path

from engine_cli import EDITOR_FLAG, IMPORT_FLAG
from gf_api_inventory import compare_inventory

BASELINE = "d8a71a3034f1284b5c6563f5d9140a553a9b5f1f"
SAMPLES_PER_BLOCK = 51
SCALES = (10, 100, 1000)
WORKLOADS = (
    "components", "effects", "tag_lookups", "recomposition",
    "passive_reevaluation", "targeting_queries", "network_serialization",
    "effect_retirement", "grant_retirement", "passive_with_manual_crowd",
    "targeted_task_retirement",
)
FIXTURE_FILES = (
    "project.godot",
    "test/perf/scenarios/gameplay_perf_scenarios.gd",
    "test/perf/godot/gameplay_perf_probe.gd",
    "test/fixtures/asc_fixture.gd",
    "test/fixtures/test_attribute_set.gd",
    "test/fixtures/test_effect_factory.gd",
    "test/fixtures/test_ability_factory.gd",
    "test/fixtures/probe_ability.gd",
    "test/fixtures/task_probe_ability.gd",
)
BLOCKS = ("baseline-a", "candidate-a", "candidate-b", "baseline-b")
REQUIRED_AB_STAGES = {
    "gf-ab-fixtures", "gf-ab-baseline-import", "gf-ab-candidate-import",
    "gf-ab-evidence", "gf-api-inventory",
    *("gf-ab-" + name for name in BLOCKS),
}

DRIVER = """extends SceneTree

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const Factory = preload("res://test/fixtures/test_effect_factory.gd")
const Grants = preload("res://test/fixtures/test_ability_factory.gd")
const Probe = preload("res://test/fixtures/probe_ability.gd")
const TaskProbe = preload("res://test/fixtures/task_probe_ability.gd")
const SAMPLE_COUNT: int = 51
const GENERAL: Array[String] = [
	"components", "effects", "tag_lookups", "recomposition",
	"passive_reevaluation", "targeting_queries", "network_serialization",
]
const EXTRA: Array[String] = [
	"effect_retirement", "grant_retirement", "passive_with_manual_crowd",
	"targeted_task_retirement",
]
const MANUAL: StringName = &"Ability.Manual"
const REQUIRED: StringName = &"Status.Ready"
var subject: ASCFixture = null
var faults: int = 0


func _initialize() -> void:
	call_deferred("_measure")


func _measure() -> void:
	var rows: Array[Dictionary] = []
	for scale: int in GameplayPerfScenarios.SCALES:
		for workload: String in GENERAL:
			var scenarios: GameplayPerfScenarios = GameplayPerfScenarios.on(root)
			_record(rows, workload, scale, Callable(scenarios, workload).bind(scale), scenarios.clean)
			if not scenarios.built.is_empty():
				faults += 1
		for workload: String in EXTRA:
			_record(rows, workload, scale, Callable(self, workload).bind(scale), _clean)
	var receipt: FileAccess = FileAccess.open("res://gf_ab_receipt.json", FileAccess.WRITE)
	if receipt == null:
		faults += 1
	else:
		receipt.store_string(JSON.stringify(rows))
		receipt.close()
	print("GF_AB_FAULTS=", faults)
	print("GF_AB_OK=", faults == 0)
	quit(0 if faults == 0 else 1)


func _record(rows: Array[Dictionary], workload: String, scale: int, prepare: Callable, clean: Callable) -> void:
	var warmup: Callable = prepare.call()
	warmup.call()
	warmup = Callable()
	clean.call()
	var result: GameplayPerfProbe = GameplayPerfProbe.measure_isolated(prepare, clean, SAMPLE_COUNT)
	if result.runs() != SAMPLE_COUNT or result.at(50.0) <= 0.0:
		faults += 1
	rows.append({
		"workload": workload, "scale": scale, "samples_us": result.samples.duplicate(),
		"object_delta": result.object_delta(),
		"static_delta": result.memory_after - result.memory_before,
	})


func _fixture() -> void:
	subject = Fixture.create("GFAB")
	root.add_child(subject.owner)
	subject.asc.set_process(false)


func _clean() -> void:
	if subject != null:
		subject.destroy()
		subject = null


func effect_retirement(scale: int) -> Callable:
	_fixture()
	var handles: Array[GameplayEffectHandle] = []
	var definition: GameplayEffect = Factory.infinite([])
	for _index: int in scale:
		var active: ActiveGameplayEffect = Factory.apply(subject.asc, definition)
		if active == null:
			faults += 1
		else:
			handles.append(active.handle)
	return func() -> void:
		for handle: GameplayEffectHandle in handles:
			if not subject.asc.remove_active_effect_by_handle(handle):
				faults += 1
		if handles.size() != scale or not subject.asc.get_active_effects().is_empty():
			faults += 1


func grant_retirement(scale: int) -> Callable:
	_fixture()
	var handles: Array[GameplayAbilityHandle] = []
	for _index: int in scale:
		var spec: GameplayAbilitySpec = Grants.give(subject.asc, Probe.build(MANUAL))
		if spec == null:
			faults += 1
		else:
			handles.append(spec.handle)
	return func() -> void:
		for handle: GameplayAbilityHandle in handles:
			if not subject.asc.remove_ability_handle(handle):
				faults += 1
		if handles.size() != scale or not subject.asc.get_ability_specs().is_empty():
			faults += 1


func passive_with_manual_crowd(scale: int) -> Callable:
	_fixture()
	for _index: int in scale:
		if Grants.give(subject.asc, Probe.build(MANUAL)) == null:
			faults += 1
	var definition: ProbeAbility = Probe.build(&"Ability.PassiveWaits")
	definition.activation_policy = GameplayAbility.ActivationPolicy.PASSIVE
	var expression: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
	expression.operator = GameplayTagQueryExpression.Operator.ANY
	expression.tags = [REQUIRED]
	var query: GameplayTagQuery = GameplayTagQuery.new()
	query.root = expression
	definition.activation_required_query = query
	var spec: GameplayAbilitySpec = Grants.give(subject.asc, definition)
	if spec == null:
		faults += 1
		return func() -> void:
			pass
	var probe: ProbeAbility = spec.per_actor_instance as ProbeAbility
	return func() -> void:
		subject.asc.add_tag(REQUIRED)
		subject.asc.remove_tag(REQUIRED)
		if probe == null or probe.activations != 1:
			faults += 1


func targeted_task_retirement(scale: int) -> Callable:
	_fixture()
	var first: GameplayAbilitySpec = Grants.give(subject.asc, TaskProbe.build(&"Ability.TaskProbe"))
	var second: GameplayAbilitySpec = Grants.give(subject.asc, TaskProbe.build(&"Ability.Other"))
	if first == null or second == null:
		faults += 1
		return func() -> void:
			pass
	var selected: TaskProbeAbility = first.per_actor_instance as TaskProbeAbility
	var other: TaskProbeAbility = second.per_actor_instance as TaskProbeAbility
	if selected == null or other == null:
		faults += 1
		return func() -> void:
			pass
	for _index: int in scale:
		other.register_loose_task()
	var task: GameplayAbilityTask = selected.register_loose_task()
	return func() -> void:
		if not subject.asc.remove_ability_handle(first.handle):
			faults += 1
		if task == null or not task.is_finished() or subject.asc.ability_runtime.tasks.active_count() != scale:
			faults += 1
"""


def extract_revision(root: Path, workspace: Path, label: str, revision: str) -> Path:
    project = workspace / ("gf-ab-" + label)
    project.mkdir()
    archive = workspace / ("gf-ab-" + label + ".tar")
    subprocess.run(
        ["git", "archive", "--format=tar", "--output=" + str(archive), revision],
        cwd=root, check=True,
    )
    with tarfile.open(archive) as bundle:
        bundle.extractall(project, filter="data")
    archive.unlink()
    return project


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def validate_rows(rows: list[dict]) -> dict[tuple[str, int], dict]:
    expected = {(name, scale) for name in WORKLOADS for scale in SCALES}
    indexed = {}
    for row in rows:
        key = (row["workload"], row["scale"])
        samples = row["samples_us"]
        if (key in indexed or len(samples) != SAMPLES_PER_BLOCK
                or any(not isinstance(value, (int, float)) or not math.isfinite(value)
                       or value < 0 for value in samples)
                or sorted(samples)[len(samples) // 2] <= 0):
            raise ValueError("invalid GF A/B sample: " + str(key))
        indexed[key] = row
    if set(indexed) != expected:
        raise ValueError("incomplete GF A/B workload matrix")
    return indexed


def percentiles(values: list[float]) -> dict:
    ordered = sorted(values)
    return {f"p{p}_us": ordered[math.ceil(len(ordered) * p / 100) - 1]
            for p in (50, 95, 99)}


def compare_blocks(blocks: dict) -> list[dict]:
    output = []
    for name in WORKLOADS:
        for scale in SCALES:
            key = (name, scale)
            row = {"workload": name, "scale": scale}
            for revision in ("baseline", "candidate"):
                measurements = [blocks[revision + "-" + suffix][key] for suffix in ("a", "b")]
                samples = [value for item in measurements for value in item["samples_us"]]
                row[revision] = {
                    "samples_us": samples, **percentiles(samples),
                    "object_deltas": [item["object_delta"] for item in measurements],
                    "static_deltas": [item["static_delta"] for item in measurements],
                    "block_percentiles": [percentiles(item["samples_us"]) for item in measurements],
                }
            row["p50_baseline_over_candidate"] = (
                row["baseline"]["p50_us"] / row["candidate"]["p50_us"]
            )
            row["block_ratios"] = {
                key: [row["candidate"]["block_percentiles"][index][key] /
                      row["baseline"]["block_percentiles"][index][key]
                      for index in range(2)]
                for key in ("p50_us", "p95_us", "p99_us")
            }
            output.append(row)
    return output


def run_ab(check, workspace: Path, root: Path, head: str, policy) -> None:
    projects = {label: extract_revision(root, workspace, label, revision)
                for label, revision in (("baseline", BASELINE), ("candidate", head))}
    old, new = projects["baseline"], projects["candidate"]
    fixture_hashes = {name: {label: sha256(project / name)
                             for label, project in projects.items()}
                      for name in FIXTURE_FILES}
    matched = all(row["baseline"] == row["candidate"] for row in fixture_hashes.values())
    if not check.require("gf-ab-fixtures", matched, "A/B fixture or project source differs"):
        return
    api = compare_inventory(old, new)
    api["baseline_revision"], api["candidate_revision"] = BASELINE, head
    (check.evidence / "gf-api-inventory.json").write_text(json.dumps(api, indent=2) + "\n", encoding="utf-8")
    check.require("gf-api-inventory", api["candidate_script_count"] > 0,
                  "empty declaration inventory")
    for label, project in projects.items():
        config = project / "project.godot"
        original = config.read_bytes()
        (project / "gf_ab_driver.gd").write_text(DRIVER, encoding="utf-8", newline="\n")
        imported = check.engine("gf-ab-" + label + "-import", project,
                                [EDITOR_FLAG, IMPORT_FLAG], policy("Godot Engine", timeout=600))
        config.write_bytes(original)
        if not imported:
            return
    blocks = {}
    for name in BLOCKS:
        project = projects[name.split("-", 1)[0]]
        receipt = project / "gf_ab_receipt.json"
        receipt.unlink(missing_ok=True)
        if not check.engine("gf-ab-" + name, project, ["-s", "res://gf_ab_driver.gd"],
                            policy("GF_AB_OK=true", timeout=1200,
                                   exact_markers=("GF_AB_OK=true", "GF_AB_FAULTS=0"))):
            return
        blocks[name] = validate_rows(json.loads(receipt.read_text(encoding="utf-8")))
    rows = compare_blocks(blocks)
    payload = {
        "baseline": BASELINE, "candidate": head, "runner": platform.platform(),
        "processor": platform.processor(), "order": BLOCKS,
        "engine": check.godot, "driver_sha256": hashlib.sha256(DRIVER.encode()).hexdigest(),
        "fixture_hashes": fixture_hashes, "rows": rows,
        "scope": "same-runner observations; no machine-specific wall-clock threshold",
    }
    (check.evidence / "gf-controlled-ab.json").write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    check.require("gf-ab-evidence", len(rows) == len(WORKLOADS) * len(SCALES),
                  "incomplete controlled A/B evidence")
