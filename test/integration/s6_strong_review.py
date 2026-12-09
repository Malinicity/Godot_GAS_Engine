"""Source-bound pair adjudication, independent of similarity score."""
from __future__ import annotations

import json
from pathlib import Path

from s6_source_review import read_source_unit, reviewed_source_unchanged


def pair_identity(row: dict) -> tuple[str, str, str]:
    left, right = sorted((row["left"], row["right"]))
    return row["kind"], left, right


def review_pairs(findings: list[dict], output: Path, manifest_name: str, kinds: tuple[str, ...]) -> dict:
    manifest = json.loads(Path(__file__).with_name(manifest_name).read_text(encoding="utf-8"))
    revision = manifest["baseline"]
    reviewed = {}
    for row in manifest["records"]:
        identity = pair_identity(row)
        if identity in reviewed or identity[0] not in kinds or not row["reason"].strip():
            raise ValueError("Invalid or duplicate pair disposition")
        reviewed[identity] = row["reason"]
    rows = []
    units = {}
    cached = {}
    for finding in findings:
        if finding["kind"] not in kinds:
            continue
        identity = pair_identity(finding)
        for location in identity[1:]:
            if location in units:
                continue
            units[location] = read_source_unit(location, cached)
        reason = reviewed.get(identity)
        if reason is not None and all(reviewed_source_unchanged(revision, units[location]["path"])
                                      for location in identity[1:]):
            disposition = "retain_distinct_contract"
        else:
            disposition = "requires_review"
            reason = "No current source-bound adjudication"
        rows.append({**finding, "disposition": disposition, "reason": reason})
    retained = sum(row["disposition"] == "retain_distinct_contract" for row in rows)
    payload = {"baseline": revision, "pairs": rows, "units": units,
               "retained": retained, "pending": len(rows) - retained}
    output.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    return {"pairs": len(rows), "units": len(units), "retained": retained,
            "pending": len(rows) - retained, "complete": bool(rows) and retained == len(rows)}


def strong_review(findings: list[dict], output: Path) -> dict:
    return review_pairs(findings, output, "s6_strong_pair_dispositions.json", ("masked", "structural"))
