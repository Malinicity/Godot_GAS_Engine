## Application, removal, refresh and cleanup of gameplay effects.
##
## The only place that commits what the evaluator staged: nothing is written
## until the whole transaction is OK. Removal drops contributions and
## recomposes rather than reversing a stored delta, which cannot express
## removing `+20` from a stack still holding `x1.5` and `x2`. Timing lives in
## GameplayEffectScheduler, state here.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectRuntime extends RefCounted


var attributes: GameplayAttributeRuntime = null
var tags: GameplayTagRuntime = null

## Collaborators below are all wired alongside everything else in
## GameplayEntityComposition._wire().
## Keeps a persistent contribution's LIVE-captured magnitude current.
var live_magnitudes: GameplayLiveMagnitudeRegistry = GameplayLiveMagnitudeRegistry.new()
## Orchestrates a spec's GameplayEffectComponent hooks: preflight, prepare,
## the applied/executed/removed notifications.
var components: GameplayEffectComponentRuntime = GameplayEffectComponentRuntime.new()
## Issues/resolves GameplayEffectHandle identities and answers
## GameplayEffectQuery lookups.
var handles: GameplayEffectHandleRegistry = GameplayEffectHandleRegistry.new()
## Owns inhibited/attached state and ongoing/removal tag-requirement
## reevaluation.
var inhibition: GameplayEffectInhibitionRuntime = GameplayEffectInhibitionRuntime.new()
## Owns stack identity, growth and the receipt swap a reapplication makes.
var stacking: GameplayEffectStackingRuntime = GameplayEffectStackingRuntime.new()
## Fires GameplayEffectAdditionalEffectsComponent's application/removal chains.
var chain: GameplayEffectChainRuntime = GameplayEffectChainRuntime.new()
## Assembles what a cue is told: its number, the range it is read against,
## the two levels behind it and the snapshots of both sides.
var cue_params: GameplayCueParamsRuntime = GameplayCueParamsRuntime.new()
## Bounded history of recent refusals, for the runtime debugger alone.
var refusal_log: GameplayEffectRefusalLog = GameplayEffectRefusalLog.new()

## Overflow_effects and Additional Effects are refused past this depth, so a
## cycle cannot recurse forever.
const MAX_EFFECT_CHAIN_DEPTH: int = 32

## One membership owner, with the old index API retained as a read view.
var membership: GameplayEffectActiveRegistry = GameplayEffectActiveRegistry.new()
var index: GameplayEffectActiveIndex:
	get:
		return membership.index

var operations: GameplayEffectOperationsPort = GameplayEffectOperationsPort.new()
var _next_application_order: int = 0
var _generation: int = 0
var _cleaning: bool = false
var _pending_purges: Array[GameplayEffectPurgeTransaction] = []


#region Queries
## Every active effect, as a copy - a caller looping while removing must not
## see the live array skip an effect.
func active_effects() -> Array[ActiveGameplayEffect]:
	return membership.snapshot()


## A typed native read view. Membership owns its ordered storage; callers
## cannot mutate it through this compatibility accessor.
func live_active_effects() -> Array[ActiveGameplayEffect]:
	return membership.live_view()


## Whether this exact application is still registered.
## Scheduler/callback code uses identity, never an index captured before a
## reentrant removal.
func contains_active(active: ActiveGameplayEffect) -> bool:
	return membership.contains(active)


func active_count() -> int:
	return membership.size()


## AbilitySystemComponent.emit_tag_change() calls this after its own public
## F2 signals, for one tag change, saying which tag it was.
##
## The scoped door: only effects whose requirements are about that tag - or
## about an ancestor of it - can have changed their answer, which on a character
## carrying a thousand effects is almost none of them. See
## GameplayEffectInhibitionRuntime.
func on_owner_tag_changed(tag: StringName) -> void:
	inhibition.on_owner_tag_changed(tag)


## The same reevaluation for a caller that cannot say which tag moved, or that
## changed several at once. Every active effect is asked.
func on_owner_tags_changed() -> void:
	inhibition.on_owner_tags_changed()


## Remove `active` without detaching/emitting/clearing anything - for
## GameplayEffectPurgeTransaction alone, reversible until the incoming
## effect's own outcome is known.
func extract_active(active: ActiveGameplayEffect) -> int:
	return membership.extract(active)


## Undo extract_active: reinsert at `at_index`, clamped so a stale index
## from a since-shrunk registry still lands somewhere.
func restore_active(active: ActiveGameplayEffect, at_index: int) -> void:
	membership.restore(active, at_index)


