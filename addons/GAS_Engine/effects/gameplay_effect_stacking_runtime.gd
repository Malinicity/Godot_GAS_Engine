## Stack identity, growth, and the receipt swap a reapplication makes: the
## authoritative snapshot always becomes the most recent application copy,
## never an incremental delta on top of the old one.
##
## Composed into GameplayEffectRuntime, same pattern as
## GameplayEffectHandleRegistry/GameplayEffectInhibitionRuntime.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectStackingRuntime extends RefCounted

var membership: GameplayEffectActiveRegistry = null
var attributes: GameplayAttributeRuntime = null
var live_magnitudes: GameplayLiveMagnitudeRegistry = null
var refusal_log: GameplayEffectRefusalLog = null
var chain: GameplayEffectChainRuntime = null
var operations: GameplayEffectOperationsPort = null
var commands: GameplayEffectLifecyclePort = null


## The active effect `spec` joins under its effect_def's stacking_type, or
## null if stacking_type is NONE or nothing matching is active yet.
## AGGREGATE_BY_SOURCE requires a resolved, matching source_asc - a spec with
## no source never aggregates by source, since there is no identity to match.
func find_candidate(spec: GameplayEffectSpec) -> ActiveGameplayEffect:
	var effect: GameplayEffect = spec.effect_def
	var definition: GameplayEffectLifetimeDefinition = spec.lifetime_definition()
	if definition.stack_type() == GameplayEffect.StackingType.NONE:
		return null
	# The bucket rather than the whole list: everything in it already shares the
	# definition and, where the rule says so, the source. The checks below stay
	# because the bucket is an index over what an effect says it is, and an
	# effect whose spec was swapped since is answered from what it says now.
	for active: ActiveGameplayEffect in membership.index.stack_candidates(spec):
		if active.get_effect_def() != effect:
			continue
		if active.is_periodic() != (spec.period > 0.0) or not active.lifetime_definition().can_share_stack(definition):
			continue
		if definition.stack_type() == GameplayEffect.StackingType.AGGREGATE_BY_SOURCE:
			if spec.source_asc == null or active.spec.source_asc != spec.source_asc:
				continue
		return active
	return null


## True if `existing` has room for one more application under its effect's
## stack_limit_count. <= 0 is unlimited.
func can_grow(existing: ActiveGameplayEffect) -> bool:
	var limit: int = existing.lifetime_definition().stack_limit()
	return limit <= 0 or existing.stack_count < limit


## Replaces `existing`'s authoritative snapshot with `spec` and `new_count`:
## drops the old receipt from the aggregator, swaps spec/contributions/tags/
## component states/stack_count, then re-applies the new receipt if the
## effect was actually attached. Clocks are the caller's decision - a
## reapplication restarts them per stack_duration_refresh_policy/
## stack_period_reset_policy, an expiration always restarts them - so this
## never touches time_remaining/elapsed_time itself.
## `evaluation` was computed with `spec.stack_count` already set to
## `new_count`, so its contributions are already scaled correctly.
func replace_stack_state(
	existing: ActiveGameplayEffect,
	spec: GameplayEffectSpec,
	evaluation: GameplayEffectEvaluationResult,
	new_count: int, defer_bindings: bool = false
) -> bool:
	if attributes.has_dependent_bounds():
		var projected: GameplayAttributeDependencyPlan = GameplayAttributeDependencyPlan.prepare(attributes, evaluation.base_mutations, evaluation.contributions, existing.application_order)
		if projected == null:
			return false
		if spec.period <= 0.0 and not evaluation.base_mutations.is_empty() and not GameplayAttributeWriteJournal.commit_plan(attributes, projected):
			return false
	elif spec.period <= 0.0 and not GameplayAttributeWriteJournal.commit_batch(attributes, evaluation.base_mutations):
		return false
	var was_attached: bool = existing.state_attached
	if was_attached:
		attributes.remove_contributions_of(existing.application_order)
		live_magnitudes.disconnect_bindings_for(existing)
	existing.spec = spec
	existing.stack_count = new_count
	existing.contributed_modifiers = evaluation.contributions
	existing.granted_tags = spec.get_granted_tags().duplicate()
	existing.component_states = _merged_component_states(existing.component_states, spec.prepared_component_states())

	if was_attached:
		attributes.add_contributions(evaluation.contributions)
		if not defer_bindings and GameplayEffectOperationsPort.mode_for(spec) == GameplayEffectEvaluator.Mode.CONTRIBUTION:
			live_magnitudes.create_bindings_for(existing)
	return true


