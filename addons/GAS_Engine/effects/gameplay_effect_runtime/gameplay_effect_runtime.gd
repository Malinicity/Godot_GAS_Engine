## Stable public effect runtime facade: lifecycle, removal and delegated application/execution.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectRuntime extends GameplayEffectRuntimeState

#region Removal
## Called by the scheduler when `active`'s own clock (duration or turns)
## reaches zero naturally - as opposed to `remove()` (gameplay code, or a
## removal query), which always takes the whole stack down regardless of
## stack_expiration_policy. See GameplayEffectStackingRuntime.expire().
func expire(active: ActiveGameplayEffect) -> void:
	stacking.expire(active)


## Remove one effect: drop its tags and contributions, fire its removal
## chain, then recompose and announce. `reason` decides which
## GameplayEffectAdditionalEffectsComponent arrays fire - see
## GameplayEffectChainRuntime.
func remove(
	active: ActiveGameplayEffect, reason: ActiveGameplayEffect.RemovalReason = ActiveGameplayEffect.RemovalReason.EXPLICIT
) -> void:
	if active == null or not membership.contains(active):
		return
	# Retire identity before detach publication can reenter removal.
	membership.erase(active)
	handles.forget(active)
	_detach(active)
	recompose_and_emit(null)
	chain.fire_on_removal(active, reason)
	operations.publish_removed(active, reason)
	discard_receipts(active)


## Drop an effect's tags/contributions from the owner without recomposing.
## Separated from `remove()` so a bulk removal can detach everything first and
## recompose once. If already detached (inhibited), nothing was applied.
##
## The receipts themselves are not cleared here - see `discard_receipts()`.
func _detach(active: ActiveGameplayEffect) -> void:
	if active.state_attached:
		inhibition.set_attached(active, false)
	operations.component_removed(active)


## Empty an effect's receipts, once every observer has been told it is gone.
##
## This ran inside `_detach()`, which happens before the removal is announced,
## so every subscriber of `active_effect_removed` and
## `gameplay_effect_removal_finished` was handed an effect that had already
## forgotten what it granted - and a GameplayEffectQuery filtering on
## `granted_tags` cannot match that, which is precisely what
## `AbilityTaskFactory.wait_gameplay_effect_removed_matching()` asks of it.
## Ordering only: the receipts are still emptied, just after the announcement.
func discard_receipts(active: ActiveGameplayEffect) -> void:
	active.clear_removal_receipts()


## Snapshots matching effects first, then removes - so removing while
## iterating the live array cannot skip an effect the removal itself shifts.
func remove_matching(query: GameplayEffectQuery) -> int:
	var matched: Array[ActiveGameplayEffect] = handles.find(query, membership.live_view())
	for active: ActiveGameplayEffect in matched:
		remove(active)
	return matched.size()


func remove_by_handle(handle: GameplayEffectHandle) -> bool:
	var active: ActiveGameplayEffect = handles.resolve(handle)
	if active == null:
		return false
	remove(active)
	return true


## Both bulk removals walk a snapshot, not the live registry.
##
## `remove()` may remove more than the effect it was given - its Additional
## Effects chain applies a child, and that child's remove-other-effects query
## purges a third - so the registry can shrink by several entries in one pass,
## and an index walk whose bounds were computed once reads past its end: "Out
## of bounds get index '1'", which stops a debug build at the debugger. The
## scheduler's walk guards against this; these two did not. A snapshot needs no
## guard: `remove()` ignores anything no longer registered. Reverse order kept.
func remove_effects_with_tag(tag: StringName) -> void:
	var snapshot: Array[ActiveGameplayEffect] = active_effects()
	for index: int in range(snapshot.size() - 1, -1, -1):
		if snapshot[index].granted_tags.has(tag):
			remove(snapshot[index])


func remove_effects_from_source(source_node: Node) -> void:
	if source_node == null:
		return
	var snapshot: Array[ActiveGameplayEffect] = active_effects()
	for index: int in range(snapshot.size() - 1, -1, -1):
		if snapshot[index].get_instigator() == source_node:
			remove(snapshot[index], ActiveGameplayEffect.RemovalReason.SOURCE_REMOVED)


## Tear down every active effect: detaches all first, empties the registry,
## then recomposes once. Idempotent - a second call emits nothing. Never
## fires an Additional Effects chain - ASC_CLEANUP is not a gameplay removal.
func cleanup() -> void:
	if _cleaning:
		return
	_cleaning = true
	_generation += 1
	# Restore provisional membership silently before reset takes ownership.
	var pending: Array[GameplayEffectPurgeTransaction] = _pending_purges.duplicate()
	_pending_purges.clear()
	pending.reverse()
	for purge: GameplayEffectPurgeTransaction in pending:
		purge.rollback_for_reset()
	if membership.size() == 0:
		_cleaning = false
		return

	var removed: Array[ActiveGameplayEffect] = membership.snapshot()
	var receipts: Array[GameplayTagState.ChangeReceipt] = []
	inhibition.begin_state_mutation()
	for active: ActiveGameplayEffect in removed:
		receipts.append_array(inhibition.stage_attachment(active, false))
		handles.forget(active)
	membership.clear()
	var mutations: Array[AttributeMutationResult] = attributes.recompose_all()
	for receipt: GameplayTagState.ChangeReceipt in receipts:
		operations.publish_tag_receipt(receipt)
	operations.publish_attribute_changes(mutations, null)
	for active: ActiveGameplayEffect in removed:
		inhibition.finish_attachment(active, false)
		operations.component_removed(active)
	inhibition.end_state_mutation()
	for active: ActiveGameplayEffect in removed:
		operations.publish_removed(active, ActiveGameplayEffect.RemovalReason.ASC_CLEANUP)
	# Discarded whether or not there was an owner to announce it to: an ASC
	# torn down without one still has to leave its effects empty-handed.
	for active: ActiveGameplayEffect in removed:
		discard_receipts(active)
	_cleaning = false
#endregion


#region Terminal disposal
## Terminal teardown. cleanup() is a reusable reset; dispose() deliberately
## severs every strong back-reference so RefCounted collaborators can die.
func dispose() -> void:
	cleanup()
	live_magnitudes.disconnect_all()


	handles.close()

	inhibition.operations = GameplayEffectOperationsPort.new()
	inhibition.tags = null
	inhibition.attributes = null
	inhibition.live_magnitudes = null
	inhibition.commands = null
	stacking.attributes = null
	stacking.live_magnitudes = null
	stacking.refusal_log = null
	stacking.chain = null
	stacking.operations = null
	stacking.commands = null
	operations.dispose()
	operations = GameplayEffectOperationsPort.new()
	chain.delivery = null

	attributes = null
	tags = null
#endregion


#region Application and scheduler entry points
func apply(spec: GameplayEffectSpec) -> GameplayEffectApplicationResult:
	return GameplayEffectRuntimeApplication.apply(self, spec)


func run_periodic_tick(active: ActiveGameplayEffect) -> void:
	GameplayEffectRuntimeExecution.tick(self, active)
#endregion
