## Storage and revision preimages for a pure hook or an explicit owned hook.
## Detection is not arbitrary-code rollback: external writes remain external.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAttributeWriteFence extends RefCounted


class Reading extends RefCounted:
	var identity: AttributeData = null
	var base_revision: int = -1
	var current_revision: int = -1


var _readings: Dictionary[StringName, Reading] = {}


static func capture(runtime: GameplayAttributeRuntime) -> GameplayAttributeWriteFence:
	var fence: GameplayAttributeWriteFence = GameplayAttributeWriteFence.new()
	for name: StringName in runtime.all_attribute_names():
		var storage: AttributeData = runtime.find(name)
		if storage == null:
			continue
		var row: Reading = Reading.new()
		row.identity = storage
		row.base_revision = storage.base_revision()
		row.current_revision = storage.current_revision()
		fence._readings[name] = row
	return fence


func unchanged(runtime: GameplayAttributeRuntime) -> bool:
	if runtime == null or runtime.all_attribute_names().size() != _readings.size():
		return false
	for name: StringName in _readings:
		var row: Reading = _readings[name]
		if runtime.find(name) != row.identity or row.identity.base_revision() != row.base_revision or row.identity.current_revision() != row.current_revision:
			return false
	return true


## A scalar prediction receipt cannot own an implicit sibling debit.
func only_base_changed(runtime: GameplayAttributeRuntime, allowed: StringName) -> bool:
	if runtime == null or runtime.all_attribute_names().size() != _readings.size():
		return false
	for name: StringName in _readings:
		var row: Reading = _readings[name]
		if runtime.find(name) != row.identity:
			return false
		if name != allowed and row.identity.base_revision() != row.base_revision:
			return false
	return true


## Derived currents can legitimately recompose; durable changes must belong
## to the explicit journal, not merely have happened inside its callback.
func owned_base_changes(runtime: GameplayAttributeRuntime, journal: GameplayAttributeWriteJournal) -> bool:
	if runtime == null or runtime.all_attribute_names().size() != _readings.size():
		return false
	for name: StringName in _readings:
		var row: Reading = _readings[name]
		if runtime.find(name) != row.identity:
			return false
		if row.identity.base_revision() != row.base_revision and not journal.owns_storage(name, row.identity):
			return false
	return true
