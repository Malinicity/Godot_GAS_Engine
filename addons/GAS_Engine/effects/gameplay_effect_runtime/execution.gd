## Effect commit, base writes, attachment and periodic execution through typed state and publication ports.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectRuntimeExecution extends RefCounted

## Write everything the evaluation staged, in the one order that keeps the
## observable sequence honest: values first, then state, then notifications.
static func commit(
	state: GameplayEffectRuntimeState, spec: GameplayEffectSpec, evaluation: GameplayEffectEvaluationResult,
	order: int, purge: GameplayEffectPurgeTransaction = null
) -> ActiveGameplayEffect:
	var epoch: int = state.generation()
	# Periodic writes nothing here - its modifiers are tick mutations, and
	# committing now would double-deal a DoT's first tick.
	var commits_base: bool = spec.period <= 0.0
	var owned_writes: GameplayAttributeWriteJournal = spec.cost_write_journal
	spec.cost_write_journal = null
	if state.attributes.has_dependent_bounds():
		var projected: GameplayAttributeDependencyPlan = GameplayAttributeDependencyPlan.prepare(state.attributes, evaluation.base_mutations, evaluation.contributions)
		if projected == null or not state.accepts_generation(epoch):
			return null
		if commits_base and not evaluation.base_mutations.is_empty() and not GameplayAttributeWriteJournal.commit_plan(state.attributes, projected, owned_writes):
			return null
	elif commits_base and not GameplayAttributeWriteJournal.commit_batch(state.attributes, evaluation.base_mutations, owned_writes):
		return null

	var active: ActiveGameplayEffect = ActiveGameplayEffect.new(spec, order)
	active.contributed_modifiers = evaluation.contributions
	active.stack_count = spec.stack_count

	var is_instant: bool = spec.lifetime_definition().clock_rules().policy() == GameplayEffectTimingState.Policy.INSTANT
	if is_instant:
		# Grants no tags and never persists: nothing to attach.
		state.attributes.add_contributions(evaluation.contributions)
	else:
		active.granted_tags = spec.get_granted_tags().duplicate()
		active.handle = state.handles.new_handle()
		state.handles.register(active)
		active.component_states = spec.prepared_component_states()
		state.membership.append(active)
	# Commit the incoming tag/contribution state and every composed value before
	# announcing the purge or any incoming mutation.
	state.inhibition.begin_state_mutation()
	var tag_changes: Array[GameplayTagState.ChangeReceipt] = []
	if not is_instant:
		tag_changes = state.inhibition.stage_initial_attachment(active)
	if state.owns_publication(epoch, active, spec):
		var mutations: Array[AttributeMutationResult] = state.attributes.recompose_all()
		if state.owns_publication(epoch, active, spec):
			if purge != null:
				mutations = purge.take_attribute_changes(mutations)
				state.forget_purge(purge)
				purge.commit(state.operations)
			else:
				mutations = GameplayEffectPurgeTransaction.merge_attribute_changes([], mutations)
			if state.owns_publication(epoch, active, spec) and not is_instant:
				state.inhibition.prepare_attachment_publication(active)
			if state.owns_publication(epoch, active, spec) and not is_instant:
				state.inhibition.publish_tag_changes(active, active.state_attached, tag_changes)
			if state.owns_publication(epoch, active, spec):
				state.operations.publish_attribute_changes(mutations, spec)
			if state.owns_publication(epoch, active, spec) and not is_instant and active.state_attached:
				state.inhibition.finish_attachment(active, true)
	state.inhibition.end_state_mutation()
	if not state.owns_publication(epoch, active, spec):
		return active
	if commits_base:
		_notify_committed_hooks(state, evaluation.base_mutations, owned_writes, epoch)
	if not state.owns_publication(epoch, active, spec):
		return active

	if not is_instant:
		state.operations.publish_added(active)
	if not state.owns_publication(epoch, active, spec):
		return active

	state.operations.component_applied(spec, active)
	if not state.owns_publication(epoch, active, spec):
		return active
	if evaluation.plays_cues_for_spec(spec):
		state.play_cues(spec.lifetime_definition().application_cues(), spec, active.handle)
	if not state.owns_publication(epoch, active, spec):
		return active
	state.dispatch_events(spec)
	if not state.owns_publication(epoch, active, spec):
		return active
	state.notify_received(spec)
	if not state.owns_publication(epoch, active, spec):
		return active
	state.chain.fire_on_application(spec)
	# An execution's own children follow its numbers, so a periodic effect fires
	# none here - nothing of its was committed - and fires them per tick instead.
	if commits_base and state.owns_publication(epoch, active, spec):
		state.chain.fire_from_execution(evaluation, spec)

	# A periodic effect that says so ticks the moment it lands, rather than one
	# period later. Last, so that first tick sees an application that has
	# entirely happened - its tags granted, its cues played, its listeners told.
	if (
		not is_instant
		and state.owns_publication(epoch, active, spec)
		and active.is_periodic()
		and spec.lifetime_definition().ticks_on_application()
	):
		tick(state, active)

	return active