## A component that opts out of re-preparing on a stack reapplication (see
## GameplayEffectComponentApplyRequest.existing_active_effect) leaves its
## slot null in the fresh preparation - this keeps its previous state there
## instead of erasing it, so state that belongs to the stack as a whole,
## not to each individual join, survives every reapplication.
func _merged_component_states(
	old_states: Array[GameplayEffectComponentState], new_states: Array[GameplayEffectComponentState]
) -> Array[GameplayEffectComponentState]:
	for i: int in new_states.size():
		if new_states[i] == null and i < old_states.size() and old_states[i] != null:
			new_states[i] = old_states[i]
	return new_states


## Restarts `existing`'s duration/period clocks per its effect's
## stack_duration_refresh_policy/stack_period_reset_policy - the successful-
## reapplication path only.
func refresh_clocks_on_reapplication(existing: ActiveGameplayEffect) -> void:
	var definition: GameplayEffectLifetimeDefinition = existing.lifetime_definition()
	if (
		definition.duration_refresh() == GameplayEffect.StackDurationRefreshPolicy.ON_SUCCESSFUL_APPLICATION
		and existing.duration_policy() == GameplayEffectTimingState.Policy.DURATION
	):
		existing.time_remaining = existing.spec.duration
	if (
		definition.period_reset() == GameplayEffect.StackPeriodResetPolicy.ON_SUCCESSFUL_APPLICATION
		and existing.is_periodic()
	):
		existing.restart_period_clock()


#region Reapplication onto an existing stack
## `existing` already matched `spec` by stack identity (find_candidate).
## Grows the stack if there is room, otherwise hands off to overflow
## handling. Called from GameplayEffectRuntime.apply(), between the purge
## and the normal fresh-application path.
func apply_to_existing(
	existing: ActiveGameplayEffect, spec: GameplayEffectSpec, purge: GameplayEffectPurgeTransaction = null
) -> GameplayEffectApplicationResult:
	if can_grow(existing):
		return _apply_stack_reapplication(existing, spec, true, purge)
	return _handle_overflow(existing, spec, purge)


## `existing` is already at its stack_limit_count. Overflow always signals
## and fires overflow_effects; deny_overflow_application refuses the
## application outright instead of accepting it as a non-growing refresh;
## clear_stack_on_overflow removes the whole stack afterward, independently
## of that decision.
func _handle_overflow(
	existing: ActiveGameplayEffect, spec: GameplayEffectSpec, purge: GameplayEffectPurgeTransaction
) -> GameplayEffectApplicationResult:
	var definition: GameplayEffectLifetimeDefinition = existing.lifetime_definition()
	var original: GameplayEffectSpec = existing.spec
	operations.publish_overflow(existing.handle)
	if _still_current(existing, original):
		_apply_overflow_effects(definition.overflow_effects(), spec)

	var result: GameplayEffectApplicationResult
	if definition.denies_overflow() or not _still_current(existing, original):
		result = GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.STACK_OVERFLOW_DENIED, spec)
		if refusal_log != null:
			refusal_log.record(result)
	else:
		result = _apply_stack_reapplication(existing, spec, false, purge)

	if definition.clears_overflow() and operations != null and membership.contains(existing):
		commands.remove_effect(existing.handle, GameplayEffectRemovalReason.Code.STACK_OVERFLOW)
	return result


## Accepted at the ceiling: the receipt/clocks still update per policy, the
## count does not. Emits `active_effect_refreshed`, never a stack-changed
## pair with an unchanged count.
func _apply_stack_reapplication(
	existing: ActiveGameplayEffect, spec: GameplayEffectSpec, grow: bool, purge: GameplayEffectPurgeTransaction
) -> GameplayEffectApplicationResult:
	var old_count: int = existing.stack_count
	var new_count: int = old_count + 1 if grow else old_count
	var original: GameplayEffectSpec = existing.spec
	var evaluation: GameplayEffectEvaluationResult = _evaluate_at(spec, existing, new_count)
	if not _still_current(existing, original) or existing.stack_count != old_count:
		return GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	if not evaluation.is_ok():
		return _evaluation_failure(spec, evaluation)

	if not replace_stack_state(existing, spec, evaluation, new_count, true):
		evaluation.status = AttributeEvaluationResult.Status.INVALID_OPERATION
		return _evaluation_failure(spec, evaluation)
	refresh_clocks_on_reapplication(existing)
	var mutations: Array[AttributeMutationResult] = attributes.recompose_all()
	if not _still_current(existing, spec):
		return GameplayEffectApplicationResult.ok(spec, existing)
	if purge != null:
		mutations = purge.take_attribute_changes(mutations)
		purge.commit(operations)
	else:
		mutations = GameplayEffectPurgeTransaction.merge_attribute_changes([], mutations)
	if not _still_current(existing, spec):
		return GameplayEffectApplicationResult.ok(spec, existing)
	if existing.state_attached and GameplayEffectOperationsPort.mode_for(spec) == GameplayEffectEvaluator.Mode.CONTRIBUTION:
		live_magnitudes.create_bindings_for(existing)
	if not _still_current(existing, spec):
		return GameplayEffectApplicationResult.ok(spec, existing)
	operations.publish_attribute_changes(mutations, spec)
	if not _still_current(existing, spec):
		return GameplayEffectApplicationResult.ok(spec, existing)
	_finish_reapplication(existing, spec, evaluation)
	if _still_current(existing, spec):
		if grow:
			operations.publish_stack_changed(existing.handle, old_count, new_count)
		else:
			operations.publish_refreshed(existing)
	return GameplayEffectApplicationResult.ok(spec, existing)


