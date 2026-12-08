## Shared authored scaling parameters for attribute and custom magnitudes.
## Their curve order differs; this class owns only their common scalar data.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayShapedMagnitude extends GameplayMagnitude

@export var coefficient: GameplayScalableFloat = null:
	set(next):
		if not _definition_frozen:
			coefficient = next
@export var pre_add: GameplayScalableFloat = null:
	set(next):
		if not _definition_frozen:
			pre_add = next
@export var post_add: GameplayScalableFloat = null:
	set(next):
		if not _definition_frozen:
			post_add = next


## Called on the detached wrapper, not on the authoring Resource.
func freeze_definition() -> void:
	if _definition_frozen:
		return
	coefficient = detached_scalar(coefficient)
	pre_add = detached_scalar(pre_add)
	post_add = detached_scalar(post_add)
	super.freeze_definition()


static func detached_scalar(value: GameplayScalableFloat) -> GameplayScalableFloat:
	if not GameplayScalableFloat.is_builtin_definition(value):
		return value
	var reading: GameplayScalableFloat = value.duplicate(false) as GameplayScalableFloat
	reading.freeze_definition()
	return reading
