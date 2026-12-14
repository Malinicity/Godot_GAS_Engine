## Prediction compensation operations.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayPredictionReversalPort extends RefCounted


## Nonzero native target identity permits checking a pinned routing receipt.
## Pure injected ports can retain identity zero and provide their own lifetime.
func target_identity() -> int:
	return 0


func target_generation() -> int:
	return -1


func is_available() -> bool:
	return false


func restore_attribute(
	_name: StringName, _identity: AttributeData, _base: float, _current: float, _expected: float
) -> bool:
	return false


func reverse_delta(_name: StringName, _delta: float) -> bool:
	return false


func remove_effect(_handle: GameplayEffectHandle) -> bool:
	return false


func tag_storage_identity() -> GameplayTagState.ReceiptIdentity:
	return null


func tag_revision() -> int:
	return -1


func tag_count(_tag: StringName) -> int:
	return 0


func restore_tag(
	_tag: StringName, _old_count: int, _new_count: int,
	_storage: GameplayTagState.ReceiptIdentity, _revision: int
) -> bool:
	return false


func add_tag(_tag: StringName) -> void:
	pass


func remove_tag(_tag: StringName) -> void:
	pass


func stop_animation(_claim: GameplayAnimationClaim) -> bool:
	return false


func stop_cue(_tag: StringName, _handle: GameplayCueHandle) -> bool:
	return false
