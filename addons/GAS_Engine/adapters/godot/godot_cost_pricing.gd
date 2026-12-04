## Native cost reader and authored affordability rules.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotCostPricing extends GameplayCostPricingPort

var _owner: AbilitySystemComponent = null


func _init(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner)


func costs_ignored() -> bool:
	return GasDebugOptions.costs_ignored()


func has_attribute(name: StringName) -> bool:
	return is_available() and _owner.has_attribute(name)


func find_reference(reference: GameplayAttributeRef) -> AttributeData:
	return _owner.attributes.find_by_ref(reference) if is_available() else null


func can_afford(effect: GameplayEffect) -> bool:
	return is_available() and _owner.can_afford_cost(effect, 1.0)
