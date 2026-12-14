## Native cost reader and authored affordability rules.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotCostPricing extends GameplayCostPreviewPort

var _owner: AbilitySystemComponent = null


func _init(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner)


func costs_ignored() -> bool:
	return GasDebugOptions.costs_ignored()


func has_attribute(name: StringName) -> bool:
	return is_available() and _owner.has_attribute(name)


func find_reference(set_name: StringName, attribute_name: StringName) -> GameplayCostReferenceReading:
	if not is_available():
		return null
	var reference: GameplayAttributeRef = GameplayAttributeRef.new()
	reference.set_name = set_name
	reference.attribute_name = attribute_name
	var data: AttributeData = _owner.attributes.find_by_ref(reference)
	if data == null:
		return null
	return GameplayCostReferenceReading.new(data.base_value, data.current_value)


func can_afford(effect: GameplayEffect) -> bool:
	return is_available() and _owner.can_afford_cost(effect, 1.0)
