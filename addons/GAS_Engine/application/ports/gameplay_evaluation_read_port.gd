## Read-only evaluation inputs; no native entity dependency.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEvaluationReadPort extends RefCounted


func is_available() -> bool:
	return false


func read_attribute(
	_reference: GameplayAttributeRef, _reading: GameplayAttributeCaptureDefinition.Value
) -> AttributeCaptureResult:
	var result: AttributeCaptureResult = AttributeCaptureResult.new()
	result.status = AttributeCaptureResult.Status.ATTRIBUTE_NOT_FOUND
	return result


func read_channel(reference: GameplayAttributeRef, _channel: int) -> AttributeCaptureResult:
	return read_attribute(reference, GameplayAttributeCaptureDefinition.Value.CURRENT)


func held_tags() -> Array[StringName]:
	var empty: Array[StringName] = []
	return empty


func matches(_query: GameplayTagQuery) -> bool:
	return false


func channel_folded() -> bool:
	return false
