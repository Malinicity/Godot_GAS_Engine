## Per-application capture ownership. Definition identity keys a snapshot; live reads never persist.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCaptureLedger extends RefCounted

var _entries: Dictionary[GameplayAttributeCaptureDefinition, GameplayCapturedAttribute] = {}


func register(definition: GameplayAttributeCaptureDefinition) -> bool:
	if definition == null:
		return false
	if _entries.has(definition):
		return true
	var reading: GameplayAttributeCaptureDefinition = definition.detached_reading()
	if reading.resolved_attribute_name() == &"":
		return false
	var captured: GameplayCapturedAttribute = GameplayCapturedAttribute.new()
	captured.definition = reading
	_entries[definition] = captured
	return true


func copied() -> GameplayCaptureLedger:
	var copy: GameplayCaptureLedger = GameplayCaptureLedger.new()
	for definition: GameplayAttributeCaptureDefinition in _entries:
		var original: GameplayCapturedAttribute = _entries[definition]
		var captured: GameplayCapturedAttribute = GameplayCapturedAttribute.new()
		captured.definition = original.definition
		captured.has_snapshot = original.has_snapshot
		captured.snapshot_value = original.snapshot_value
		copy._entries[definition] = captured
	return copy


func snapshot(
	actor: GameplayAttributeCaptureDefinition.Actor, reader: GameplayAttributeReadPort
) -> bool:
	var ok: bool = true
	for definition: GameplayAttributeCaptureDefinition in _entries:
		var captured: GameplayCapturedAttribute = _entries[definition]
		var reading: GameplayAttributeCaptureDefinition = captured.definition
		if reading.actor != actor or reading.policy != GameplayAttributeCaptureDefinition.Policy.SNAPSHOT:
			continue
		if captured.has_snapshot:
			continue
		var result: AttributeCaptureResult = _read(reading, reader)
		if not result.is_ok():
			ok = false
			continue
		captured.has_snapshot = true
		captured.snapshot_value = result.value
	return ok


func resolve(
	definition: GameplayAttributeCaptureDefinition, reader: GameplayAttributeReadPort
) -> AttributeCaptureResult:
	if definition == null:
		return _read(definition, reader)
	var reading: GameplayAttributeCaptureDefinition = reading_for(definition)
	var captured: GameplayCapturedAttribute = _entries.get(definition)
	if reading.policy == GameplayAttributeCaptureDefinition.Policy.SNAPSHOT and captured != null and captured.has_snapshot:
		var result: AttributeCaptureResult = AttributeCaptureResult.new()
		result.value = captured.snapshot_value
		return result
	return _read(reading, reader)


## Identity still keys each slot; its captured semantics choose the actor and read.
func reading_for(definition: GameplayAttributeCaptureDefinition) -> GameplayAttributeCaptureDefinition:
	if definition == null:
		return null
	var captured: GameplayCapturedAttribute = _entries.get(definition)
	return captured.definition if captured != null else definition


static func _read(
	definition: GameplayAttributeCaptureDefinition, reader: GameplayAttributeReadPort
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
