"""Source-bound documentation inventory and executable quickstart preparation."""
from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

QUICKSTART = "documentation/docs/quickstart.md"
DAMAGE_TUTORIAL = "documentation/docs/tutorials/custom-damage-execution.md"
RPG_TUTORIAL = "documentation/docs/tutorials/integrate-gas-into-a-turn-based-rpg.md"
GUIDES = "documentation/docs/guides/"
DOCUMENT_STEMS = {QUICKSTART: "quickstart", DAMAGE_TUTORIAL: "damage",
                  RPG_TUTORIAL: "rpg", GUIDES: "guides"}
RPG_FILES = {"rpg_example/battler_attributes.gd": 1, "rpg_example/battler.gd": 2,
             "rpg_example/battler_ability.gd": 2, "rpg_example/damage_ability.gd": 1}
DAMAGE_FILES = {"damage_example/combat_attributes.gd", "damage_example/strike_damage_execution.gd",
                "damage_example/combat_effects.gd", "damage_example/strike_ability.gd"}
QUICKSTART_FILES = {
    "quickstart/hero_attributes.gd", "quickstart/fireball.gd",
    "quickstart/quickstart_character.gd", "quickstart/arena.gd",
}
FENCE = re.compile(r"^[ \t]*(\x60{3,}|~{3,})(.*)$")
FILE_LABEL = re.compile(r"^\*\*\x60res://(quickstart/[a-z_]+\.gd)\x60\*\*$")
DAMAGE_LABEL = re.compile(r"^\*\*(Append to )?\x60res://(damage_example/[a-z_]+\.gd)\x60\*\*$")
RPG_LABEL = re.compile(r"^\*\*(Append to )?\x60res://(rpg_example/[a-z_]+\.gd)\x60\*\*$")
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


def labeled_blocks(source: str, pattern: re.Pattern) -> list[tuple[re.Match, dict]]:
    lines = source.splitlines()
    labeled = []
    for block in fenced_blocks(source):
        before = block["opening_line"] - 2
        while before >= 0 and not lines[before].strip():
            before -= 1
        label = pattern.fullmatch(lines[before].strip()) if before >= 0 else None
        if label is not None:
            labeled.append((label, block))
    return labeled


def quickstart_sources(source: str) -> dict[str, dict]:
    found = {}
    for label, block in labeled_blocks(source, FILE_LABEL):
        name = label.group(1)
        if name in found or not block["closed"] or block["language"] != "gdscript":
            raise ValueError("Invalid or repeated quickstart file block: " + name)
        found[name] = block
    if set(found) != QUICKSTART_FILES:
        raise ValueError("Documented quickstart file set differs from acceptance contract")
    return found


def grouped_sources(source: str, pattern: re.Pattern, expected: dict[str, int]) -> dict[str, list[dict]]:
    found: dict[str, list[dict]] = {}
    for label, block in labeled_blocks(source, pattern):
        append, filename = label.groups()
        if filename not in expected or not block["closed"] or block["language"] != "gdscript":
            raise ValueError("Invalid documented source block: " + filename)
        if append:
            if not 0 < len(found.get(filename, [])) < expected[filename]:
                raise ValueError("Unexpected documented append block: " + filename)
            found[filename].append(block)
        else:
            if filename in found:
                raise ValueError("Repeated documented source: " + filename)
            found[filename] = [block]
    if {name: len(blocks) for name, blocks in found.items()} != expected:
        raise ValueError("Documented script set differs from acceptance contract")
    return found


def damage_sources(source: str) -> dict[str, list[dict]]:
    expected = dict.fromkeys(DAMAGE_FILES, 1)
    expected["damage_example/combat_attributes.gd"] = 2
    return grouped_sources(source, DAMAGE_LABEL, expected)


def rpg_sources(source: str) -> dict[str, list[dict]]:
    return grouped_sources(source, RPG_LABEL, RPG_FILES)


