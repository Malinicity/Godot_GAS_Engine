"""Source-bound documentation inventory and executable quickstart preparation."""
from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

QUICKSTART = "documentation/docs/quickstart.md"
QUICKSTART_FILES = {
    "quickstart/hero_attributes.gd", "quickstart/fireball.gd",
    "quickstart/quickstart_character.gd", "quickstart/arena.gd",
}
FENCE = re.compile(r"^[ \t]*(\x60{3,}|~{3,})(.*)$")
FILE_LABEL = re.compile(r"^\*\*\x60res://(quickstart/[a-z_]+\.gd)\x60\*\*$")
RESOURCE_PATH = re.compile(r"res://([A-Za-z0-9_./-]+)")
SCRIPT_DECL = re.compile(r"(?m)^(?:class_name\s+\w+\s+)?extends\s+\S+|^class_name\s+\w+")


def fenced_blocks(source: str) -> list[dict]:
    rows = []
    current = None
    body: list[str] = []
    for number, line in enumerate(source.splitlines(), 1):
        matched = FENCE.match(line)
        if current is None:
            if matched is None:
                continue
            marker, info = matched.groups()
            current = {"opening_line": number, "marker": marker,
                       "language": info.strip().split(maxsplit=1)[0].lower() if info.strip() else ""}
            body = []
        elif (matched is not None and not matched.group(2).strip()
              and matched.group(1)[0] == current["marker"][0]
              and len(matched.group(1)) >= len(current["marker"])):
            rows.append({**current, "closing_line": number, "closed": True,
                         "source": "\n".join(body) + "\n"})
            current = None
        else:
            body.append(line)
    if current is not None:
        rows.append({**current, "closing_line": None, "closed": False,
                     "source": "\n".join(body) + "\n"})
    return rows


def digest(source: str) -> str:
    return hashlib.sha256(source.encode("utf-8")).hexdigest()


def quickstart_sources(source: str) -> dict[str, dict]:
    lines = source.splitlines()
    found = {}
    for block in fenced_blocks(source):
        before = block["opening_line"] - 2
        while before >= 0 and not lines[before].strip():
            before -= 1
        label = FILE_LABEL.fullmatch(lines[before].strip()) if before >= 0 else None
        if label is None:
            continue
        name = label.group(1)
        if name in found or not block["closed"] or block["language"] != "gdscript":
            raise ValueError("Invalid or repeated quickstart file block: " + name)
        found[name] = block
    if set(found) != QUICKSTART_FILES:
        raise ValueError("Documented quickstart file set differs from acceptance contract")
    return found


def documentation_examples(root: Path, paths: list[str]) -> dict:
    tracked = set(paths)
    rows = []
    documents = []
    quick = quickstart_sources((root / QUICKSTART).read_text(encoding="utf-8"))
    quick_lines = {block["opening_line"]: name for name, block in quick.items()}
    for path in paths:
        if path not in ("README.md", "llms.md") and not (
            path.endswith(".md") and path.startswith(("documentation/docs/", "examples/"))
        ):
            continue
        documents.append(path)
        source = (root / path).read_text(encoding="utf-8")
        for block in fenced_blocks(source):
            code = block["source"]
            language = block["language"]
            filename = quick_lines.get(block["opening_line"]) if path == QUICKSTART else None
            kind = "non_gdscript"
            if language in ("gdscript", "gd"):
                kind = "script_shaped" if SCRIPT_DECL.search(code) else "contextual_fragment"
            refs = sorted(set(RESOURCE_PATH.findall(code)))
            rows.append({"path": path, "line": block["opening_line"],
                         "end_line": block["closing_line"], "language": language,
                         "closed": block["closed"], "kind": kind, "sha256": digest(code),
                         "tracked_resource_paths": [ref for ref in refs if ref in tracked],
                         "project_owned_or_unresolved_paths": [ref for ref in refs if ref not in tracked],
                         "execution_contract": "S5 documented quickstart" if filename else "not independently executed",
                         "quickstart_filename": filename})
    return {"documents": len(documents), "fences": len(rows),
            "quickstart_files": len(quick), "entries": rows,
            "scope": "source inventory; only the four exact quickstart scripts have an execution contract here; other fragments and external paths are not certified"}


QUICKSTART_DRIVER = """extends Node

const ArenaScript = preload("res://quickstart/arena.gd")
const HEALTH: StringName = &"health"

func _ready() -> void:
	call_deferred("_exercise")

func _exercise() -> void:
	var arena: ArenaScript = ArenaScript.new()
	add_child(arena)
	var hero: AbilitySystemComponent = arena.hero.asc
	var dummy: AbilitySystemComponent = arena.dummy.asc
	var ok: bool = hero != dummy and hero.get_ability_spec(arena.hero.fireball) != null
	ok = ok and dummy.get_ability_spec(arena.dummy.fireball) != null
	ok = ok and is_equal_approx(dummy.get_attribute_current(HEALTH), 100.0)
	var expected_health: Array[float] = [70.0, 40.0, 10.0, 0.0]
	for expected: float in expected_health:
		var pressed: InputEventAction = InputEventAction.new()
		pressed.action = &"ui_accept"
		pressed.pressed = true
		arena._unhandled_input(pressed)
		ok = ok and is_equal_approx(dummy.get_attribute_base(HEALTH), expected)
		ok = ok and is_equal_approx(dummy.get_attribute_current(HEALTH), expected)
		ok = ok and is_equal_approx(hero.get_attribute_current(HEALTH), 100.0)
		ok = ok and dummy.get_active_effects().is_empty()
		print("S6_QUICKSTART_HEALTH=", dummy.get_attribute_current(HEALTH))
	hero.cleanup()
	dummy.cleanup()
	ok = ok and hero.get_ability_specs().is_empty() and dummy.get_ability_specs().is_empty()
	ok = ok and hero.get_active_effects().is_empty() and dummy.get_active_effects().is_empty()
	print("S6_QUICKSTART_OK=", ok)
	get_tree().quit(0 if ok else 1)
"""

QUICKSTART_SCENE = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://quickstart_driver.gd" id="1"]

[node name="DocumentedQuickstart" type="Node"]
script = ExtResource("1")
"""


def prepare_quickstart(snapshot: Path, project: Path, evidence: Path) -> None:
    blocks = quickstart_sources((snapshot / QUICKSTART).read_text(encoding="utf-8"))
    records = []
    for name, block in sorted(blocks.items()):
        destination = project / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(block["source"], encoding="utf-8", newline="\n")
        if destination.read_bytes() != block["source"].encode("utf-8"):
            raise ValueError("Documented script materialization changed bytes: " + name)
        records.append({"path": name, "line": block["opening_line"],
                        "sha256": digest(block["source"])})
    (project / "quickstart_driver.gd").write_text(QUICKSTART_DRIVER, encoding="utf-8")
    (project / "main.tscn").write_text(QUICKSTART_SCENE, encoding="utf-8")
    (evidence / "documented-quickstart-source.json").write_text(
        json.dumps({"document": QUICKSTART, "scripts": records}, indent=2) + "\n", encoding="utf-8")
