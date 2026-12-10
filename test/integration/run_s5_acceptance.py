#!/usr/bin/env python3
"""Exact-revision consumer, strict typing, editor lifecycle and export acceptance."""
from __future__ import annotations

import argparse
import json
import subprocess
import tarfile
import tempfile
import uuid
from dataclasses import dataclass
from pathlib import Path

import run_s4_multiplayer as baseline
import distribution_check as distribution
import project_invariants
import seal_policy
from engine_cli import EDITOR_FLAG, IMPORT_FLAG
from s6_documentation import prepare_quickstart, prepare_damage, prepare_rpg
from s6_guide_acceptance import prepare_guides
from s6_memory_acceptance import run_memory

ROOT = baseline.ROOT

MAIN = """extends Node

const CueManager = preload("res://addons/GAS_Engine/managers/gameplay_cue_manager.gd")
var asc: AbilitySystemComponent = null

func _ready() -> void:
	var actor: Node = Node.new()
	add_child(actor)
	asc = AbilitySystemComponent.new()
	asc.attribute_sets = [ConsumerAttributes.new()]
	asc.share_attributes = true
	actor.add_child(asc)
	call_deferred("_exercise")

func _exercise() -> void:
	var effect: GameplayEffect = GameplayEffect.new()
	effect.policy = GameplayEffect.DurationPolicy.INSTANT
	var modifier: GameplayEffectModifier = GameplayEffectModifier.new()
	modifier.attribute_name = &"health"
	modifier.operation = GameplayEffectModifier.Operation.ADD
	var magnitude: GameplayScalableMagnitude = GameplayScalableMagnitude.new()
	magnitude.value = GameplayScalableFloat.new()
	magnitude.value.value = -30.0
	modifier.magnitude = magnitude
	effect.modifiers = [modifier]
	asc.apply_gameplay_effect(effect)
	var handle: GameplayAbilityHandle = asc.give_ability_script(preload("res://consumer_ability.gd"))
	var ok: bool = handle.is_valid() and is_equal_approx(asc.get_attribute_current(&"health"), 70.0)
	if ok:
		ok = asc.try_activate_ability_handle(handle).is_ok()
	asc.add_tag(&"Consumer.Live")
	ok = ok and asc.has_tag(&"Consumer.Live")
	asc.remove_tag(&"Consumer.Live")
	ok = ok and not asc.has_tag(&"Consumer.Live")
	ok = ok and GameplayRaycastRequest2D.new() != null and GameplayRaycastRequest3D.new() != null
	var manager: CueManager = get_node_or_null(^"/root/GameplayCueManager") as CueManager
	var cues_ok: bool = _exercise_cues(manager)
	print("S5_CUES_OK=", cues_ok)
	print("S5_CUE_REGISTRY_SOURCE=", FileAccess.file_exists("res://gas_engine/gameplay_cues.gd"))
	ok = ok and cues_ok
	print("S5_UNSELECTED_PRESENT=", ResourceLoader.exists("res://unselected_scene.tscn"))
	print("S5_CONSUMER_OK=", ok)
	asc.cleanup()
	get_tree().quit(0 if ok else 1)


func _exercise_cues(manager: CueManager) -> bool:
	if manager == null:
		return false
	var handler: GameplayCueParams = GameplayCueParams.for_target(&"Cue.Consumer.Handler.Child", self, self, 7.0)
	var scene: GameplayCueParams = GameplayCueParams.for_target(&"Cue.Consumer.Scene", self, self, 9.0)
	var blocked: GameplayCueParams = GameplayCueParams.for_target(&"Cue.Consumer.Handler.Blocked.Child", self, self, 1.0)
	manager.execute_cue(handler)
	manager.execute_cue(scene)
	manager.execute_cue(blocked)
	var handler_hits: int = get_meta(&"handler_hits", 0)
	var scene_hits: int = get_meta(&"scene_hits", 0)
	return handler_hits == 1 and scene_hits == 1 and handler.matched_cue_tag == &"Cue.Consumer.Handler" and scene.matched_cue_tag == &"Cue.Consumer.Scene" and blocked.matched_cue_tag == &""
"""
ABILITY = """extends GameplayAbility

func _activate_ability() -> bool:
	return true
"""
SCENE = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://consumer_main.gd" id="1"]

[node name="Consumer" type="Node"]
script = ExtResource("1")
"""
CUE_HANDLER = """extends GameplayCueHandler