## Applied to the same target as the incoming spec, with source/context
## derived from it via GameplayEffectContext.derive_child_context() - the
## same fallback GameplayEffectChainRuntime._build_child() uses. A child's
## own failure - refusal, or CHAIN_DEPTH_EXCEEDED once nesting runs too deep
## - never corrupts the stack that overflowed.
func _apply_overflow_effects(overflow_effects: Array[GameplayEffect], incoming_spec: GameplayEffectSpec) -> void:
	for overflow_effect: GameplayEffect in overflow_effects:
		if operations == null or not operations.can_admit():
			return
		if overflow_effect == null:
			continue
		var context: GameplayEffectContext = GameplayEffectContext.derive_child_context(incoming_spec.context)
		var child: GameplayEffectSpec = GameplayEffectSpec.new(overflow_effect, context, incoming_spec.level)
		child.source_asc = incoming_spec.source_asc
		child.chain_depth = incoming_spec.chain_depth + 1
		operations.submit_child(child)
#endregion


#region Expiration
## Called by the scheduler when `active`'s own clock (duration or turns)
## reaches zero naturally - as opposed to GameplayEffectRuntime.remove()
## (gameplay code, or a removal query), which always takes the whole stack
## down regardless of stack_expiration_policy.
func expire(active: ActiveGameplayEffect) -> void:
	var definition: GameplayEffectLifetimeDefinition = active.lifetime_definition()
	if definition.stack_type() == GameplayEffect.StackingType.NONE:
		commands.remove_effect(active.handle, GameplayEffectRemovalReason.Code.NATURAL_EXPIRATION)
		return
	match definition.expiration():
		GameplayEffect.StackExpirationPolicy.CLEAR_ENTIRE_STACK:
			commands.remove_effect(active.handle, GameplayEffectRemovalReason.Code.NATURAL_EXPIRATION)
		GameplayEffect.StackExpirationPolicy.REMOVE_SINGLE_STACK_AND_REFRESH_DURATION:
			if active.stack_count <= 1:
				commands.remove_effect(active.handle, GameplayEffectRemovalReason.Code.NATURAL_EXPIRATION)
			else:
				_settle_expiring(active, active.stack_count - 1)
		GameplayEffect.StackExpirationPolicy.REFRESH_DURATION:
			_settle_expiring(active, active.stack_count)


## Re-evaluates `active`'s own spec at `new_count` and always restarts its
## clocks - unlike a successful reapplication, which only does so per
## stack_duration_refresh_policy/stack_period_reset_policy, expiration
## restarts them unconditionally: that is what "the clock ran out and the
## stack survived" means.
func _settle_expiring(active: ActiveGameplayEffect, new_count: int) -> void:
	var old_count: int = active.stack_count
	var original: GameplayEffectSpec = active.spec
	var evaluation: GameplayEffectEvaluationResult = _evaluate_at(original, active, new_count)
	if not _still_current(active, original) or active.stack_count != old_count:
		original.stack_count = active.stack_count if active.spec == original else old_count
		return
	if not evaluation.is_ok():
		# The stack survives exactly as it was found - `_evaluate_at` put the
		# count back - and its clock is restarted anyway.
		#
		# That last part is not a mutation the refusal snuck through: it is the
		# runtime declining to spin. The scheduler expires whatever has run out
		# of time on every single update, so an effect left at zero that cannot
		# settle is asked again on the next frame, and the frame after that, for
		# as long as it lives - which is for ever, because nothing here takes it
		# down. One refusal per duration is a signal somebody can read. One per
		# frame is a log nobody can.
		_restart_clocks(active)
		operations.report_refusal(evaluation)
		return

	if not replace_stack_state(active, active.spec, evaluation, new_count, true):
		active.spec.stack_count = old_count
		evaluation.status = AttributeEvaluationResult.Status.INVALID_OPERATION
		operations.report_refusal(evaluation)
		_restart_clocks(active)
		return
	_restart_clocks(active)
	var mutations: Array[AttributeMutationResult] = attributes.recompose_all()
	if not _still_current(active, original):
		return
	if active.state_attached and GameplayEffectOperationsPort.mode_for(original) == GameplayEffectEvaluator.Mode.CONTRIBUTION:
		live_magnitudes.create_bindings_for(active)
	if not _still_current(active, original):
		return
	operations.publish_attribute_changes(mutations, original)
	if not _still_current(active, original):
		return
	if original.period <= 0.0:
		operations.notify_execute_hooks(evaluation.base_mutations)
	if new_count != old_count and _still_current(active, original):
		operations.publish_stack_changed(active.handle, old_count, new_count)
