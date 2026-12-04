## Read-only cost pricing and affordability boundary.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCostPricingPort extends RefCounted


func is_available() -> bool:
	return false


func costs_ignored() -> bool:
	return false


func has_attribute(_name: StringName) -> bool:
	return false


func find_reference(_set_name: StringName, _attribute_name: StringName) -> GameplayCostReferenceReading:
	return null