func on_execute(params: GameplayCueParams) -> void:
	var count: int = params.target.get_meta(&"handler_hits", 0)
	params.target.set_meta(&"handler_hits", count + 1)
"""
CUE_SCENE_SCRIPT = """extends GameplayCueNotify

func executed(params: GameplayCueParams) -> void:
	var count: int = params.target.get_meta(&"scene_hits", 0)
	params.target.set_meta(&"scene_hits", count + 1)
"""
CUE_SCENE = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://consumer_cue_scene.gd" id="1"]

[node name="ConsumerCue" type="Node"]
script = ExtResource("1")
auto_destroy = false
"""
CUE_REGISTRY = """@tool
class_name GameplayCues

const BINDINGS: Dictionary[StringName, PackedScene] = {
	&"Cue.Consumer.Scene": preload("res://consumer_cue_scene.tscn"),
}
const HANDLERS: Dictionary[StringName, Script] = {
	&"Cue.Consumer.Handler": preload("res://consumer_cue_handler.gd"),
}
const OVERRIDE_PARENT: Array[StringName] = [
	&"Cue.Consumer.Handler.Blocked",
]
"""
DRIVER = """@tool
extends EditorPlugin

const GAS: String = "GAS_Engine"
const SINGLETON: String = "GameplayCueManager"
const SETTING: String = "autoload/" + SINGLETON
const PATH: String = "res://addons/GAS_Engine/managers/gameplay_cue_manager.gd"
const MANUAL: String = "*" + PATH
const OWNER: String = GASEngineProjectSettings.PROJECT_SETTINGS_NAME_INTERNAL_CUE_MANAGER_OWNED

func _enter_tree() -> void:
	call_deferred("_exercise")

func _exercise() -> void:
	while EditorInterface.get_resource_filesystem().is_scanning():
		await get_tree().process_frame
	var count: int = _load_scripts("res://addons/" + GAS)
	print("S5_STRICT_SCRIPTS=", count)
	var expected: String = "*" + ResourceUID.path_to_uid(PATH)
	var ok: bool = _checkpoint("manual-initial", count > 0 and _manual_identity(expected) and not _owned())
	EditorInterface.set_plugin_enabled(GAS, true)
	await get_tree().process_frame
	ok = _checkpoint("manual-enabled", EditorInterface.is_plugin_enabled(GAS) and _manual_identity(expected) and not _owned()) and ok
	EditorInterface.set_plugin_enabled(GAS, false)
	await get_tree().process_frame
	ok = _checkpoint("manual-disabled", not EditorInterface.is_plugin_enabled(GAS) and _manual_identity(expected) and not _owned()) and ok
	# Switch from a manual singleton to plugin ownership. Godot 4.7.2
	# writes the canonical resource UID when it adds an autoload.
	remove_autoload_singleton(SINGLETON)
	ok = _checkpoint("manual-removed", not ProjectSettings.has_setting(SETTING)) and ok
	EditorInterface.set_plugin_enabled(GAS, true)
	await get_tree().process_frame
	var registered: String = ProjectSettings.get_setting(SETTING, "")
	ok = _checkpoint("owned-enabled", EditorInterface.is_plugin_enabled(GAS) and registered == expected and _owned()) and ok
	EditorInterface.set_plugin_enabled(GAS, false)
	await get_tree().process_frame
	ok = _checkpoint("owned-disabled", not EditorInterface.is_plugin_enabled(GAS) and not ProjectSettings.has_setting(SETTING) and not _owned()) and ok
	if not ProjectSettings.has_setting(SETTING):
		add_autoload_singleton(SINGLETON, PATH)
	var restored: String = ProjectSettings.get_setting(SETTING, "")
	ok = _checkpoint("manual-restored", restored == expected and not _owned()) and ok
	print("S5_PLUGIN_OK=", ok)
	get_tree().quit(0 if ok else 1)

func _manual_identity(expected: String) -> bool:
	var configured: String = ProjectSettings.get_setting(SETTING, "")
	return configured == MANUAL or configured == expected


func _owned() -> bool:
	return ProjectSettings.get_setting(OWNER, false)


func _checkpoint(name: String, passed: bool) -> bool:
	print("S5_PLUGIN_CHECK=", name, " pass=", passed, " autoload=", ProjectSettings.get_setting(SETTING, ""), " owned=", _owned())
	return passed


func _load_scripts(directory: String) -> int:
	var folder: DirAccess = DirAccess.open(directory)
	if folder == null:
		return -1
	var count: int = 0
	for child: String in folder.get_directories():
		var found: int = _load_scripts(directory.path_join(child))
		if found < 0:
			return -1
		count += found
	for name: String in folder.get_files():
		if not name.ends_with(".gd"):
			continue
		var script: GDScript = ResourceLoader.load(directory.path_join(name)) as GDScript
		if script == null:
			return -1
		count += 1
	return count
"""
DRIVER_CFG = """[plugin]
name="S5 acceptance driver"
description="Temporary consumer lifecycle test"
author="GAS"
version="1"
script="driver.gd"
"""