#endregion


#region Shared helpers
## Whatever expiration leaves behind, the clock is not left at zero.
##
## Unconditional here, unlike a successful reapplication which restarts per
## stack_duration_refresh_policy/stack_period_reset_policy: "the clock ran out
## and the stack is still here" has to mean the clock starts again, or the
## scheduler asks the same question on the next frame.
func _restart_clocks(active: ActiveGameplayEffect) -> void:
	if active.duration_policy() == GameplayEffectTimingState.Policy.DURATION:
		active.time_remaining = active.spec.duration
	elif active.duration_policy() == GameplayEffectTimingState.Policy.TURN_BASED:
		active.spec.remaining_turns = active.clock_rules().initial_turns()
	if active.is_periodic():
		active.restart_period_clock()


## `spec.stack_count` is set before evaluating so factor_in_stack_count
## scales the resolved magnitude by the count this application would settle
## at - grown, unchanged at the ceiling, or one fewer after expiration.
##
## Put back when the evaluation refuses, and that matters for exactly one of
## the callers. Reapplications are handed the incoming
## spec, which is discarded on a refusal, so nothing keeps the mutation.
## `_settle_expiring` is handed `active.spec` - the living spec of an effect
## that stays on the component - and a refusal after this point left the
## receipt saying one count and the spec saying another, with nothing
## downstream able to tell which was right.
##
## Undone here rather than at that one call site, because the trap is the
## helper: the next caller to pass a living spec would walk into it again.
func _still_current(active: ActiveGameplayEffect, original: GameplayEffectSpec) -> bool:
	return operations != null and operations.can_admit() and membership.contains(active) and active.spec == original


func _evaluate_at(spec: GameplayEffectSpec, existing: ActiveGameplayEffect, count: int) -> GameplayEffectEvaluationResult:
	var found: int = spec.stack_count
	spec.stack_count = count
	var evaluation: GameplayEffectEvaluationResult = operations.evaluate_spec(
		spec, existing.application_order, existing.handle
	)
	if not evaluation.is_ok():
		spec.stack_count = found
	return evaluation


func _evaluation_failure(
	spec: GameplayEffectSpec, evaluation: GameplayEffectEvaluationResult
) -> GameplayEffectApplicationResult:
	operations.report_refusal(evaluation)
	return GameplayEffectApplicationResult.failure(
		GameplayEffectApplicationResult.Status.EVALUATION_FAILED,
		spec, evaluation.status, evaluation.error_attribute_name
	)


func _finish_reapplication(
	existing: ActiveGameplayEffect, spec: GameplayEffectSpec, evaluation: GameplayEffectEvaluationResult
) -> void:
	if not _still_current(existing, spec):
		return
	if spec.period <= 0.0:
		operations.notify_execute_hooks(evaluation.base_mutations)
	if not _still_current(existing, spec):
		return
	operations.component_applied(spec, existing)
	if not _still_current(existing, spec):
		return
	if _reapplication_plays_cues(spec, evaluation):
		operations.play_cues(
			spec.lifetime_definition().application_cues(), spec, existing.handle
		)
	if not _still_current(existing, spec):
		return
	operations.dispatch_events(spec)
	if not _still_current(existing, spec):
		return
	operations.notify_received(spec)
	if _still_current(existing, spec):
		chain.fire_on_application(spec)


## Whether the cues of a stack join play.
##
## The same two rules an application answers, and one more that only exists
## here: ten arrows landing on one target in a second is ten reapplications,
## and an effect that said so gets one impact sound rather than ten on top of
## each other. The first of the stack is not a reapplication and is never
## silenced by it, because the first never comes through here at all - it is
## an application, and applications go through GameplayEffectRuntime._commit.
##
## Asked at all because this path used to play them unconditionally - so an
## execution that had already declined the cues was overruled by the stack
## join, which is the one place the decision was not being read.
func _reapplication_plays_cues(
	spec: GameplayEffectSpec, evaluation: GameplayEffectEvaluationResult
) -> bool:
	if not evaluation.plays_cues_for_spec(spec):
		return false
	return not spec.lifetime_definition().suppresses_stack_cues()
#endregion
