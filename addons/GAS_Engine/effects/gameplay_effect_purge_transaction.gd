## A provisional purge of `remove_effects_with_tags`, reversible until the
## incoming effect's own outcome is known.
##
## `GameplayEffectRuntime.apply()` promises a refusal is total: nothing
## observable happens. Purging before evaluating the incoming effect broke
## that promise, because the purge itself is observable - it drops tags and
## contributions and moves attributes - and an incoming effect that then
## failed left the purge applied anyway. The fix is not to purge after
## evaluating: the incoming is meant to see the state the purge leaves
## behind, not the state before it. So the purge still runs first, but stays
## reversible until the incoming effect's outcome is known.
##
## Owns no permanent registry. Everything needed to restore what it touched
## lives in the snapshot one instance holds for the one `apply()` call that
## created it.
##
## An effect matching more than one purge tag is removed once, in one pass
## over the registry in reverse order - the same order a single purge tag
## alone would have used. This differs from the old per-tag loop only when
## several purge tags and several effects interleave, which nothing in this
## codebase authors or tests; the one-pass shape is simpler and was not worth
## complicating to reproduce an unobserved corner of the old ordering.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectPurgeTransaction extends RefCounted

var _membership: GameplayEffectActiveRegistry = null
var _handles: GameplayEffectHandleRegistry = null
var _tags: GameplayTagRuntime = null
var _attributes: GameplayAttributeRuntime = null

## The effects removed, and the index each was removed from - so a rollback
## reinserts in the order that reconstructs the original array, not merely one
## that contains the same members.
var _removed: Array[ActiveGameplayEffect] = []
var _removed_at: Array[int] = []

## Parallel to `_removed`: whether each was actually attached at the moment
## it was purged. An inhibited effect's tags/contributions were never
## applied, so there is nothing to drop for it here and nothing to restore
## on rollback - touching them anyway would decrement a tag another active
## effect might still legitimately hold.
var _was_attached: Array[bool] = []

var _tag_removals: Array[GameplayTagState.ChangeReceipt] = []
var _tag_removal_ends: Array[int] = []
var _attribute_mutations: Array[AttributeMutationResult] = []

## True once commit() or rollback() has run, or immediately for a transaction
## that had nothing to purge. Guards both against running twice.
enum Settlement { OPEN, NO_WORK, COMMITTED, RESTORED, RESTORE_FAILED }

var _resolved: bool = false
var _staged: bool = false
var _settlement: GameplayEffectPurgeTransaction.Settlement = Settlement.OPEN
var _stage_ok: bool = true


#region Begin
## Detach every active effect `query` matches, silently: no signal fires
## until commit() says the incoming effect actually happened. A snapshot of
## what matched at this moment - an effect applied after this runs, even by
## the same incoming application, is never touched by it.
static func begin(
	membership: GameplayEffectActiveRegistry, handles: GameplayEffectHandleRegistry,
	tags: GameplayTagRuntime, attributes: GameplayAttributeRuntime, query: GameplayEffectQuery
) -> GameplayEffectPurgeTransaction:
	var transaction: GameplayEffectPurgeTransaction = open(membership, handles, tags, attributes)
	transaction.stage(query)
	return transaction


## Allocate separately so the runtime owns the transaction before callbacks.
static func open(
	membership: GameplayEffectActiveRegistry, handles: GameplayEffectHandleRegistry,
	tags: GameplayTagRuntime, attributes: GameplayAttributeRuntime
) -> GameplayEffectPurgeTransaction:
	var transaction: GameplayEffectPurgeTransaction = GameplayEffectPurgeTransaction.new()
	transaction._membership = membership
	transaction._handles = handles
	transaction._tags = tags
	transaction._attributes = attributes
	return transaction


func stage(query: GameplayEffectQuery) -> void:
	if _resolved or _staged:
		return
	_staged = true
	var empty: bool = query == null or query.is_empty()
	if _resolved:
		return
	if empty:
		_settlement = Settlement.NO_WORK
		_resolved = true
		_release()
		return

	var live: Array[ActiveGameplayEffect] = _membership.snapshot()
	live.reverse()
	for active: ActiveGameplayEffect in live:
		if _resolved:
			return
		if not _membership.contains(active) or not query.matches_with_tags(active, _tags):
			continue
		if _resolved:
			return
		if not _membership.contains(active):
			continue
		var at_index: int = _membership.extract(active)
		_removed.append(active)
		_removed_at.append(at_index)
		_was_attached.append(active.state_attached)
		if active.state_attached:
			for tag: StringName in active.granted_tags:
				_tag_removals.append(_tags.change_one(tag, false))
			_attributes.remove_contributions_of(active.application_order)
		_tag_removal_ends.append(_tag_removals.size())
		_handles.forget(active)

	if _resolved:
		return
	if _removed.is_empty():
		_settlement = Settlement.NO_WORK
		_resolved = true
		_release()
		return

	# A clamp hook may reset the entity during recomposition.
	var mutations: Array[AttributeMutationResult] = _attributes.recompose_all(true)
	if not _resolved:
		_attribute_mutations = mutations
		for mutation: AttributeMutationResult in mutations:
			if not mutation.is_ok():
				_stage_ok = false