func tag_duration_remaining(tag: StringName) -> float:
	return GameplayEffectTimingQueries.tag_duration_remaining(tag, ActiveGameplayEffect.timing_views(membership.live_view()))


func tag_turns_remaining(tag: StringName) -> int:
	return GameplayEffectTimingQueries.tag_turns_remaining(tag, ActiveGameplayEffect.timing_views(membership.live_view()))
#endregion


#region Application
## Apply one spec to this ASC. Preflight (validate, then every component's
## can_apply) runs before purge/evaluation/any observable write; preparation
## is ephemeral and reversible; only then does the purge - itself reversible
## until this application's own outcome is known - and the evaluator run. A
## refusal at any stage is total.
func apply(spec: GameplayEffectSpec) -> GameplayEffectApplicationResult:
	var epoch: int = _generation
	if not accepts_generation(epoch) or spec == null or not spec.is_applicable():
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	if spec.chain_depth > MAX_EFFECT_CHAIN_DEPTH:
		return _refuse(GameplayEffectApplicationResult.Status.CHAIN_DEPTH_EXCEEDED, spec)

	var definition: GameplayEffectLifetimeDefinition = spec.lifetime_definition()
	if _is_immune_to(spec):
		return _refuse(GameplayEffectApplicationResult.Status.IMMUNE, spec)
	if not accepts_generation(epoch):
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	var effect: GameplayEffect = spec.effect_def
	if not components.validate_slots(effect, definition.component_slots()).is_ok():
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_DEFINITION, spec)
	if not accepts_generation(epoch):
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	# Preflight must know whether it prepares a new row or a stack join.
	var stack_candidate: ActiveGameplayEffect = stacking.find_candidate(spec)
	var purge_query: GameplayEffectQuery = definition.purge_query()
	# An application cleansing its own old stack is a fresh application.
	# Never prepare a join against state that this transaction will extract.
	if stack_candidate != null and purge_query != null and not purge_query.is_empty() and purge_query.matches_with_tags(stack_candidate, tags):
		stack_candidate = null
	if not accepts_generation(epoch):
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	var request: GameplayEffectComponentApplyRequest = operations.build_request(spec)
	if request == null:
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	request.existing_active_effect = stack_candidate
	if not components.can_apply_all(request).is_allowed():
		return _refuse(GameplayEffectApplicationResult.Status.COMPONENT_REJECTED, spec)
	if not accepts_generation(epoch):
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	var prepared_states: Array[GameplayEffectComponentState] = []
	if not components.prepare_all(request, prepared_states):
		return _refuse(GameplayEffectApplicationResult.Status.COMPONENT_REJECTED, spec)
	spec.set_prepared_component_states(prepared_states)
	if not accepts_generation(epoch):
		components.discard_for(spec)
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	# Runs before evaluation so the new math sees the state it will land in,
	# reversible until the incoming effect's own outcome is known.
	var purge: GameplayEffectPurgeTransaction = GameplayEffectPurgeTransaction.open(membership, handles, tags, attributes)
	_pending_purges.append(purge)
	purge.stage(purge_query)

	# TARGET+SNAPSHOT reads this post-purge state, never what stood before.
	if not accepts_generation(epoch) or not operations.capture_target(spec) or (stack_candidate != null and not membership.contains(stack_candidate)):
		_rollback_purge(purge)
		components.discard_for(spec)
		return _refuse(GameplayEffectApplicationResult.Status.EVALUATION_FAILED, spec)

	if not accepts_generation(epoch):
		_rollback_purge(purge)
		components.discard_for(spec)
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	if stack_candidate != null:
		# Stacking logs its own refusals.
		var stack_result: GameplayEffectApplicationResult = stacking.apply_to_existing(stack_candidate, spec)
		if stack_result.is_ok():
			if accepts_generation(epoch):
				purge.commit(operations)
			_pending_purges.erase(purge)
		else:
			_rollback_purge(purge)
			components.discard_for(spec)
		return stack_result

	# Reserve before invoking user math; nested applications need distinct orders.
	var order: int = _next_application_order
	_next_application_order += 1
	var evaluation: GameplayEffectEvaluationResult = evaluate_spec(spec, order)
	if not accepts_generation(epoch):
		_rollback_purge(purge)
		components.discard_for(spec)
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	if not evaluation.is_ok():
		_rollback_purge(purge)
		components.discard_for(spec)
		report_refusal(evaluation)
		return GameplayEffectApplicationResult.failure(
			GameplayEffectApplicationResult.Status.EVALUATION_FAILED,
			spec, evaluation.status, evaluation.error_attribute_name
		)

	purge.commit(operations)
	_pending_purges.erase(purge)
	if not accepts_generation(epoch):
		components.discard_for(spec)
		return _refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	var active: ActiveGameplayEffect = _commit(spec, evaluation, order)
	return GameplayEffectApplicationResult.ok(spec, active)