@dataclass(frozen=True)
class StepPolicy:
    expected: str = ""
    timeout: int = 300
    exact_markers: tuple[str, ...] = ()


class Acceptance:
    def __init__(self, godot: str, evidence: Path) -> None:
        self.godot = godot
        self.evidence = evidence
        self.steps: list[dict] = []

    def execute(self, name: str, cwd: Path, command: list[str],
                policy: StepPolicy = StepPolicy()) -> bool:
        log = self.evidence / (name + ".log")
        engine_log = self.evidence / (name + ".engine.log")
        separator = command.index("--") if "--" in command else len(command)
        command = [*command[:separator], "--log-file", str(engine_log), *command[separator:]]
        code = -1
        faults: list[str] = []
        try:
            with log.open("wb") as output:
                result = subprocess.run(command, cwd=cwd, stdout=output,
                                        stderr=subprocess.STDOUT, timeout=policy.timeout)
            code = result.returncode
        except (OSError, subprocess.TimeoutExpired) as error:
            faults.append(str(error))
        content = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
        if engine_log.is_file():
            content += "\n" + engine_log.read_text(encoding="utf-8", errors="replace")
        faults.extend(baseline.log_faults(content, suite=False))
        if code != 0:
            faults.append("nonzero exit: " + str(code))
        if not content.strip() or (policy.expected and policy.expected not in content):
            faults.append("missing positive execution evidence")
        for marker in policy.exact_markers:
            if marker not in content.splitlines():
                faults.append("missing exact execution marker: " + marker)
        if "no export template" in content.lower():
            faults.append("export templates missing; certification refused")
        if any(line.strip().startswith("ERROR:") for line in content.splitlines()):
            faults.append("Godot error diagnostic")
        self.steps.append({"name": name, "exit_code": code, "log": log.name,
                           "verdict": "FAIL" if faults else "PASS", "faults": faults})
        print(name + ": " + self.steps[-1]["verdict"], flush=True)
        if faults:
            print(content, flush=True)
        return not faults

    def engine(self, name: str, project: Path, flags: list[str],
               policy: StepPolicy = StepPolicy()) -> bool:
        command = [self.godot, "--headless", "--path", str(project), *flags]
        return self.execute(name, project, command, policy)

    def require(self, name: str, condition: bool, detail: str) -> bool:
        self.steps.append({"name": name, "verdict": "PASS" if condition else "FAIL",
                           "faults": [] if condition else [detail]})
        return condition


def configure_selected_export(project: Path) -> None:
    """Adapt only the scratch consumer; the sealed distribution tool stays unchanged."""
    presets = project / "export_presets.cfg"
    source = presets.read_text(encoding="utf-8")
    selected = ('export_filter="scenes"\n'
                'export_files=PackedStringArray("res://main.tscn")\n'
                'include_filter=""')
    if source.count(selected) != 1:
        raise ValueError("S5 selected export preset does not match the sealed baseline")
    configured = selected.replace('include_filter=""',
                                  'include_filter="addons/GAS_Engine/*, gas_engine/*, consumer_*.gd"')
    configured = configured.replace('PackedStringArray("res://main.tscn")',
                                    'PackedStringArray("res://main.tscn", "res://consumer_cue_scene.tscn")')
    presets.write_text(source.replace(selected, configured, 1), encoding="utf-8", newline="\n")