func is_ready() -> bool:
	return _staged and _stage_ok and (_settlement == Settlement.OPEN or _settlement == Settlement.NO_WORK)


func settlement() -> GameplayEffectPurgeTransaction.Settlement:
	return _settlement


#endregion


#region Resolve
## Merge the provisional current changes with the incoming committed state.
## Only a net transition is published; no observer sees the temporary purge.
func take_attribute_changes(final: Array[AttributeMutationResult]) -> Array[AttributeMutationResult]:
	var merged: Array[AttributeMutationResult] = merge_attribute_changes(_attribute_mutations, final)
	_attribute_mutations.clear()
	return merged


## Also used when admission has no purge query: publication retains the exact
## same filtering, order and coalescing without allocating a transaction.
static func merge_attribute_changes(
	before: Array[AttributeMutationResult], final: Array[AttributeMutationResult]
) -> Array[AttributeMutationResult]:
	var combined: Dictionary[StringName, AttributeMutationResult] = {}
	for mutation: AttributeMutationResult in before:
		if mutation.current_changed:
			combined[mutation.attribute_name] = mutation
	for mutation: AttributeMutationResult in final:
		if not mutation.current_changed:
			continue
		var previous: AttributeMutationResult = combined.get(mutation.attribute_name)
		if previous != null:
			mutation.old_current_value = previous.old_current_value
			mutation.current_changed = not is_equal_approx(mutation.old_current_value, mutation.new_current_value)
		combined[mutation.attribute_name] = mutation
	return combined.values()


## The incoming effect succeeded, by refresh or by full application. Announce
## exactly what detaching already decided, once each, in the order it
## happened - the same notifications and signals an ordinary `remove()` of
## each effect would have produced, reason CLEANSE.
func commit(publication: GameplayPurgePublicationPort) -> void:
	if _resolved or not is_ready():
		return
	_resolved = true
	_settlement = Settlement.COMMITTED

	if publication != null:
		for removal: GameplayTagState.ChangeReceipt in _tag_removals:
			publication.publish_tag_receipt(removal)
		for mutation: AttributeMutationResult in _attribute_mutations:
			if mutation.current_changed:
				publication.publish_attribute_mutation(mutation)
	for active: ActiveGameplayEffect in _removed:
		if publication != null:
			publication.publish_purged_effect(active)
		active.clear_removal_receipts()
	_release()


## The incoming effect failed. Put every purged effect back exactly as found -
## the same objects, holding the same tag and contribution lists they were
## never actually cleared of, at the same position - then recompose silently.
## Nothing this transaction did is observable.
func rollback() -> GameplayEffectPurgeTransaction.Settlement:
	return _restore(true)


## Reset owns recomposition and removal publication after restoring the rows.
func rollback_for_reset() -> GameplayEffectPurgeTransaction.Settlement:
	return _restore(false)


func _restore(recompose: bool) -> GameplayEffectPurgeTransaction.Settlement:
	if _resolved:
		return _settlement
	_resolved = true
	var restored: bool = true

	for i: int in range(_removed.size() - 1, -1, -1):
		var active: ActiveGameplayEffect = _removed[i]
		if _membership.contains(active) or _handles.resolve(active.handle) != null:
			restored = false
			continue
		_membership.restore(active, _removed_at[i])
		_handles.register(active)
		if not _membership.contains(active) or _handles.resolve(active.handle) != active:
			restored = false
			continue
		if _was_attached[i]:
			_attributes.add_contributions(active.contributed_modifiers)
		# Only restore a tag reference for the row whose ownership was restored.
		var start: int = 0 if i == 0 else _tag_removal_ends[i - 1]
		for index: int in range(start, _tag_removal_ends[i]):
			var receipt: GameplayTagState.ChangeReceipt = _tag_removals[index]
			if receipt.change != GameplayTagState.Change.NONE:
				if _tags.add(receipt.tag) == GameplayTagRuntime.Change.NONE:
					restored = false
	if recompose and not _removed.is_empty():
		for mutation: AttributeMutationResult in _attributes.recompose_all():
			if not mutation.is_ok():
				restored = false
	_settlement = Settlement.RESTORED if restored else Settlement.RESTORE_FAILED
	_release()
	return _settlement
#endregion


## Do not keep the provisional rows and their source data alive after resolution.
func _release() -> void:
	_membership = null
	_handles = null
	_tags = null
	_attributes = null
	_removed.clear()
	_removed_at.clear()
	_was_attached.clear()
	_tag_removals.clear()
	_tag_removal_ends.clear()
	_attribute_mutations.clear()
