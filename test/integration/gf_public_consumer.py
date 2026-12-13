"""Strict external consumer source, including the public GF reading contract."""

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
	var readings_ok: bool = _exercise_readings(handle)
	print("GF_PUBLIC_READINGS_OK=", readings_ok)
	ok = ok and readings_ok
	var payloads_ok: bool = _exercise_payloads()
	print("GF_PUBLIC_PAYLOADS_OK=", payloads_ok)
	ok = ok and payloads_ok
	print("S5_UNSELECTED_PRESENT=", ResourceLoader.exists("res://unselected_scene.tscn"))
	print("S5_CONSUMER_OK=", ok)
	asc.cleanup()
	get_tree().quit(0 if ok else 1)


func _exercise_readings(handle: GameplayAbilityHandle) -> bool:
	var attribute: AttributeData.Reading = asc.read_attribute(&"health")
	var ability: GameplayAbilitySpec.Reading = asc.read_ability(handle)
	var effect: GameplayEffect = GameplayEffect.new()
	effect.policy = GameplayEffect.DurationPolicy.INFINITE
	var active: ActiveGameplayEffect = asc.apply_gameplay_effect(effect)
	if attribute == null or ability == null or active == null:
		return false
	var effect_handle: GameplayEffectHandle = active.handle
	var reading: ActiveGameplayEffect.Reading = asc.read_active_effect(effect_handle)
	if reading == null:
		return false
	var base: float = attribute.base_value
	var level: float = ability.level
	var stacks: int = reading.stack_count
	attribute.base_value = -999.0
	ability.level = 999.0
	ability.dynamic_tags.append(&"Consumer.Live")
	reading.stack_count = 999
	reading.granted_tags.append(&"Consumer.Live")
	var fresh_attribute: AttributeData.Reading = asc.read_attribute(&"health")
	var fresh_ability: GameplayAbilitySpec.Reading = asc.read_ability(handle)
	var fresh_effect: ActiveGameplayEffect.Reading = asc.read_active_effect(effect_handle)
	if fresh_attribute == null or fresh_ability == null or fresh_effect == null:
		return false
	var ok: bool = fresh_attribute.base_value == base and fresh_ability.level == level and fresh_effect.stack_count == stacks
	ok = ok and not fresh_ability.dynamic_tags.has(&"Consumer.Live") and not fresh_effect.granted_tags.has(&"Consumer.Live")
	ok = ok and asc.read_attribute(&"Consumer.Missing") == null
	return ok


class PayloadValues extends RefCounted:
	var values: Array[float] = [1.0, 2.0]


class NestedPayload extends GameplayEffectContextPayload:
	var data: PayloadValues = PayloadValues.new()

	func create_application_copy() -> GameplayEffectContextPayload:
		var detached: NestedPayload = NestedPayload.new()
		detached.data.values.assign(data.values)
		return detached


class InvalidAliasPayload extends GameplayEffectContextPayload:
	func create_application_copy() -> GameplayEffectContextPayload:
		return self


func _exercise_payloads() -> bool:
	var context: GameplayEffectContext = GameplayEffectContext.new(self)
	var original: NestedPayload = NestedPayload.new()
	if not context.add_payload(original):
		return false
	var left: GameplayEffectContext = context.create_application_copy()
	var right: GameplayEffectContext = context.create_application_copy()
	if left == null or right == null:
		return false
	var a: NestedPayload = left.payloads[0] as NestedPayload
	var b: NestedPayload = right.payloads[0] as NestedPayload
	if a == null or b == null:
		return false
	a.data.values[0] = 999.0
	a.data.values.append(3.0)
	var invalid: GameplayEffectContext = GameplayEffectContext.new(self)
	if not invalid.add_payload(InvalidAliasPayload.new()):
		return false
	return original.data.values.size() == 2 and original.data.values[0] == 1.0 and b.data.values.size() == 2 and b.data.values[0] == 1.0 and invalid.create_application_copy() == null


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
