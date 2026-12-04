## Native prediction compensation using exact-value rollback.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotPredictionReversal extends GameplayPredictionReversalPort

var _owner: AbilitySystemComponent = null


func _init(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner)


func restore_attribute(
	name: StringName, identity: AttributeData, base: float, current: float, expected: float
) -> bool:
	if not is_available():
		return false
	var receipt: GameplayAttributeRollback = GameplayAttributeRollback.new()
	receipt.attribute_name = name
	receipt.identity = identity
	receipt.base_before = base
	receipt.current_before = current
	return receipt.restore_if_unchanged(_owner, expected)


func reverse_delta(name: StringName, delta: float) -> bool:
	if not is_available():
		return false
	_owner.set_attribute_base(name, _owner.get_attribute_base(name) - delta)
	return true


func remove_effect(handle: GameplayEffectHandle) -> bool:
	return is_available() and _owner.remove_active_effect_by_handle(handle)


func tag_count(tag: StringName) -> int:
	return _owner.tags.count_exact(tag) if is_available() else 0


func add_tag(tag: StringName) -> void:
	if is_available():
		_owner.add_tag(tag)


func remove_tag(tag: StringName) -> void:
	if is_available():
		_owner.remove_tag(tag)


func stop_animation(claim: GameplayAnimationOwnership) -> bool:
	if claim == null or not claim.still_holds():
		return false
	var surface: GameplayAnimationSurface = GameplayAnimationSurface.of(claim.mixer())
	if surface == null:
		return false
	surface.halt()
	claim.release()
	return true


func stop_cue(tag: StringName, handle: GameplayCueHandle) -> bool:
	if not is_available() or handle == null:
		return false
	_owner.deactivate_persistent_cue(handle, GameplayCueParams.for_target(tag, null, null, 0.0))
	return true
