## Per-application capture ownership. Definition identity keys a snapshot; live reads never persist.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCaptureLedger extends RefCounted

var _entries: Dictionary[GameplayAttributeCaptureDefinition, GameplayCapturedAttribute] = {}


func register(definition: GameplayAttributeCaptureDefinition) -> bool:
	if definition == null or definition.resolved_attribute_name() == &"":
		return false
	if not _entries.has(definition):
		var captured: GameplayCapturedAttribute = GameplayCapturedAttribute.new()
		captured.definition = definition
		_entries[definition] = captured
	return true


func copied() -> GameplayCaptureLedger:
	var copy: GameplayCaptureLedger = GameplayCaptureLedger.new()
	for definition: GameplayAttributeCaptureDefinition in _entries:
		var original: GameplayCapturedAttribute = _entries[definition]
		var captured: GameplayCapturedAttribute = GameplayCapturedAttribute.new()
		captured.definition = definition
		captured.has_snapshot = original.has_snapshot
		captured.snapshot_value = original.snapshot_value
		copy._entries[definition] = captured
	return copy


func snapshot(
	actor: GameplayAttributeCaptureDefinition.Actor, reader: GameplayEvaluationReadPort
) -> bool:
	var ok: bool = true
	for definition: GameplayAttributeCaptureDefinition in _entries:
		if definition.actor != actor or definition.policy != GameplayAttributeCaptureDefinition.Policy.SNAPSHOT:
			continue
		var captured: GameplayCapturedAttribute = _entries[definition]
		if captured.has_snapshot:
			continue
		var result: AttributeCaptureResult = _read(definition, reader)
		if not result.is_ok():
			ok = false
			continue
		captured.has_snapshot = true
		captured.snapshot_value = result.value
	return ok


func resolve(
	definition: GameplayAttributeCaptureDefinition, reader: GameplayEvaluationReadPort
) -> AttributeCaptureResult:
	if definition == null:
		return _read(definition, reader)
	if definition.policy == GameplayAttributeCaptureDefinition.Policy.SNAPSHOT:
		var captured: GameplayCapturedAttribute = _entries.get(definition)
		if captured != null and captured.has_snapshot:
			var result: AttributeCaptureResult = AttributeCaptureResult.new()
			result.value = captured.snapshot_value
			return result
	return _read(definition, reader)


static func _read(
	definition: GameplayAttributeCaptureDefinition, reader: GameplayEvaluationReadPort
) -> AttributeCaptureResult:
	var result: AttributeCaptureResult = AttributeCaptureResult.new()
	if definition == null or definition.resolved_attribute_name() == &"":
		result.status = AttributeCaptureResult.Status.INVALID_DEFINITION
		return result
	if reader == null or not reader.is_available():
		result.status = (
			AttributeCaptureResult.Status.SOURCE_MISSING
			if definition.actor == GameplayAttributeCaptureDefinition.Actor.SOURCE
			else AttributeCaptureResult.Status.TARGET_MISSING
		)
		return result
	return reader.read_attribute(definition.attribute_ref(), definition.value)
