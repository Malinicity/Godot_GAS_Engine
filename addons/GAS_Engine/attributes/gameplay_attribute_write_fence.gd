## Storage and revision preimages for pure/owned hooks. Capture one native
## storage projection per boundary; packed revisions avoid per-attribute
## RefCounted allocations while preserving identity, ABA and sibling checks.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAttributeWriteFence extends RefCounted

var _storage: Dictionary[StringName, AttributeData] = {}
var _base: PackedInt64Array = PackedInt64Array()
var _current: PackedInt64Array = PackedInt64Array()


static func capture(runtime: GameplayAttributeRuntime) -> GameplayAttributeWriteFence:
	var fence: GameplayAttributeWriteFence = GameplayAttributeWriteFence.new()
	fence._storage = runtime.storage_snapshot()
	for name: StringName in fence._storage:
		var held: AttributeData = fence._storage[name]
		fence._base.append(held.base_revision())
		fence._current.append(held.current_revision())
	return fence


func unchanged(runtime: GameplayAttributeRuntime) -> bool:
	return _check(runtime, true, &"", null)


func only_base_changed(runtime: GameplayAttributeRuntime, allowed: StringName) -> bool:
	return _check(runtime, false, allowed, null)


func owned_base_changes(runtime: GameplayAttributeRuntime, journal: GameplayAttributeWriteJournal) -> bool:
	return _check(runtime, false, &"", journal)


func _check(
	runtime: GameplayAttributeRuntime, exact: bool, allowed: StringName,
	journal: GameplayAttributeWriteJournal
) -> bool:
	if runtime == null:
		return false
	var current: Dictionary[StringName, AttributeData] = runtime.storage_snapshot()
	if current.size() != _storage.size():
		return false
	var index: int = 0
	for name: StringName in _storage:
		var held: AttributeData = _storage[name]
		if current.get(name) != held:
			return false
		if exact and held.current_revision() != _current[index]:
			return false
		if held.base_revision() != _base[index] and (exact or name != allowed):
			if exact or journal == null or not journal.owns_storage(name, held):
				return false
		index += 1
	return true
