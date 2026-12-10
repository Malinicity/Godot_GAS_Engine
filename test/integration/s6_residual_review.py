"""S6 source-bound residual review and unadjudicated test evidence."""
from __future__ import annotations

import hashlib
import json
from collections import Counter
from pathlib import Path

from s6_source_review import read_source_unit, reviewed_source_unchanged


def residual_runtime_review(findings: list[dict], output: Path) -> dict:
    manifest = json.loads(Path(__file__).with_name("s6_residual_runtime_dispositions.json").read_text(encoding="utf-8"))
    pairs = sorted(findings, key=lambda row: tuple(sorted((row["left"], row["right"]))))
    locations = sorted({row[side] for row in pairs for side in ("left", "right")})
    cached = {}
    units = {location: read_source_unit(location, cached) for location in locations}
    keys = ["|".join(sorted((row["left"], row["right"]))) for row in pairs]
    body = "\n".join(location + "|" + units[location]["sha256"] for location in locations)
    fingerprint = hashlib.sha256((body + "\n--pairs--\n" + "\n".join(keys)).encode()).hexdigest()
    notes = manifest["unit_contracts"]
    exact = (fingerprint == manifest["packet_sha256"]
             and len(pairs) == manifest["pair_count"] == len(set(keys))
             and len(locations) == manifest["unit_count"] == len(notes)
             and all(isinstance(note, str) and note.strip() for note in notes))
    source_paths = sorted({unit["path"] for unit in units.values()})
    stable = exact and all(reviewed_source_unchanged(manifest["baseline"], path) for path in source_paths)
    contracts = dict(zip(locations, notes)) if stable else {}
    adjudicated = []
    for row in pairs:
        left, right = row["left"], row["right"]
        reason = ("Runtime: " + contracts[left] + ". Test: " + contracts[right]
                  + ". Preserve separate production and fixture/oracle contracts."
                  if stable else "Residual review snapshot no longer matches the exact reviewed source.")
        adjudicated.append({**row, "reason": reason,
                            "disposition": "retain_distinct_contract" if stable else "requires_review"})
    retained = len(pairs) if stable else 0
    result = {"pairs": len(pairs), "units": len(units), "retained": retained,
              "pending": len(pairs) - retained, "complete": bool(pairs) and stable}
    output.write_text(json.dumps({**result, "baseline": manifest["baseline"],
                                  "packet_sha256": fingerprint, "units": units,
                                  "dispositions": adjudicated}, indent=2) + "\n", encoding="utf-8")
    return result


REVIEWED_TEST_FILES = frozenset({
    "test/unit/test_ability_lifecycle.gd",
    "test/unit/test_gameplay_effect_chains.gd",
    "test/unit/test_gameplay_effect_stacking.gd",
})


def selected_test_pair(row: dict) -> bool:
    return row["category"] == "fixture_data" or (
        row["same_file"] and row["left"].split(":", 1)[0] in REVIEWED_TEST_FILES)


def reviewed_test_contracts(pairs: list[dict], units: dict) -> dict:
    manifest = json.loads(Path(__file__).with_name("s6_test_pair_dispositions.json").read_text(encoding="utf-8"))
    selected = [row for row in pairs if selected_test_pair(row)]
    keys = sorted("|".join(sorted((row["left"], row["right"]))) for row in selected)
    locations = sorted({row[side] for row in selected for side in ("left", "right")})
    notes = manifest["unit_contracts"]
    body = "\n".join(location + "|" + units[location]["sha256"] for location in locations)
    fingerprint = hashlib.sha256((body + "\n--pairs--\n" + "\n".join(keys)).encode()).hexdigest()
    valid = (fingerprint == manifest["packet_sha256"]
             and len(keys) == len(set(keys)) == manifest["pair_count"]
             and len(locations) == len(notes) == manifest["unit_count"]
             and all(isinstance(note, str) and note.strip() for note in notes))
    stable = valid and all(reviewed_source_unchanged(manifest["baseline"], path)
                           for path in sorted({units[location]["path"] for location in locations}))
    return {"complete": bool(selected) and stable, "pairs": len(selected),
            "units": len(locations), "fingerprint": fingerprint,
            "contracts": dict(zip(locations, notes)) if stable else {}}


def test_pair_packet(findings: list[dict], output: Path, head: str) -> dict:
    pairs = [row for row in findings if row["kind"] == "behavioral" and row["scope"] == "test/test"]
    locations = sorted({row[side] for row in pairs for side in ("left", "right")})
    cached = {}
    units = {location: read_source_unit(location, cached) for location in locations}
    file_pairs: Counter[tuple[str, str]] = Counter()
    identical = 0
    cohort = reviewed_test_contracts(pairs, units)
    contracts = cohort.pop("contracts")
    retained = 0
    for row in pairs:
        left, right = units[row["left"]], units[row["right"]]
        file_pairs[tuple(sorted((left["path"], right["path"])))] += 1
        row["exact_source_match"] = left["sha256"] == right["sha256"]
        identical += int(row["exact_source_match"])
        if cohort["complete"] and selected_test_pair(row):
            row["test_review_disposition"] = "retain_distinct_contract"
            row["test_review_reason"] = contracts[row["left"]] + ". " + contracts[row["right"]] + "."
            retained += 1
        else:
            row["test_review_disposition"] = "requires_review"
    summary = {"pairs": len(pairs), "units": len(units), "files": len(cached),
               "file_pairs": len(file_pairs), "identical_source_candidates": identical,
               "retained": retained, "pending": len(pairs) - retained,
               "cohort": cohort, "complete": bool(pairs) and retained == len(pairs)}
    output.write_text(json.dumps({**summary, "head": head, "units": units, "pairs": pairs,
                                  "groups": [{"left": left, "right": right, "pairs": count}
                                             for (left, right), count in sorted(file_pairs.items())],
                                  "disposition": "source-bound cohort only; all other pairs require review"},
                                 indent=2) + "\n", encoding="utf-8")
    return summary
