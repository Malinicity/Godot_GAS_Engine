## Native live attribute and tag reader.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEvaluationRead extends GameplayEvaluationReadPort

var _owner: AbilitySystemComponent = null


func _init(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner)


func read_attribute(
	reference: GameplayAttributeRef, reading: GameplayAttributeCaptureDefinition.Value
) -> AttributeCaptureResult:
	var result: AttributeCaptureResult = AttributeCaptureResult.new()
	var found: AttributeData = _owner.attributes.find_by_ref(reference) if is_available() else null
	if found == null:
		result.status = AttributeCaptureResult.Status.ATTRIBUTE_NOT_FOUND
		return result
	result.value = found.base_value if reading == GameplayAttributeCaptureDefinition.Value.BASE else found.current_value
	if not is_finite(result.value):
		result.status = AttributeCaptureResult.Status.NON_FINITE_VALUE
		result.value = 0.0
	return result


func read_channel(reference: GameplayAttributeRef, channel: int) -> AttributeCaptureResult:
	var result: AttributeCaptureResult = AttributeCaptureResult.new()
	if not is_available() or _owner.attributes.find_by_ref(reference) == null:
		result.status = AttributeCaptureResult.Status.ATTRIBUTE_NOT_FOUND
		return result
	result.value = _owner.attributes.value_up_to_channel(reference.attribute_name, channel, reference)
	return result


func held_tags() -> Array[StringName]:
	var found: Array[StringName] = []
	if is_available():
		found.assign(_owner.tags.active_tags())
	return found


func matches(query: GameplayTagQuery) -> bool:
	return is_available() and query.matches_runtime(_owner.tags)


func channel_folded() -> bool:
	return is_available() and _owner.uses_channel_folded_contracts()
