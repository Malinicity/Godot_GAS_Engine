#!/usr/bin/env python3
"""S6 exact-checkout inventory; no report cap and no automatic dead-code deletion."""
from __future__ import annotations

import collections
import dataclasses
import fnmatch
import importlib.util
import json
import os
import posixpath
import re
import subprocess
import sys
import time
from pathlib import Path
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
BASELINE = "23548f0b91bd01f3deafba6ccbd88678d954b5c9"
OUT = ROOT / "artifacts" / "gates" / "full" / "s6-quality"
GATES = ROOT / "tooling" / "gates"
sys.path.insert(0, str(GATES))

from run_gate import BY_NAME, invocation  # noqa: E402
from lib.gdscript_lexing import mask_source  # noqa: E402
from s6_source_review import behavioral_packets, facade_inventory  # noqa: E402
from s6_documentation import documentation_examples  # noqa: E402
from s6_strong_review import review_pairs, strong_review  # noqa: E402
from s6_guide_acceptance import mark_guide_inventory
from s6_residual_review import residual_runtime_review, test_pair_packet  # noqa: E402

SOURCE_SUFFIXES = frozenset({".gd", ".tscn", ".tres", ".godot", ".py", ".cfg", ".json", ".yml", ".yaml"})
OWN_ADDON = "addons/GAS_Engine/"
TEST_PREFIX = "test/"
VENDOR = "addons/gut/"
LICENSES = ("LICENSE", "COMMERCIAL-LICENSE.md", "THIRD_PARTY.md", "addons/gut/LICENSE.md")
CLASS_DECL = re.compile(r"(?m)^class_name\s+([A-Za-z_]\w*)\b")
TOKEN = re.compile(r"\b[A-Za-z_]\w*\b")
RESOURCE = re.compile(r"res://([A-Za-z0-9_./-]+)")
MARKDOWN_LINK = re.compile(r"\]\(([^)\s]+)\)")
IMPORT_SOURCE = re.compile(r'^source_file="res://([^"]+)"', re.MULTILINE)


def git(*args: str) -> str:
    return subprocess.check_output(
        ["git", *args], cwd=ROOT, encoding="utf-8",
    )


def load_duplication_gate():
    spec = importlib.util.spec_from_file_location("s6_duplication_gate", GATES / "duplication-gate.py")
    if spec is None or spec.loader is None:
        raise RuntimeError("canonical duplication module unavailable")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def scope(path: str) -> str:
    if path.startswith(OWN_ADDON):
        return "runtime"
    if path.startswith(TEST_PREFIX):
        return "test"
    return "other"


def classify(finding: dict) -> dict:
    left = finding["left"].split(":", 1)[0]
    right = finding["right"].split(":", 1)[0]
    # Classification is routing evidence, not a semantic equivalence judgement.
    bucket = "/".join(sorted((scope(left), scope(right))))
    return {**finding, "scope": bucket, "same_file": left == right,
            "semantic_disposition": "requires_review"}