def prepare_consumer(snapshot: Path, project: Path) -> str:
    distribution.ROOT = snapshot
    project.mkdir()
    distribution.consumer_project(project)
    configure_selected_export(project)
    config = distribution.PROJECT_GODOT.replace(
        'config/name="GAS_Engine consumer"',
        'config/name="GAS_Engine consumer"\nrun/main_scene="res://main.tscn"',
    )
    config += "\n[debug]\n\n" + "\n".join(project_invariants.STRICT_WARNING_LINES) + "\n"
    config = config.replace(project_invariants.EXCLUDE_ADDONS_LINE,
                            "gdscript/warnings/exclude_addons=false")
    for name, source in (("consumer_main.gd", MAIN), ("consumer_ability.gd", ABILITY),
                         ("main.tscn", SCENE), ("unselected_scene.tscn", distribution.MAIN_SCENE)):
        (project / name).write_text(source, encoding="utf-8")
    (project / "gas_engine").mkdir()
    (project / "gas_engine" / "gameplay_cues.gd").write_text(CUE_REGISTRY, encoding="utf-8")
    for name, source in (("consumer_cue_handler.gd", CUE_HANDLER),
                         ("consumer_cue_scene.gd", CUE_SCENE_SCRIPT),
                         ("consumer_cue_scene.tscn", CUE_SCENE)):
        (project / name).write_text(source, encoding="utf-8")
    (project / "project.godot").write_text(config, encoding="utf-8")
    # The legacy scene-tree smoke is not the launched artifact's entry point.
    (project / "smoke.gd").unlink()
    return config


def plugin_lifecycle(check: Acceptance, project: Path, config: str) -> bool:
    driver = project / "addons" / "s5_driver"
    driver.mkdir()
    (driver / "plugin.cfg").write_text(DRIVER_CFG, encoding="utf-8")
    (driver / "driver.gd").write_text(DRIVER, encoding="utf-8")
    configured = config + '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/s5_driver/plugin.cfg")\n'
    (project / "project.godot").write_text(configured, encoding="utf-8")
    ran = check.engine("plugin-lifecycle", project, [EDITOR_FLAG], StepPolicy("S5_PLUGIN_OK=true"))
    logs = [(check.evidence / ("plugin-lifecycle" + suffix))
            for suffix in (".log", ".engine.log")]
    count = sum(1 for path in (project / distribution.ADDON).rglob("*.gd"))
    exact = "S5_STRICT_SCRIPTS=" + str(count)
    complete = count > 0 and any(
        exact in log.read_text(encoding="utf-8", errors="replace").splitlines()
        for log in logs if log.is_file()
    )
    return check.require("strict-script-coverage", complete,
                         "not every shipped script was loaded in strict editor mode") and ran


def exports(check: Acceptance, project: Path) -> bool:
    good = True
    for preset in ("AllResources", "SelectedScenes"):
        binary = project / distribution.EXPORT_DIR / (preset + ".exe")
        exported = check.engine("export-" + preset, project,
                                ["--export-release", preset, str(binary)], StepPolicy(timeout=600))
        pck = binary.with_suffix(".pck")
        exists = binary.is_file() and binary.stat().st_size > 0 and pck.is_file() and pck.stat().st_size > 0
        files_ok = check.require("artifact-" + preset, exists, "executable or PCK absent/empty")
        launched = False
        if exported and files_ok:
            expected = "S5_UNSELECTED_PRESENT=" + str(preset == "AllResources").lower()
            launched = check.execute("launch-" + preset, binary.parent,
                                     [str(binary), "--headless"],
                                     StepPolicy("S5_CONSUMER_OK=true", 90, (expected, "S5_CUES_OK=true", "S5_CUE_REGISTRY_SOURCE=false")))
        good = good and exported and files_ok and launched
    return good


