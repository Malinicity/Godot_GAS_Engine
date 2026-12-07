## Shared authored scaling parameters for attribute and custom magnitudes.
## Their curve order differs; this class owns only their common scalar data.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayShapedMagnitude extends GameplayMagnitude

const ScalableFloatScript = preload("res://addons/GAS_Engine/magnitudes/gameplay_scalable_float.gd")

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
	if value == null or value.get_script() != ScalableFloatScript:
		return value
	var reading: GameplayScalableFloat = value.duplicate(false) as GameplayScalableFloat
	reading.freeze_definition()
	return reading
