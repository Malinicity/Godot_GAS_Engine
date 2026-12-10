"""Materialize exact standalone public guide examples and exercise their authored contracts."""
from __future__ import annotations

from pathlib import Path

from s6_documentation import GUIDES, digest, fenced_blocks, prepare_documented_project

SAMPLES = (
    ("attributes.md", "CharacterAttributes", "character_attributes"),
    ("abilities/ability-tasks.md", "AbilityTaskWaitLanded", "ability_task_wait_landed"),
    ("gameplay-effects/components.md", "BelowHalfHealthRequirement", "below_half_health_requirement"),
    ("gameplay-effects/executions-and-context.md", "WeaponDamageExecution", "weapon_damage_execution"),
    ("gameplay-effects/executions-and-context.md", "CriticalHitPayload", "critical_hit_payload"),
    ("gameplay-effects/modifiers-and-magnitudes.md", "MissingHealthCalculation", "missing_health_calculation"),
)


def guide_sources(root: Path) -> dict[str, list[dict]]:
    found = {}
    cached = {}
    for relative, symbol, filename in SAMPLES:
        document = GUIDES + relative
        if document not in cached:
            cached[document] = fenced_blocks((root / document).read_text(encoding="utf-8"))
        matches = [block for block in cached[document]
                   if block["language"] == "gdscript" and block["closed"]
                   and block["source"].startswith("class_name " + symbol + " extends ")]
        if len(matches) != 1:
            raise ValueError("Expected exactly one documented class: " + symbol)
        found["guide_examples/" + filename + ".gd"] = [{**matches[0], "document": document}]
    return found


def mark_guide_inventory(root: Path, inventory: dict) -> None:
    entries = {(entry["path"], entry["line"]): entry for entry in inventory["entries"]}
    samples = guide_sources(root)
    for filename, blocks in samples.items():
        block = blocks[0]
        entry = entries.get((block["document"], block["opening_line"]))
        if entry is None or entry["sha256"] != digest(block["source"]):
            raise ValueError("Documented guide inventory disagrees with extracted source: " + filename)
        entry["execution_contract"] = "S5 documented guides"
        entry["guide_filename"] = filename
    inventory["guide_files"] = len(samples)
    inventory["scope"] = ("source inventory; named quickstart, damage, RPG and guide scripts have "
                          "acceptance contracts; other fragments and external paths are not certified")


