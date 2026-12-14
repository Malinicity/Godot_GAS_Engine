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
var _write_order: Array[StringName] = []
var _closed: bool = false
var _failed: bool = false
var _refused_dependency: bool = false


## All writes must still target their staged storage before any write is admitted.
## The commit path itself invokes no gameplay hooks or publication callbacks.
static func commit_batch(
	attributes: GameplayAttributeRuntime, staged_writes: Array[AttributeBaseMutation],
	owned: GameplayAttributeWriteJournal = null
) -> bool:
	if attributes != null and attributes.has_dependent_bounds() and not staged_writes.is_empty():
		var plan: GameplayAttributeDependencyPlan = GameplayAttributeDependencyPlan.prepare(attributes, staged_writes)
		if plan == null:
			return false
		return commit_plan(attributes, plan, owned)
	return commit_prepared_batch(attributes, staged_writes, owned)


## Commit the prepared graph with optional ownership of every implicit clamp.
## Currents are installed by recomposition once membership is settled.
static func commit_plan(
	attributes: GameplayAttributeRuntime, plan: GameplayAttributeDependencyPlan,
	owned: GameplayAttributeWriteJournal = null
) -> bool:
	if plan == null or not plan.matches(attributes):
		return false
	var prepared: Array[AttributeBaseMutation] = plan.writes()
	if not commit_prepared_batch(attributes, prepared, owned):
		return false
	for staged: AttributeBaseMutation in prepared:
		if staged.execute_data != null:
			staged.execute_data.committed_base = staged.committed_base_value
	return true


## No reevaluation or callbacks at the native commit boundary.
static func commit_prepared_batch(
	attributes: GameplayAttributeRuntime, staged_writes: Array[AttributeBaseMutation],
	owned: GameplayAttributeWriteJournal = null
) -> bool:
	if not can_commit_batch(attributes, staged_writes, owned):
		return false
	for staged: AttributeBaseMutation in staged_writes:
		if owned == null:
			if not attributes.commit_base_write(staged).is_ok():
				return false
		else:
			owned.commit_write(attributes, staged)
			if not owned.is_valid():
				return false
	return true


static func can_commit_batch(
	attributes: GameplayAttributeRuntime, staged_writes: Array[AttributeBaseMutation],
	owned: GameplayAttributeWriteJournal = null
) -> bool:
	if attributes == null or (owned != null and not owned.is_valid()):
		return false
	var seen: Array[StringName] = []
	for staged: AttributeBaseMutation in staged_writes:
		if staged == null or seen.has(staged.attribute_name) or not is_finite(staged.committed_base_value):
			return false
		var identity: AttributeData = attributes.find(staged.attribute_name)
		if not staged.still_matches(identity):
			return false
		if owned != null:
			var entry: Entry = owned._entries.get(staged.attribute_name)
			if entry != null and (entry.conflicted or entry.before.identity != identity or entry.revision != identity.base_revision()):
				return false
		seen.append(staged.attribute_name)
	return true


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
	# One preimage per storage; compensate in reverse last-write order.
	_write_order.erase(staged.attribute_name)
	_write_order.append(staged.attribute_name)


func is_valid() -> bool:
	return not _closed and not _failed and not _refused_dependency


## A failed dependency admission does not itself imply failed compensation.
func refuse_dependency() -> void:
	_refused_dependency = true


## Check every owned receipt, including one superseded by a later callback.
func owns_committed_writes(owner: AbilitySystemComponent) -> bool:
	if not is_valid():
		return false
	for entry: Entry in _entries.values():
		if not _owns(entry, owner):
			return false
	return true


## Verify ownership of a changed native storage without adopting its write.
func owns_storage(name: StringName, storage: AttributeData) -> bool:
	var entry: Entry = _entries.get(name)
	return entry != null and not entry.conflicted and entry.before.identity == storage and entry.revision == storage.base_revision()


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
	for index: int in range(_write_order.size() - 1, -1, -1):
		var entry: Entry = _entries[_write_order[index]]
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
	_write_order.clear()