func generation() -> int:
	return _generation


func accepts_generation(epoch: int) -> bool:
	return not _cleaning and epoch == _generation and operations.can_admit()


func _rollback_purge(purge: GameplayEffectPurgeTransaction) -> void:
	_pending_purges.erase(purge)
	purge.rollback()


## True if any uninhibited active effect's GameplayEffectImmunityComponent
## query matches `spec` - an inhibited immunity's owner is not currently in
## force, so it does not block.
func _is_immune_to(spec: GameplayEffectSpec) -> bool:
	# The effects that grant immunity, rather than every effect there is. Almost
	# none of them do, and every application was asking all of them.
	for active: ActiveGameplayEffect in index.immunities():
		if active.inhibited:
			continue
		if active.lifetime_definition().immune_to(spec, tags):
			return true
	return false


## Public: also called by GameplayEffectStackingRuntime, which needs to
## re-evaluate a spec against a stack's own application_order.
## `effect_handle` is null for the initial apply() evaluation (no handle
## exists yet for any effect type); a periodic tick or a stack reapplication
## passes the already-active effect's own handle.
func evaluate_spec(
	spec: GameplayEffectSpec, order: int, effect_handle: GameplayEffectHandle = null
) -> GameplayEffectEvaluationResult:
	return operations.evaluate_spec(spec, order, effect_handle)


## INSTANT and periodic effects transform the durable value once; DURATION
## and INFINITE register contributions - never both, or a periodic
## contributor would compound itself on every tick.
static func _mode_for(spec: GameplayEffectSpec) -> GameplayEffectEvaluator.Mode:
	return GameplayEffectOperationsPort.mode_for(spec)


func report_refusal(evaluation: GameplayEffectEvaluationResult) -> void:
	operations.report_refusal(evaluation)


## Builds and logs one refusal result in the same place, so it can never
## drift from what the caller actually returns.
func _refuse(status: GameplayEffectApplicationResult.Status, spec: GameplayEffectSpec) -> GameplayEffectApplicationResult:
	var result: GameplayEffectApplicationResult = GameplayEffectApplicationResult.failure(status, spec)
	refusal_log.record(result)
	return result


## Write everything the evaluation staged, in the one order that keeps the
## observable sequence honest: values first, then state, then notifications.
func _commit(
	spec: GameplayEffectSpec, evaluation: GameplayEffectEvaluationResult, order: int
) -> ActiveGameplayEffect:
	# Periodic writes nothing here - its modifiers are tick mutations, and
	# committing now would double-deal a DoT's first tick.
	var commits_base: bool = spec.period <= 0.0
	var owned_writes: GameplayAttributeWriteJournal = spec.cost_write_journal
	spec.cost_write_journal = null
	if commits_base:
		for staged: AttributeBaseMutation in evaluation.base_mutations:
			if owned_writes != null:
				owned_writes.commit_write(attributes, staged)
			else:
				attributes.commit_base_write(staged)

	var active: ActiveGameplayEffect = ActiveGameplayEffect.new(spec, order)
	active.contributed_modifiers = evaluation.contributions
	active.stack_count = spec.stack_count

	var is_instant: bool = spec.lifetime_definition().clock_rules().policy() == GameplayEffectTimingState.Policy.INSTANT
	if is_instant:
		# Grants no tags and never persists: nothing to attach.
		attributes.add_contributions(evaluation.contributions)
	else:
		active.granted_tags = spec.get_granted_tags().duplicate()
		active.handle = handles.new_handle()
		handles.register(active)
		active.component_states = spec.prepared_component_states()
		membership.append(active)
		# Decides the starting inhibited/attached state - an ongoing_query
		# already unsatisfied registers inhibited from the start.
		inhibition.initialize(active)

	recompose_and_emit(spec)
	if commits_base:
		notify_execute_hooks(evaluation.base_mutations)

	if not is_instant:
		operations.publish_added(active)

	operations.component_applied(spec, active)
	if evaluation.plays_cues_for_spec(spec):
		play_cues(spec.lifetime_definition().application_cues(), spec, active.handle)
	dispatch_events(spec)
	notify_received(spec)
	chain.fire_on_application(spec)
	# An execution's own children follow its numbers, so a periodic effect fires
	# none here - nothing of its was committed - and fires them per tick instead.
	if commits_base:
		chain.fire_from_execution(evaluation, spec)

	# A periodic effect that says so ticks the moment it lands, rather than one
	# period later. Last, so that first tick sees an application that has
	# entirely happened - its tags granted, its cues played, its listeners told.
	if (
		not is_instant
		and active.is_periodic()
		and spec.lifetime_definition().ticks_on_application()
	):
		run_periodic_tick(active)

	return active