def documentation_examples(root: Path, paths: list[str]) -> dict:
    tracked = set(paths)
    rows = []
    documents = []
    quick = quickstart_sources((root / QUICKSTART).read_text(encoding="utf-8"))
    quick_lines = {block["opening_line"]: name for name, block in quick.items()}
    damage = damage_sources((root / DAMAGE_TUTORIAL).read_text(encoding="utf-8"))
    damage_lines = {block["opening_line"]: name for name, blocks in damage.items() for block in blocks}
    rpg = rpg_sources((root / RPG_TUTORIAL).read_text(encoding="utf-8"))
    rpg_lines = {block["opening_line"]: name for name, blocks in rpg.items() for block in blocks}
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
            damage_filename = damage_lines.get(block["opening_line"]) if path == DAMAGE_TUTORIAL else None
            rpg_filename = rpg_lines.get(block["opening_line"]) if path == RPG_TUTORIAL else None
            execution = ("S5 documented quickstart" if filename else
                         "S5 documented damage" if damage_filename else
                         "S5 documented RPG" if rpg_filename else "not independently executed")
            kind = "non_gdscript"
            if language in ("gdscript", "gd"):
                kind = "script_shaped" if SCRIPT_DECL.search(code) else "contextual_fragment"
            refs = sorted(set(RESOURCE_PATH.findall(code)))
            rows.append({"path": path, "line": block["opening_line"],
                         "end_line": block["closing_line"], "language": language,
                         "closed": block["closed"], "kind": kind, "sha256": digest(code),
                         "tracked_resource_paths": [ref for ref in refs if ref in tracked],
                         "project_owned_or_unresolved_paths": [ref for ref in refs if ref not in tracked],
                         "execution_contract": execution,
                         "quickstart_filename": filename, "damage_filename": damage_filename,
                         "rpg_filename": rpg_filename})
    return {"documents": len(documents), "fences": len(rows),
            "quickstart_files": len(quick), "damage_files": len(damage),
            "damage_fragments": len(damage_lines), "rpg_files": len(rpg),
            "rpg_fragments": len(rpg_lines), "entries": rows,
            "scope": "source inventory; named quickstart, damage and RPG scripts have execution contracts; other fragments and external paths are not certified"}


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


def materialize_documented_files(project: Path, grouped: dict[str, list[dict]]) -> list[dict]:
    receipts = []
    for filename, fragments in sorted(grouped.items()):
        destination = project / filename
        destination.parent.mkdir(parents=True, exist_ok=True)
        assembled = "\n".join(block["source"] for block in fragments)
        destination.write_bytes(assembled.encode("utf-8"))
        if destination.read_bytes() != assembled.encode("utf-8"):
            raise ValueError("Documented source materialization changed bytes: " + filename)
        record = {"path": filename, "line": fragments[0]["opening_line"], "sha256": digest(assembled),
                  "fragments": [{"line": block["opening_line"], "sha256": digest(block["source"]),
                                 **({"document": block["document"]} if "document" in block else {})}
                                for block in fragments]}
        receipts.append(record)
    return receipts


def prepare_documented_project(project: Path, evidence: Path, document: str,
                               grouped: dict[str, list[dict]], driver: str) -> None:
    stem = DOCUMENT_STEMS[document]
    receipts = materialize_documented_files(project, grouped)
    (project / (stem + "_driver.gd")).write_text(driver, encoding="utf-8")
    (project / "main.tscn").write_text(QUICKSTART_SCENE.replace(
        "quickstart_driver.gd", stem + "_driver.gd").replace("DocumentedQuickstart", "Documented" + stem.title()),
        encoding="utf-8")
    (evidence / ("documented-" + stem + "-source.json")).write_text(
        json.dumps({"document": document, "scripts": receipts}, indent=2) + "\n", encoding="utf-8")


def prepare_quickstart(snapshot: Path, project: Path, evidence: Path) -> None:
    blocks = quickstart_sources((snapshot / QUICKSTART).read_text(encoding="utf-8"))
    prepare_documented_project(project, evidence, QUICKSTART,
                               {name: [block] for name, block in blocks.items()}, QUICKSTART_DRIVER)


