## Copied attribute values used for pricing a fractional cost.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCostReferenceReading extends RefCounted


var base_value: float = 0.0
var current_value: float = 0.0


func _init(base: float, current: float) -> void:
	base_value = base
	current_value = current