GUIDE_DRIVER = """extends Node

const HEALTH: StringName = &"health"
const MANA: StringName = &"mana"

func _ready() -> void:
	call_deferred("_run_guides")

func _check_authored_resources() -> bool:
	var original: CriticalHitPayload = CriticalHitPayload.new()
	original.multiplier = 2.5
	var copied: CriticalHitPayload = original.create_application_copy() as CriticalHitPayload
	var execution: WeaponDamageExecution = WeaponDamageExecution.new()
	var captures: Array[GameplayAttributeCaptureDefinition] = execution.required_captures()
	var valid: bool = copied != null and copied != original and is_equal_approx(copied.multiplier, 2.5)
	if copied != null:
		copied.multiplier = 4.0
		valid = is_equal_approx(original.multiplier, 2.5) and valid
	var outputs: Array[StringName] = execution.declared_output_attributes()
	valid = outputs.size() == 1 and outputs[0] == HEALTH and valid
	valid = captures.size() == 2 and valid
	if captures.size() == 2:
		valid = captures[0].actor == GameplayAttributeCaptureDefinition.Actor.SOURCE and valid
		valid = captures[0].policy == GameplayAttributeCaptureDefinition.Policy.SNAPSHOT and valid
		valid = captures[1].actor == GameplayAttributeCaptureDefinition.Actor.TARGET and valid
		valid = captures[1].policy == GameplayAttributeCaptureDefinition.Policy.LIVE and valid
	var owner: GameplayAbility = GameplayAbility.new()
	var task: AbilityTaskWaitLanded = AbilityTaskWaitLanded.create(owner, null)
	valid = task.owner_ability == owner and task.body == null and task.debug_description() == "landing" and valid
	task.start()
	valid = task.is_finished() and task.state == GameplayAbilityTask.State.CANCELLED and valid
	valid = task.terminal_result() != null and valid
	if task.terminal_result() != null:
		valid = task.terminal_result().reason() == GameplayAbilityTask.CancelReason.MANUAL and valid
	task.advance_time(1.0)
	valid = task.state == GameplayAbilityTask.State.CANCELLED and valid
	print("S6_GUIDE_NULL_TASK_CANCELLED=", task.state == GameplayAbilityTask.State.CANCELLED)
	task = null
	owner.free()
	return valid

class WeaponStats extends AttributeSet:
	@export var health: AttributeData = AttributeData.new(100.0)
	@export var attack: AttributeData = AttributeData.new(20.0)
	@export var armor: AttributeData = AttributeData.new(8.0)

	func _init() -> void:
		health = AttributeData.new(100.0)
		attack = AttributeData.new(20.0)
		armor = AttributeData.new(8.0)

func _weapon_actor() -> AbilitySystemComponent:
	var actor: Node = Node.new()
	add_child(actor)
	var component: AbilitySystemComponent = AbilitySystemComponent.new()
	component.attribute_sets = [WeaponStats.new()] as Array[AttributeSet]
	actor.add_child(component)
	return component

func _check_weapon_damage() -> bool:
	var attacker: AbilitySystemComponent = _weapon_actor()
	var defender: AbilitySystemComponent = _weapon_actor()
	var effect: GameplayEffect = GameplayEffect.new()
	effect.resource_name = "Weapon hit"
	effect.policy = GameplayEffect.DurationPolicy.INSTANT
	effect.executions = [WeaponDamageExecution.new()] as Array[GameplayExecutionCalculation]
	defender.apply_gameplay_effect(effect, attacker)
	var valid: bool = is_equal_approx(defender.get_attribute_base(HEALTH), 78.0)
	valid = is_equal_approx(defender.get_attribute_current(HEALTH), 78.0) and valid
	defender.set_attribute_base(&"armor", 100.0)
	defender.apply_gameplay_effect(effect, attacker)
	valid = is_equal_approx(defender.get_attribute_base(HEALTH), 77.0) and valid
	valid = is_equal_approx(defender.get_attribute_current(HEALTH), 77.0) and valid
	valid = is_equal_approx(attacker.get_attribute_base(HEALTH), 100.0) and valid
	valid = defender.get_active_effects().is_empty() and valid
	print("S6_GUIDE_WEAPON_HEALTH=", int(defender.get_attribute_base(HEALTH)))
	attacker.cleanup()
	defender.cleanup()
	return valid

func _run_guides() -> void:
	var first: CharacterAttributes = CharacterAttributes.new()
	var second: CharacterAttributes = CharacterAttributes.new()
	var valid: bool = first.health != second.health and first.mana != second.mana
	var actor: Node = Node.new()
	add_child(actor)
	var component: AbilitySystemComponent = AbilitySystemComponent.new()
	component.attribute_sets = [first] as Array[AttributeSet]
	actor.add_child(component)
	valid = is_equal_approx(component.get_attribute_base(HEALTH), 100.0) and valid
	valid = is_equal_approx(component.get_attribute_current(MANA), 50.0) and valid
	var requirement: BelowHalfHealthRequirement = BelowHalfHealthRequirement.new()
	var request: GameplayEffectComponentApplyRequest = GameplayEffectComponentApplyRequest.new()
	valid = not requirement.can_apply(request).is_allowed() and valid
	request.target_asc = component
	valid = not requirement.can_apply(request).is_allowed() and valid
	component.set_attribute_base(HEALTH, 50.0)
	valid = not requirement.can_apply(request).is_allowed() and valid
	component.set_attribute_base(HEALTH, 40.0)
	valid = requirement.can_apply(request).is_allowed() and valid
	var magnitude: MissingHealthCalculation = MissingHealthCalculation.new()
	var missing: GameplayMagnitudeResult = magnitude.calculate(GameplayMagnitudeContext.of(null, null, component))
	valid = missing.is_ok() and is_equal_approx(missing.value, 60.0) and valid
	var absent: GameplayMagnitudeResult = magnitude.calculate(GameplayMagnitudeContext.of(null, null, null))
	valid = not absent.is_ok() and valid
	valid = is_equal_approx(second.health.base_value, 100.0) and valid
	valid = _check_authored_resources() and valid
	valid = _check_weapon_damage() and valid
	component.cleanup()
	valid = component.get_ability_specs().is_empty() and component.get_active_effects().is_empty() and valid
	print("S6_GUIDE_MISSING_HEALTH=", int(missing.value))
	print("S6_DOCUMENTED_GUIDES_OK=", valid)
	get_tree().quit(0 if valid else 1)
"""


def prepare_guides(snapshot: Path, project: Path, evidence: Path) -> None:
    prepare_documented_project(project, evidence, GUIDES, guide_sources(snapshot), GUIDE_DRIVER)