## Each execute hook receives an explicit, short-lived dependency capability.
## No scope is kept on the ASC or the published spec.
static func _notify_committed_hooks(
	state: GameplayEffectRuntimeState, mutations: Array[AttributeBaseMutation],
	journal: GameplayAttributeWriteJournal, epoch: int
) -> void:
	if journal == null:
		state.notify_execute_hooks(mutations)
		return
	for staged: AttributeBaseMutation in mutations:
		if not state.accepts_generation(epoch) or not journal.is_valid():
			return
		var data: GameplayEffectExecuteData = staged.execute_data
		if data == null:
			continue
		var fence: GameplayAttributeWriteFence = GameplayAttributeWriteFence.capture(state.attributes)
		data.begin_owned_dependencies(journal)
		var single: Array[AttributeBaseMutation] = [staged]
		state.notify_execute_hooks(single)
		data.end_owned_dependencies()
		if not state.accepts_generation(epoch) or not fence.owned_base_changes(state.attributes, journal):
			journal.refuse_dependency()
			return


## Play the cues and fire the events of one periodic tick. Called by the
## scheduler, which owns when a tick is due.
static func tick(state: GameplayEffectRuntimeState, active: ActiveGameplayEffect) -> void:
	if active == null or not state.contains_active(active) or active.inhibited:
		return

	var epoch: int = state.generation()
	var spec: GameplayEffectSpec = active.spec
	if not _owns_tick(state, epoch, active, spec):
		return
	var evaluation: GameplayEffectEvaluationResult = state.evaluate_spec(
		spec, active.application_order, active.handle
	)
	if not _owns_tick(state, epoch, active, spec):
		return
	if not evaluation.is_ok():
		state.report_refusal(evaluation)
		return

	if not GameplayAttributeWriteJournal.commit_batch(state.attributes, evaluation.base_mutations):
		evaluation.status = AttributeEvaluationResult.Status.INVALID_OPERATION
		state.report_refusal(evaluation)
		return

	state.recompose_and_emit(spec)
	if not _owns_tick(state, epoch, active, spec):
		return
	state.notify_execute_hooks(evaluation.base_mutations)

	if not _owns_tick(state, epoch, active, spec):
		return

	state.operations.component_executed(spec, active)
	if not _owns_tick(state, epoch, active, spec):
		return

	state.operations.publish_executed(spec, active)
	if not _owns_tick(state, epoch, active, spec):
		return

	if evaluation.plays_cues_for_spec(spec):
		state.play_cues(spec.lifetime_definition().periodic_cues(), spec, active.handle)
	if not _owns_tick(state, epoch, active, spec):
		return

	state.dispatch_events(spec)
	if _owns_tick(state, epoch, active, spec):
		state.chain.fire_from_execution(evaluation, spec)


static func _owns_tick(
	state: GameplayEffectRuntimeState, epoch: int, active: ActiveGameplayEffect, spec: GameplayEffectSpec
) -> bool:
	return state.owns_publication(epoch, active, spec) and not active.inhibited