#endregion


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
	_detach(active)
	membership.erase(active)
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
	handles.forget(active)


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
	for active: ActiveGameplayEffect in removed:
		_detach(active)
	membership.clear()

	recompose_and_emit(null)
	for active: ActiveGameplayEffect in removed:
		operations.publish_removed(active, ActiveGameplayEffect.RemovalReason.ASC_CLEANUP)
	# Discarded whether or not there was an owner to announce it to: an ASC
	# torn down without one still has to leave its effects empty-handed.
	for active: ActiveGameplayEffect in removed:
		discard_receipts(active)
	_cleaning = false
#endregion


#region Recomposition and notification
## Recompose every attribute once and emit one signal per attribute that
## moved. `source_spec` lets a listener tell what caused it; null for removal.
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


func recompose_and_emit(source_spec: GameplayEffectSpec) -> void:
	operations.recompose_and_emit(source_spec)


## Fires post_gameplay_effect_execute for every base mutation the evaluation
## staged with execute_data - after recompose_and_emit, so a post hook always
## sees every attribute already committed and recomposed. Public: also called
## by GameplayEffectStackingRuntime after a reapplication, so a stack growth
## or refresh's own base mutations get the identical post-commit treatment
## without a second copy of this loop.
func notify_execute_hooks(mutations: Array[AttributeBaseMutation]) -> void:
	operations.notify_execute_hooks(mutations)
#endregion


#region Cues and events
## Public: also called by GameplayEffectStackingRuntime after a reapplication,
## and by GameplayEffectInhibitionRuntime for a PERSISTENT binding's params.
## `effect_handle` is null for INSTANT (no handle exists) or when there is no
## active effect behind this call yet.
func play_cues(
	bindings: Array[GameplayCueBinding], spec: GameplayEffectSpec,
	effect_handle: GameplayEffectHandle = null
) -> void:
	operations.play_cues(bindings, spec, effect_handle)


## The parameters one cue of this application receives.
##
## Delegated: what a cue is told is its own question, and it grew three
## decisions the moment a binding could name an attribute to read.
func cue_params_for(
	cue_tag: StringName, spec: GameplayEffectSpec,
	effect_handle: GameplayEffectHandle = null, binding: GameplayCueBinding = null
) -> GameplayCueParams:
	return operations.cue_params_for(cue_tag, spec, effect_handle, binding)


func dispatch_events(spec: GameplayEffectSpec) -> void:
	operations.dispatch_events(spec)


func notify_received(spec: GameplayEffectSpec) -> void:
	operations.notify_received(spec)


## Play the cues and fire the events of one periodic tick. Called by the
## scheduler, which owns when a tick is due.
func run_periodic_tick(active: ActiveGameplayEffect) -> void:
	if active == null or not contains_active(active) or active.inhibited:
		return

	var spec: GameplayEffectSpec = active.spec
	var evaluation: GameplayEffectEvaluationResult = evaluate_spec(
		spec, active.application_order, active.handle
	)
	if not evaluation.is_ok():
		report_refusal(evaluation)
		return
	if not contains_active(active) or active.spec != spec or active.inhibited:
		return

	for staged: AttributeBaseMutation in evaluation.base_mutations:
		attributes.commit_base_write(staged)

	recompose_and_emit(spec)
	notify_execute_hooks(evaluation.base_mutations)

	if not contains_active(active) or active.inhibited:
		return

	operations.component_executed(spec, active)
	if not contains_active(active) or active.inhibited:
		return

	operations.publish_executed(spec, active)
	if not contains_active(active) or active.inhibited:
		return

	if evaluation.plays_cues_for_spec(spec):
		play_cues(spec.lifetime_definition().periodic_cues(), spec, active.handle)
	if not contains_active(active) or active.inhibited:
		return

	dispatch_events(spec)
	chain.fire_from_execution(evaluation, spec)
#endregion
