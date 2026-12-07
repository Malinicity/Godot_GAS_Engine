## Explicit ownership of actual base writes made by a reversible cost.
## A callback is not implicitly part of the debit: later writes invalidate
## the receipt instead of being overwritten during compensation.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAttributeWriteJournal extends RefCounted


class Entry extends RefCounted:
	var before: GameplayAttributeRollback = null
	var revision: int = -1
	var conflicted: bool = false


var _entries: Dictionary[StringName, Entry] = {}
var _closed: bool = false
var _failed: bool = false


## Called at the actual storage write, before effect publication.
func commit_write(attributes: GameplayAttributeRuntime, staged: AttributeBaseMutation) -> void:
	if _closed:
		_failed = true
		return
	var identity: AttributeData = attributes.find(staged.attribute_name)
	if identity == null:
		_failed = true
		return
	var entry: Entry = _entries.get(staged.attribute_name)
	var previous: GameplayAttributeRollback = GameplayAttributeRollback.capture_storage(staged.attribute_name, identity)
	if entry != null and (entry.before.identity != identity or entry.revision != identity.base_revision()):
		entry.conflicted = true
		_failed = true
		return
	var mutation: AttributeMutationResult = attributes.commit_base_write(staged)
	if not mutation.is_ok():
		_failed = true
		return
	if not mutation.base_changed:
		return
	if entry == null:
		entry = Entry.new()
		entry.before = previous
		_entries[staged.attribute_name] = entry
	entry.revision = identity.base_revision()


func is_valid() -> bool:
	return not _closed and not _failed


## Restore only this journal's writes, and only while the storage still has
## the revision we committed. Recompose once, after all restorable writes.
func compensate(owner: AbilitySystemComponent) -> bool:
	if _closed:
		return false
	_closed = true
	var restored: bool = not _failed
	if _entries.is_empty():
		return restored
	if not is_instance_valid(owner) or owner._disposed:
		return false
	var changed: bool = false
	var verified: Array[Entry] = []
	for entry: Entry in _entries.values():
		if not _owns(entry, owner):
			restored = false
			continue
		var mutation: AttributeMutationResult = entry.before.restore_base(owner)
		if mutation == null or not mutation.is_ok():
			restored = false
			continue
		entry.revision = entry.before.identity.base_revision()
		verified.append(entry)
		changed = changed or mutation.base_changed
	if changed:
		owner.effects.recompose_and_emit(null)
	for entry: Entry in verified:
		if not _owns(entry, owner) or not is_equal_approx(entry.before.identity.base_value, entry.before.base_before):
			restored = false
	return restored


func _owns(entry: Entry, owner: AbilitySystemComponent) -> bool:
	return (
		not entry.conflicted and is_instance_valid(owner) and not owner._disposed
		and entry.before.matches_storage(owner)
		and entry.before.identity.base_revision() == entry.revision
	)


func release() -> void:
	_closed = true
	_entries.clear()
