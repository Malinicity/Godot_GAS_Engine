"""Exact-source declaration inventory for GF public and extension contract review."""
from __future__ import annotations

import hashlib
import re
from pathlib import Path

DECLARATION = re.compile(
    r"^(?:(?:@\w+(?:\([^)]*\))?)\s+)*(?:static\s+)?"
    r"(class_name|class|func|signal|var|const|enum)\s+([A-Za-z_]\w*)"
)
ADDON = Path("addons/GAS_Engine")


def declarations(source: str) -> list[dict]:
    """Inventory script and named inner-class declarations, not method locals."""
    lines = source.splitlines()
    scopes: list[tuple[int, str]] = []
    members = []
    for index, line in enumerate(lines):
        expanded = line.expandtabs(4)
        stripped = expanded.lstrip()
        if not stripped or stripped.startswith("#"):
            continue
        indent = len(expanded) - len(stripped)
        while scopes and indent <= scopes[-1][0]:
            scopes.pop()
        expected = scopes[-1][0] + 4 if scopes else 0
        if indent != expected:
            continue
        found = DECLARATION.match(stripped)
        if not found:
            continue
        kind, name = found.groups()
        signature = stripped
        if kind == "func" and signature.count("(") > signature.count(")"):
            for following in lines[index + 1:]:
                signature += " " + following.strip()
                if signature.count("(") <= signature.count(")"):
                    break
        elif kind == "signal" and "(" in signature and ")" not in signature:
            for following in lines[index + 1:]:
                signature += " " + following.strip()
                if ")" in following:
                    break
        scope = ".".join(part[1] for part in scopes)
        members.append({
            "scope": scope, "kind": kind, "name": name, "line": index + 1,
            "signature": " ".join(signature.split()),
            "visibility": "internal_or_hook" if name.startswith("_") else "declared_public",
        })
        if kind == "class":
            scopes.append((indent, name))
    return members


def inventory(project: Path) -> dict:
    rows = {}
    for path in sorted((project / ADDON).rglob("*.gd")):
        raw = path.read_bytes()
        rows[path.relative_to(project).as_posix()] = {
            "sha256": hashlib.sha256(raw).hexdigest(),
            "declarations": declarations(raw.decode("utf-8")),
        }
    if not rows:
        raise ValueError("GF declaration inventory is empty")
    return rows


def callable_surface(rows: dict) -> set[tuple[str, str, str, str]]:
    return {
        (path, member["scope"], member["kind"], member["signature"])
        for path, script in rows.items()
        for member in script["declarations"]
        if member["kind"] in {"func", "signal", "class_name"}
        and member["visibility"] == "declared_public"
    }


def compare_inventory(before: Path, after: Path) -> dict:
    old = inventory(before)
    current = inventory(after)
    previous_surface, current_surface = callable_surface(old), callable_surface(current)
    return {
        "scope": "lexical declaration inventory; named hooks and live mutable fields require semantic contracts",
        "baseline_script_count": len(old),
        "candidate_script_count": len(current),
        "baseline_public_callable_count": len(previous_surface),
        "candidate_public_callable_count": len(current_surface),
        "removed_or_changed_callable_declarations": sorted(previous_surface - current_surface),
        "added_or_changed_callable_declarations": sorted(current_surface - previous_surface),
        "baseline": old,
        "candidate": current,
    }
