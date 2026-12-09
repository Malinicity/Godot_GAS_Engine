#!/usr/bin/env python3
"""S6 exact-checkout inventory; no report cap and no automatic dead-code deletion."""
from __future__ import annotations

import collections
import dataclasses
import importlib.util
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASELINE = "23548f0b91bd01f3deafba6ccbd88678d954b5c9"
OUT = ROOT / "artifacts" / "gates" / "full" / "s6-quality"
GATES = ROOT / "tooling" / "gates"
sys.path.insert(0, str(GATES))

from run_gate import BY_NAME, invocation  # noqa: E402

SOURCE_SUFFIXES = frozenset({".gd", ".tscn", ".tres", ".godot", ".py", ".cfg", ".json", ".yml", ".yaml"})
OWN_ADDON = "addons/GAS_Engine/"
TEST_PREFIX = "test/"
VENDOR = "addons/gut/"
LICENSES = ("LICENSE", "COMMERCIAL-LICENSE.md", "THIRD_PARTY.md", "addons/gut/LICENSE.md")
CLASS_DECL = re.compile(r"(?m)^class_name\s+([A-Za-z_]\w*)\b")
TOKEN = re.compile(r"\b[A-Za-z_]\w*\b")
RESOURCE = re.compile(r"res://([A-Za-z0-9_./-]+)")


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
        "candidate_limit": "lexical only; dynamic construction, reflection and public APIs prevent automatic deletion",
    }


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
    faults = []
    if duplicates["scan_issues"] or not duplicates["units"]:
        faults.append("incomplete duplication extraction")
    if any(duplicates["suppressed"].values()) or duplicates["blocking"]:
        faults.append("suppressed or blocking duplication in uncapped inventory")
    if tree["missing_notices"] or tree["vendor_changes_from_verified_baseline"]:
        faults.append("required notice missing or vendored GUT changed")
    if git("rev-parse", "HEAD").strip() != head or git("status", "--porcelain", "--untracked-files=no").strip():
        faults.append("source checkout changed during inventory")
    receipt = {"head": head, "baseline": BASELINE, "faults": faults,
               "tree": tree, "duplication": duplicates,
               "semantic_review_complete": False}
    (OUT / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "head": head, "tracked_count": tree["tracked_count"],
        "kind_counts": duplicates["kind_counts"], "scope_counts": duplicates["scope_counts"],
        "suppressed": duplicates["suppressed"], "blocking": duplicates["blocking"],
        "low_reference_candidates": len(tree["low_reference_candidates"]), "faults": faults,
    }, indent=2))
    print("S6_QUALITY_INVENTORY_" + ("FAIL" if faults else "PASS"))
    return int(bool(faults))


if __name__ == "__main__":
    raise SystemExit(main())