DAMAGE_DRIVER = """extends Node

const Strike = preload("res://damage_example/strike_ability.gd")
const HEALTH: StringName = &"health"
const ATTACK: StringName = &"attack"
const ARMOR: StringName = &"armor"
const SHIELD: StringName = &"shield"
const META: StringName = &"incoming_damage"
const EXPOSED: StringName = &"Status.Exposed"
const CRITICAL: StringName = &"Hit.Critical"
const DEATH: StringName = &"Event.Death"

var observed: Array[StringName] = []

func _ready() -> void:
	call_deferred("_run_damage")

func _actor(named: String) -> AbilitySystemComponent:
	var actor: Node = Node.new()
	actor.name = named
	add_child(actor)
	var component: AbilitySystemComponent = AbilitySystemComponent.new()
	component.attribute_sets = [CombatAttributes.new()] as Array[AttributeSet]
	actor.add_child(component)
	return component

func _prepare_defender(named: String, exposed: bool) -> AbilitySystemComponent:
	var defender: AbilitySystemComponent = _actor(named)
	defender.set_attribute_base(ARMOR, 8.0)
	defender.set_attribute_base(SHIELD, 10.0)
	if exposed:
		defender.add_tag(EXPOSED)
	defender.gameplay_event_received.connect(_record_event)
	return defender

func _record_event(event: GameplayEventData) -> void:
	observed.append(event.event_tag)

func _strike(attacker: AbilitySystemComponent, handle: GameplayAbilityHandle, defender: AbilitySystemComponent, expected_health: float) -> bool:
	var targets: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	if not targets.append_node(defender.get_effect_target()):
		return false
	var context: GameplayEffectContext = GameplayEffectContext.new(attacker.get_effect_target())
	context.target_data = targets
	var activation: GameplayAbilityActivationContext = GameplayAbilityActivationContext.from_effect_context(context)
	var result: GameplayAbilityActivationResult = attacker.try_activate_ability_handle(handle, activation)
	print("S6_DAMAGE_HEALTH=", defender.get_attribute_base(HEALTH))
	return (
		result.is_ok()
		and is_equal_approx(defender.get_attribute_base(HEALTH), expected_health)
		and is_equal_approx(defender.get_attribute_current(HEALTH), expected_health)
		and is_zero_approx(defender.get_attribute_base(SHIELD))
		and is_zero_approx(defender.get_attribute_current(SHIELD))
		and is_zero_approx(defender.get_attribute_base(META))
		and is_zero_approx(defender.get_attribute_current(META))
		and defender.get_active_effects().is_empty()
	)

func _run_damage() -> void:
	var attacker: AbilitySystemComponent = _actor("Attacker")
	attacker.set_attribute_base(ATTACK, 20.0)
	var handle: GameplayAbilityHandle = attacker.give_ability_script(Strike)
	var normal: AbilitySystemComponent = _prepare_defender("Normal", false)
	var exposed: AbilitySystemComponent = _prepare_defender("Exposed", true)
	var valid: bool = handle != null and handle.is_valid()
	valid = _strike(attacker, handle, normal, 86.0) and valid
	valid = observed.count(CRITICAL) == 0 and observed.count(DEATH) == 0 and valid
	valid = _strike(attacker, handle, exposed, 62.0) and valid
	valid = observed.count(CRITICAL) == 1 and observed.count(DEATH) == 0 and valid
	valid = _strike(attacker, handle, exposed, 14.0) and valid
	valid = _strike(attacker, handle, exposed, 0.0) and valid
	valid = _strike(attacker, handle, exposed, 0.0) and valid
	valid = observed.count(CRITICAL) == 4 and observed.count(DEATH) == 1 and valid
	valid = is_equal_approx(attacker.get_attribute_base(HEALTH), 100.0) and valid
	for component: AbilitySystemComponent in [attacker, normal, exposed] as Array[AbilitySystemComponent]:
		component.cleanup()
		valid = component.get_ability_specs().is_empty() and component.get_active_effects().is_empty() and valid
	print("S6_DAMAGE_CRITICALS=", observed.count(CRITICAL))
	print("S6_DAMAGE_DEATHS=", observed.count(DEATH))
	print("S6_DOCUMENTED_DAMAGE_OK=", valid)
	get_tree().quit(0 if valid else 1)
"""


def prepare_damage(snapshot: Path, project: Path, evidence: Path) -> None:
    grouped = damage_sources((snapshot / DAMAGE_TUTORIAL).read_text(encoding="utf-8"))
    prepare_documented_project(project, evidence, DAMAGE_TUTORIAL, grouped, DAMAGE_DRIVER)


RPG_STRIKE = """extends DamageAbility

func _perform() -> void:
	_land()
"""