def duplication_inventory() -> dict:
    gate = load_duplication_gate()
    args = gate.build_parser().parse_args(invocation(BY_NAME["duplication"], OUT)[2:])
    config = gate.build_config(args)
    started = time.perf_counter()
    units, issues, files_scanned = gate.extract_units(config)
    # The upper bound on unordered unit pairs removes only the report cap.
    # Keep the exact canonical feature selection and matching thresholds.
    max_pairs = max(1, len(units) * (len(units) - 1) // 2)
    config = dataclasses.replace(config, policy=dataclasses.replace(config.policy, max_pairs=max_pairs))
    comparison = gate.duplication_matching.compare(units, config.policy)
    result = gate.ScanResult(units, comparison, issues, files_scanned)
    report = gate.json_payload(result, config, time.perf_counter() - started)
    report["files_scanned"] = files_scanned
    report["findings"] = [classify(item) for item in report["findings"]]
    report["scope_counts"] = dict(collections.Counter(item["scope"] for item in report["findings"]))
    report["kind_counts"] = dict(collections.Counter(item["kind"] for item in report["findings"]))
    report["candidate_selection"] = "canonical shingle selection; no output cap"
    return report


def documentation_inventory(paths: list[str]) -> dict:
    tracked = set(paths)
    directories = {str(Path(path).parent).replace("\\", "/") for path in paths}
    links_checked = 0
    unresolved = []
    missing_asset_sources = []
    for path in paths:
        if path.endswith(".import"):
            source = (ROOT / path).read_text(encoding="utf-8")
            for asset in IMPORT_SOURCE.findall(source):
                if asset not in tracked:
                    missing_asset_sources.append({"import": path, "source": asset})
        if not path.endswith(".md") or not path.startswith(("documentation/", "examples/")):
            continue
        source = (ROOT / path).read_text(encoding="utf-8")
        fenced = False
        for number, line in enumerate(source.splitlines(), 1):
            if line.lstrip().startswith(("\x60\x60\x60", "~~~")):
                fenced = not fenced
                continue
            if fenced:
                continue
            for link in MARKDOWN_LINK.findall(line):
                if link.startswith(("#", "/", "<")) or ":" in link.split("/", 1)[0]:
                    continue
                try:
                    target = urlsplit(link)
                except ValueError:
                    continue
                if target.scheme or target.netloc or not target.path:
                    continue
                links_checked += 1
                relative = posixpath.normpath(posixpath.join(posixpath.dirname(path), unquote(target.path)))
                if relative not in tracked and relative not in directories and relative + ".md" not in tracked:
                    unresolved.append({"path": path, "line": number, "target": link})
    return {"relative_links_checked": links_checked, "unresolved_relative_link_candidates": unresolved,
            "missing_import_source_candidates": missing_asset_sources,
            "scope": "relative inline Markdown links outside code fences and tracked import source paths; anchors and dynamic URLs not validated"}


# Historical identities survive removal of the allowances; an empty policy
# cannot turn this independent regression check into an empty iteration.
HISTORICAL_LOC_PATHS = (
    "addons/GAS_Engine/abilities/gameplay_ability.gd",
    "addons/GAS_Engine/effects/gameplay_effect_spec.gd",
    "addons/GAS_Engine/components/ability_runtime.gd",
    "addons/GAS_Engine/effects/gameplay_effect_evaluator.gd",
    "addons/GAS_Engine/attributes/gameplay_attribute_runtime.gd",
    "addons/GAS_Engine/managers/gameplay_cue_manager.gd",
    "addons/GAS_Engine/networking/gameplay_network_runtime.gd",
)


def loc_inventory(paths: list[str]) -> list[dict]:
    policy = json.loads((ROOT / "tooling" / ".quality-gates.json").read_text(encoding="utf-8"))["loc"]
    records = []
    for path in HISTORICAL_LOC_PATHS:
        present = path in paths
        actual = len((ROOT / path).read_text(encoding="utf-8").splitlines()) if present else 0
        allowances = [rule for rule in policy["file_length_allowlist"]
                      if fnmatch.fnmatchcase(path, rule["glob"])]
        records.append({"path": path, "present": present, "actual_lines": actual,
                        "exception_ceiling": max((rule["max_lines"] for rule in allowances),
                                                 default=policy["max_file_lines"]),
                        "allowance_present": bool(allowances),
                        "excess_over_standard": max(0, actual - policy["max_file_lines"]),
                        "reason": "historical over-length facade; ordinary limit required"})
    return records


def split_boundary_inventory(paths: list[str]) -> dict:
    # Preserve the exact lexical rules of the sealed tests on the new facets.
    # The old entrypoints still receive their original checks.
    families = {
        "ability": ("abilities/gameplay_ability_contract.gd",
                    "abilities/gameplay_ability_commit_api.gd",
                    "abilities/gameplay_ability_execution_api.gd"),
        "coordinator": ("components/ability_runtime_grants.gd",
                        "attributes/gameplay_attribute_evaluation.gd"),
        "evaluation": ("effects/gameplay_effect_evaluation_stages.gd",),
    }
    direct = re.compile(r"\bowner_asc\s*\.\s*\w+\s*\.\s*emit\s*\(")
    coordinator_forbidden = {
        "AbilitySystemComponent", "owner_asc", "GodotEffectOperations",
        "GodotEffectPublication", "GodotAttributePublication",
        "GodotAbilityActivationPublication", "AbilityInstancingRuntime",
    }
    pure_forbidden = {"AbilitySystemComponent", "owner_asc", "source_asc", "GodotEffectEvaluation"}
    faults = []
    reviewed = []
    for family, names in families.items():
        for name in names:
            path = OWN_ADDON + name
            if path not in paths:
                faults.append("missing split facet: " + path)
                continue
            source = (ROOT / path).read_text(encoding="utf-8")
            masked = mask_source(source)
            if family == "ability" or name.startswith("components/"):
                if direct.search(masked):
                    faults.append("direct scene signal publication: " + path)
            if family == "coordinator" and TOKEN.findall(masked):
                found = coordinator_forbidden.intersection(TOKEN.findall(masked))
                if found:
                    faults.append("coordinator boundary: " + path + ": " + str(sorted(found)))
            if family == "evaluation":
                marker = "static func _resolve_authored_magnitudes("
                if marker not in masked:
                    faults.append("missing pure evaluation stages: " + path)
                else:
                    found = pure_forbidden.intersection(TOKEN.findall(masked.split(marker, 1)[1]))
                    if found:
                        faults.append("evaluation boundary: " + path + ": " + str(sorted(found)))
            reviewed.append(path)
    return {"checked_facets": reviewed, "faults": faults}


def inventory(paths: list[str]) -> dict:
    tracked = set(paths)
    symbols: dict[str, str] = {}
    tokens: collections.Counter = collections.Counter()
    resources: collections.Counter = collections.Counter()
    for path in paths:
        if path.startswith((VENDOR, "artifacts/")) or Path(path).suffix not in SOURCE_SUFFIXES:
            continue
        source = (ROOT / path).read_text(encoding="utf-8")
        tokens.update(TOKEN.findall(source))
        resources.update(RESOURCE.findall(source))
        if path.startswith(OWN_ADDON) and path.endswith(".gd"):
            match = CLASS_DECL.search(source)
            if match:
                symbols[path] = match.group(1)
    candidates = [
        {"path": path, "class": symbol, "lexical_occurrences": tokens[symbol]}
        for path, symbol in sorted(symbols.items())
        if tokens[symbol] <= 1 and resources[path] == 0
    ]
    own_scripts = [path for path in paths if path.startswith(OWN_ADDON) and path.endswith(".gd")]
    return {
        "tracked_count": len(paths),
        "top_level_counts": dict(collections.Counter(path.split("/", 1)[0] for path in paths)),
        "extension_counts": dict(collections.Counter(Path(path).suffix for path in paths)),
        "missing_notices": [path for path in LICENSES if path not in tracked],
        "vendor_changes_from_verified_baseline": git("diff", "--name-only", BASELINE, "HEAD", "--", VENDOR).splitlines(),
        "scripts_missing_tracked_uid": [path for path in own_scripts if path + ".uid" not in tracked],
        "orphan_script_uids": [path for path in paths if path.startswith(OWN_ADDON) and path.endswith(".gd.uid") and path[:-4] not in tracked],
        "low_reference_candidates": candidates,
        "documentation": documentation_inventory(paths),
        "historical_loc_exceptions": loc_inventory(paths),
        "split_boundaries": split_boundary_inventory(paths),
        "candidate_limit": "lexical only; dynamic construction, reflection and public APIs prevent automatic deletion",
    }


RUNTIME_TEST_REVIEWED_FILES = frozenset({
    "test/fixtures/test_effect_factory.gd",
    "test/fixtures/loopback_transport.gd",
    "test/unit/test_attribute_evaluation.gd",
    "test/unit/test_attribute_reference.gd",
    "test/unit/test_entity_composition.gd",
    "test/unit/test_typed_execution_output.gd",
    "test/fixtures/ability_task_bench.gd",
    "test/unit/test_ability_tag_semantics.gd",
    "test/unit/test_channel_folded_aggregate_algebra.gd",
    "test/unit/test_effect_authoring_one_hit_walk.gd",
    "test/unit/test_gameplay_ability_cost_resolver.gd",
    "test/unit/test_gameplay_effect_components.gd",
    "test/unit/test_networking_identity.gd",
    "test/unit/test_quest_system_bridge.gd",
    "test/unit/test_refusal_statuses.gd",
    "test/unit/test_target_data.gd",
    "test/unit/test_targeting_2d.gd",
    "test/unit/test_targeting_3d.gd",
    "test/unit/test_targeting_lifecycle_end_to_end_walk.gd",
    "test/unit/test_targeting_presets.gd",
    "test/fixtures/loopback_multiplayer_peer.gd",
    "test/fixtures/prediction_bench.gd",
    "test/fixtures/quick_start_fireball.gd",
    "test/parity/contracts/gameplay_parity_contracts.gd",
    "test/perf/godot/gameplay_perf_probe.gd",
    "test/unit/test_ability_commit.gd",
    "test/unit/test_ability_query_surface.gd",
    "test/unit/test_ability_task_library.gd",
    "test/unit/test_authoring_friction.gd",
    "test/unit/test_commit_preflight_contract.gd",
    "test/unit/test_cue_hierarchy.gd",
    "test/unit/test_editor_separation.gd",
    "test/unit/test_handle_facade.gd",
    "test/unit/test_hierarchical_tag_counts.gd",
    "test/unit/test_live_stack_scaling_and_purge.gd",
    "test/unit/test_network_ability_policies.gd",
    "test/unit/test_network_authority_requests.gd",
    "test/unit/test_network_bit_stream.gd",
    "test/unit/test_randomized_regression.gd",
    "test/unit/test_runtime_integrity_boundaries.gd",
})


def selected_runtime_test_pair(row: dict) -> bool:
    return row["kind"] == "behavioral" and row["scope"] == "runtime/test" and any(
        row[side].split(":", 1)[0] in RUNTIME_TEST_REVIEWED_FILES for side in ("left", "right")
    )


def write_remaining_inventory(findings: list[dict], runtime_tests: dict, other_tests: dict,
                              residual: dict) -> collections.Counter:
    pending = collections.Counter()
    pending_files = collections.Counter()
    for row in findings:
        if row["kind"] != "behavioral" or row["scope"] in ("runtime/runtime", "other/other", "other/runtime"):
            continue
        if runtime_tests["complete"] and selected_runtime_test_pair(row):
            continue
        if other_tests["complete"] and row["scope"] == "other/test":
            continue
        if residual["complete"] and row["scope"] == "runtime/test" and not selected_runtime_test_pair(row):
            continue
        if row["scope"] == "test/test" and row.get("test_review_disposition") == "retain_distinct_contract":
            continue
        pending[row["scope"]] += 1
        files = tuple(sorted(location.split(":", 1)[0] for location in (row["left"], row["right"])))
        pending_files[files] += 1
    (OUT / "remaining-behavioral-inventory.json").write_text(json.dumps({
        "scope_counts": dict(pending), "total": sum(pending.values()),
        "file_pairs": [{"left": left, "right": right, "pairs": count}
                       for (left, right), count in sorted(pending_files.items())],
        "disposition": "requires_review; file grouping is not semantic adjudication"
    }, indent=2) + "\n", encoding="utf-8")
    return pending


def main() -> int:
    os.chdir(ROOT)
    head = git("rev-parse", "HEAD").strip()
    expected = os.environ.get("GITHUB_SHA", head)
    dirty = git("status", "--porcelain", "--untracked-files=no").strip()
    if dirty or head != expected:
        print("S6_QUALITY_INVENTORY_FAIL: source checkout is dirty or does not match the requested SHA")
        return 1
    paths = [path for path in git("ls-tree", "-r", "-z", "--name-only", head).split("\0") if path]
    OUT.mkdir(parents=True, exist_ok=True)
    tree = inventory(paths)
    duplicates = duplication_inventory()
    review = behavioral_packets(duplicates["findings"], OUT / "behavioral-review.json")
    strong = strong_review(duplicates["findings"], OUT / "strong-pair-review.json")
    external_findings = [row for row in duplicates["findings"] if row["scope"] in ("other/other", "other/runtime")]
    external = review_pairs(external_findings, OUT / "external-behavioral-review.json",
                            "s6_external_pair_dispositions.json", ("behavioral",))
    runtime_tests = review_pairs(
        [row for row in duplicates["findings"] if selected_runtime_test_pair(row)],
        OUT / "runtime-test-review.json", "s6_runtime_test_dispositions.json", ("behavioral",))
    other_tests = review_pairs(
        [row for row in duplicates["findings"] if row["scope"] == "other/test"],
        OUT / "other-test-review.json", "s6_other_test_dispositions.json", ("behavioral",))
    residual = residual_runtime_review(
        [row for row in duplicates["findings"] if row["kind"] == "behavioral"
         and row["scope"] == "runtime/test" and not selected_runtime_test_pair(row)],
        OUT / "residual-runtime-test-review.json")
    test_pairs = test_pair_packet(duplicates["findings"], OUT / "test-test-review-packet.json", head)
    pending = write_remaining_inventory(duplicates["findings"], runtime_tests, other_tests, residual)
    facades = facade_inventory()
    examples = documentation_examples(ROOT, paths)
    mark_guide_inventory(ROOT, examples)
    (OUT / "documentation-examples.json").write_text(json.dumps(examples, indent=2) + "\n", encoding="utf-8")
    faults = []
    if not review["complete"]:
        faults.append("runtime behavioral pair review has unresolved dispositions")
    if not strong["complete"]:
        faults.append("structural or masked pair review has unresolved dispositions")
    if not external["complete"]:
        faults.append("non-test external behavioral review has unresolved dispositions")
    if not runtime_tests["complete"]:
        faults.append("reviewed runtime/test file cohort has unresolved dispositions")
    if not other_tests["complete"]:
        faults.append("other/test behavioral pair review has unresolved dispositions")
    if not residual["complete"]:
        faults.append("residual runtime/test behavioral pair review has unresolved dispositions")
    if not test_pairs["cohort"]["complete"]:
        faults.append("reviewed test/test cohort has unresolved dispositions")
    if any(not entry["closed"] for entry in examples["entries"]):
        faults.append("unclosed documentation code fence")
    if tree["documentation"]["unresolved_relative_link_candidates"] or tree["documentation"]["missing_import_source_candidates"]:
        faults.append("unresolved documentation relative link or missing import source")
    if facades["faults"]:
        faults.append("public facade identity or declaration regression")
    if duplicates["scan_issues"] or not duplicates["units"]:
        faults.append("incomplete duplication extraction")
    if any(duplicates["suppressed"].values()) or duplicates["blocking"]:
        faults.append("suppressed or blocking duplication in uncapped inventory")
    if tree["missing_notices"] or tree["vendor_changes_from_verified_baseline"]:
        faults.append("required notice missing or vendored GUT changed")
    if tree["scripts_missing_tracked_uid"] or tree["orphan_script_uids"]:
        faults.append("runtime script/UID pairing is incomplete")
    for item in tree["historical_loc_exceptions"]:
        if not item["present"] or item["allowance_present"] or item["excess_over_standard"] > 0:
            faults.append("historical LOC remediation violated: " + item["path"])
    faults.extend(tree["split_boundaries"]["faults"])
    if git("rev-parse", "HEAD").strip() != head or git("status", "--porcelain", "--untracked-files=no").strip():
        faults.append("source checkout changed during inventory")
    receipt = {"head": head, "baseline": BASELINE, "faults": faults,
               "tree": tree, "duplication": duplicates,
               "behavioral_review": review, "facades": facades,
               "runtime_behavioral_review_complete": review["complete"],
               "strong_pair_review": strong,
               "strong_pair_review_complete": strong["complete"],
               "external_behavioral_review": external,
               "runtime_test_cohort_review": runtime_tests,
               "other_test_review": other_tests,
               "runtime_test_residual_review": residual, "test_test_review": test_pairs,
               "remaining_behavioral_scope_counts": dict(pending),
               "documentation_examples": {key: value for key, value in examples.items() if key != "entries"},
               "semantic_review_complete": False}
    (OUT / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "head": head, "tracked_count": tree["tracked_count"],
        "kind_counts": duplicates["kind_counts"], "scope_counts": duplicates["scope_counts"],
        "suppressed": duplicates["suppressed"], "blocking": duplicates["blocking"],
        "low_reference_candidates": len(tree["low_reference_candidates"]),
        "documentation": {key: len(value) if isinstance(value, list) else value
                          for key, value in tree["documentation"].items()},
        "historical_loc_exceptions": [{key: value for key, value in item.items() if key != "reason"}
                                      for item in tree["historical_loc_exceptions"]],
        "split_boundaries": tree["split_boundaries"],
        "behavioral_review": review,
        "runtime_behavioral_review_complete": review["complete"],
        "strong_pair_review": strong,
        "strong_pair_review_complete": strong["complete"],
        "external_behavioral_review": external,
        "runtime_test_cohort_review": runtime_tests,
        "other_test_review": other_tests,
        "runtime_test_residual_review": residual, "test_test_review": test_pairs,
        "remaining_behavioral_scope_counts": dict(pending),
        "documentation_examples": {key: value for key, value in examples.items() if key != "entries"},
        "facades": facades,
        "faults": faults,
    }, indent=2))
    print("S6_QUALITY_INVENTORY_" + ("FAIL" if faults else "PASS"))
    return int(bool(faults))


if __name__ == "__main__":
    raise SystemExit(main())