def run(godot: str, directory: Path) -> dict:
    head = baseline.git("rev-parse", "HEAD")
    check = Acceptance(godot, directory)
    faults = baseline.preflight()
    runner = Path(__file__).resolve().relative_to(ROOT).as_posix()
    if baseline.git("diff", "HEAD", "--", runner):
        faults.append("S5 runner is modified")
    source_status = baseline.checkout_status(ROOT)
    if not faults:
        try:
            with tempfile.TemporaryDirectory(prefix="gas-s5-") as scratch:
                workspace = Path(scratch)
                archive = workspace / "source.tar"
                subprocess.run(["git", "archive", "--format=tar", "--output=" + str(archive), head],
                               cwd=ROOT, check=True)
                snapshot = workspace / "source"
                snapshot.mkdir()
                with tarfile.open(archive) as bundle:
                    bundle.extractall(snapshot, filter="data")
                seal_policy.check(snapshot, faults)
                if not faults:
                    consumer = workspace / "consumer"
                    config = prepare_consumer(snapshot, consumer)
                    if check.engine("strict-cold-import", consumer, [EDITOR_FLAG, IMPORT_FLAG], StepPolicy("Godot Engine")):
                        # Godot may normalize project settings on import. Keep
                        # the authored strict warning contract on the next run.
                        (consumer / "project.godot").write_text(config, encoding="utf-8")
                        check.engine("headless-consumer", consumer, [], StepPolicy("S5_CONSUMER_OK=true", exact_markers=("S5_CUES_OK=true", "S5_CUE_REGISTRY_SOURCE=true")))
                        # Lifecycle is run in a separate scratch consumer, so
                        # the export artifacts cannot include the driver.
                        lifecycle = workspace / "lifecycle"
                        lifecycle_config = prepare_consumer(snapshot, lifecycle)
                        if check.engine("lifecycle-import", lifecycle, [EDITOR_FLAG, IMPORT_FLAG], StepPolicy("Godot Engine")):
                            plugin_lifecycle(check, lifecycle, lifecycle_config)
                        exports(check, consumer)
                        run_memory(check, snapshot, workspace, prepare_consumer, StepPolicy)
                        documentation_cases = (
                            ("documented-quickstart", prepare_quickstart, ("S6_QUICKSTART_OK=true", "Activation: SUCCESS", "Targets applied: 1; rejected: 0")),
                            ("documented-damage", prepare_damage, ("S6_DOCUMENTED_DAMAGE_OK=true", "S6_DAMAGE_CRITICALS=4", "S6_DAMAGE_DEATHS=1")),
                            ("documented-rpg", prepare_rpg, ("S6_DOCUMENTED_RPG_OK=true", "S6_RPG_DOWNS=1", "S6_RPG_TURNS=3")),
                            ("documented-guides", prepare_guides, ("S6_DOCUMENTED_GUIDES_OK=true", "S6_GUIDE_MISSING_HEALTH=60", "S6_GUIDE_WEAPON_HEALTH=77", "S6_GUIDE_NULL_TASK_CANCELLED=true")),
                        )
                        for name, prepare, markers in documentation_cases:
                            documented = workspace / name
                            authored_config = prepare_consumer(snapshot, documented)
                            prepare(snapshot, documented, check.evidence)
                            if check.engine(name + "-import", documented, [EDITOR_FLAG, IMPORT_FLAG], StepPolicy("Godot Engine")):
                                (documented / "project.godot").write_text(authored_config, encoding="utf-8")
                                check.engine(name + "-run", documented, [], StepPolicy(markers[0], exact_markers=markers))
        except (OSError, RuntimeError, ValueError, subprocess.SubprocessError, tarfile.TarError) as error:
            faults.append(str(error))
    required = {"strict-cold-import", "headless-consumer", "lifecycle-import", "plugin-lifecycle", "strict-script-coverage"}
    required.update({"memory-import", "memory-batch", "memory-interleaved"})
    required.update({"documented-quickstart-import", "documented-quickstart-run",
                     "documented-damage-import", "documented-damage-run",
                     "documented-rpg-import", "documented-rpg-run",
                     "documented-guides-import", "documented-guides-run"})
    for preset in ("AllResources", "SelectedScenes"):
        required.update({prefix + preset for prefix in ("export-", "artifact-", "launch-")})
    completed = {step["name"] for step in check.steps if step["verdict"] == "PASS"}
    faults.extend("required stage not passed: " + stage for stage in sorted(required - completed))
    if baseline.git("rev-parse", "HEAD") != head:
        faults.append("source HEAD changed")
    if baseline.checkout_status(ROOT) != source_status:
        faults.append("source worktree changed")
    return {"head": head, "verdict": "FAIL" if faults else "PASS",
            "steps": check.steps, "faults": faults,
            "source_checkout_changes": source_status.splitlines()}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot")
    args = parser.parse_args()
    directory = ROOT / "artifacts" / "gates" / "full" / ("s5-" + uuid.uuid4().hex)
    directory.mkdir(parents=True)
    try:
        godot = baseline.find_godot(args.godot)
        receipt = run(godot, directory)
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        receipt = {"verdict": "FAIL", "faults": [str(error)], "steps": []}
    (directory / "receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print(json.dumps(receipt, indent=2), flush=True)
    print("S5_ACCEPTANCE_" + receipt["verdict"], directory, flush=True)
    return 0 if receipt["verdict"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