RPG_DRIVER = """extends Node

const Strike = preload("res://rpg_example/strike.gd")
const HEALTH: StringName = &"health"
const ENERGY: StringName = &"energy"
const MAX_ENERGY: StringName = &"max_energy"
const COOLDOWN: StringName = &"Cooldown.DocumentedStrike"
var downs: int = 0
var turns: int = 0

func _ready() -> void:
	call_deferred("_run_rpg")

func _count_down() -> void:
	downs += 1

func _count_turn() -> void:
	turns += 1

func _battler(named: String, shared: BattlerAttributes, scene: PackedScene = null) -> Battler:
	var battler: Battler = Battler.new()
	battler.name = named
	battler.attributes = shared
	if scene != null:
		battler.ability_scenes.append(scene)
	add_child(battler)
	return battler

func _strike_scene() -> PackedScene:
	var authored: DamageAbility = Strike.new()
	authored.energy_cost = 3.0
	authored.cooldown_tag = COOLDOWN
	authored.cooldown_turns = 2
	var scene: PackedScene = PackedScene.new()
	var packed: Error = scene.pack(authored)
	authored.free()
	return scene if packed == OK else null

func _run_rpg() -> void:
	var shared: BattlerAttributes = BattlerAttributes.new()
	var scene: PackedScene = _strike_scene()
	var hero: Battler = _battler("Hero", shared, scene)
	var enemy: Battler = _battler("Enemy", shared)
	var valid: bool = hero.granted.size() == 1
	if not valid:
		hero.asc.cleanup()
		enemy.asc.cleanup()
		get_tree().quit(1)
		return
	var handle: GameplayAbilityHandle = hero.granted[0]
	var script_grant: GameplayAbilityHandle = enemy.asc.give_ability_script(Strike)
	valid = script_grant.is_valid() and valid
	var aim: Array[Battler] = [enemy]
	enemy.downed.connect(_count_down)
	hero.turn_finished.connect(_count_turn)
	valid = not hero.asc.can_activate_ability_handle(handle) and valid
	await hero.act(handle, aim)
	valid = is_equal_approx(enemy.attribute(HEALTH), 100.0) and valid
	hero.asc.set_attribute_base(ENERGY, 10.0)
	valid = is_equal_approx(hero.attribute(ENERGY), 6.0) and valid
	valid = is_zero_approx(enemy.attribute(ENERGY)) and valid
	valid = hero.asc.can_activate_ability_handle(handle) and valid
	await hero.act(handle, aim)
	valid = is_equal_approx(enemy.attribute(HEALTH), 40.0) and valid
	valid = is_equal_approx(hero.attribute(ENERGY), 3.0) and valid
	valid = hero.asc.has_tag_exact(COOLDOWN) and valid
	valid = not hero.asc.can_activate_ability_handle(handle) and valid
	hero.asc.advance_turn()
	enemy.asc.advance_turn()
	valid = not hero.asc.can_activate_ability_handle(handle) and valid
	hero.asc.advance_turn()
	enemy.asc.advance_turn()
	valid = not hero.asc.has_tag_exact(COOLDOWN) and valid
	valid = hero.asc.can_activate_ability_handle(handle) and valid
	await hero.act(handle, aim)
	valid = is_zero_approx(enemy.attribute(HEALTH)) and enemy.is_downed() and valid
	valid = downs == 1 and turns == 3 and is_zero_approx(hero.attribute(ENERGY)) and valid
	valid = is_equal_approx(hero.attribute(HEALTH), 100.0) and valid
	hero.asc.set_attribute_base(ENERGY, 6.0)
	hero.asc.set_attribute_base(MAX_ENERGY, 2.0)
	valid = is_equal_approx(hero.asc.get_attribute_base(ENERGY), 2.0) and valid
	hero.asc.cleanup()
	enemy.asc.cleanup()
	valid = hero.asc.get_ability_specs().is_empty() and enemy.asc.get_ability_specs().is_empty() and valid
	valid = hero.asc.get_active_effects().is_empty() and enemy.asc.get_active_effects().is_empty() and valid
	print("S6_RPG_DOWNS=", downs)
	print("S6_RPG_TURNS=", turns)
	print("S6_DOCUMENTED_RPG_OK=", valid)
	get_tree().quit(0 if valid else 1)
"""


def prepare_rpg(snapshot: Path, project: Path, evidence: Path) -> None:
    grouped = rpg_sources((snapshot / RPG_TUTORIAL).read_text(encoding="utf-8"))
    prepare_documented_project(project, evidence, RPG_TUTORIAL, grouped, RPG_DRIVER)
    (project / "rpg_example" / "strike.gd").write_text(RPG_STRIKE, encoding="utf-8")
