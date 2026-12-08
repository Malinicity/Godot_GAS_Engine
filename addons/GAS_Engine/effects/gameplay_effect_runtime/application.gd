## Preflight, preparation, provisional purge and application admission.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectRuntimeApplication extends RefCounted

## Apply one spec to this ASC. Preflight (validate, then every component's
## can_apply) runs before purge/evaluation/any observable write; preparation
## is ephemeral and reversible; only then does the purge - itself reversible
## until this application's own outcome is known - and the evaluator run. A
## refusal at any stage is total.
static func apply(state: GameplayEffectRuntimeState, spec: GameplayEffectSpec) -> GameplayEffectApplicationResult:
	var epoch: int = state.generation()
	if not state.accepts_generation(epoch) or spec == null or not spec.is_applicable():
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	if spec.chain_depth > GameplayEffectRuntimeState.MAX_EFFECT_CHAIN_DEPTH:
		return state._refuse(GameplayEffectApplicationResult.Status.CHAIN_DEPTH_EXCEEDED, spec)

	var definition: GameplayEffectLifetimeDefinition = spec.lifetime_definition()
	if state._is_immune_to(spec):
		return state._refuse(GameplayEffectApplicationResult.Status.IMMUNE, spec)
	if not state.accepts_generation(epoch):
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	var effect: GameplayEffect = spec.effect_def
	if not state.components.validate_slots(effect, definition.component_slots()).is_ok():
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_DEFINITION, spec)
	if not state.accepts_generation(epoch):
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	# Preflight must know whether it prepares a new row or a stack join.
	var stack_candidate: ActiveGameplayEffect = state.stacking.find_candidate(spec)
	var purge_query: GameplayEffectQuery = definition.purge_query()
	# An application cleansing its own old stack is a fresh application.
	# Never prepare a join against state that this transaction will extract.
	if stack_candidate != null and purge_query != null and not purge_query.is_empty() and purge_query.matches_with_tags(stack_candidate, state.tags):
		stack_candidate = null
	if not state.accepts_generation(epoch):
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	var request: GameplayEffectComponentApplyRequest = state.operations.build_request(spec)
	if request == null:
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	request.existing_active_effect = stack_candidate
	if not state.components.can_apply_all(request).is_allowed():
		return state._refuse(GameplayEffectApplicationResult.Status.COMPONENT_REJECTED, spec)
	if not state.accepts_generation(epoch):
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	var prepared_states: Array[GameplayEffectComponentState] = []
	if not state.components.prepare_all(request, prepared_states):
		return state._refuse(GameplayEffectApplicationResult.Status.COMPONENT_REJECTED, spec)
	spec.set_prepared_component_states(prepared_states)
	if not state.accepts_generation(epoch):
		state.components.discard_for(spec)
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)

	# Runs before evaluation so the new math sees the state it will land in,
	# reversible until the incoming effect's own outcome is known.
	var purge: GameplayEffectPurgeTransaction = GameplayEffectPurgeTransaction.open(state.membership, state.handles, state.tags, state.attributes)
	state.track_purge(purge)
	purge.stage(purge_query)

	# TARGET+SNAPSHOT reads this post-purge state, never what stood before.
	if not purge.is_ready() or not state.accepts_generation(epoch) or not state.operations.capture_target(spec) or (stack_candidate != null and not state.membership.contains(stack_candidate)):
		return _rollback_refusal(state, purge, spec, GameplayEffectApplicationResult.Status.EVALUATION_FAILED)

	if not state.accepts_generation(epoch):
		return _rollback_refusal(state, purge, spec, GameplayEffectApplicationResult.Status.INVALID_SPEC)

	if stack_candidate != null:
		# Stacking logs its own refusals.
		var stack_result: GameplayEffectApplicationResult = state.stacking.apply_to_existing(stack_candidate, spec)
		if stack_result.is_ok():
			if state.accepts_generation(epoch):
				purge.commit(state.operations)
			state.forget_purge(purge)
		else:
			if not state._rollback_purge(purge):
				state.components.discard_for(spec)
				return state._refuse(GameplayEffectApplicationResult.Status.ROLLBACK_FAILED, spec)
			state.components.discard_for(spec)
		return stack_result

	# Reserve before invoking user math; nested applications need distinct orders.
	var order: int = state.reserve_application_order()
	var evaluation: GameplayEffectEvaluationResult = state.evaluate_spec(spec, order)
	if not state.accepts_generation(epoch):
		return _rollback_refusal(state, purge, spec, GameplayEffectApplicationResult.Status.INVALID_SPEC)
	if not evaluation.is_ok():
		var restored: bool = state._rollback_purge(purge)
		state.components.discard_for(spec)
		state.report_refusal(evaluation)
		if not restored:
			return state._refuse(GameplayEffectApplicationResult.Status.ROLLBACK_FAILED, spec)
		return GameplayEffectApplicationResult.failure(
			GameplayEffectApplicationResult.Status.EVALUATION_FAILED,
			spec, evaluation.status, evaluation.error_attribute_name
		)

	if spec.period <= 0.0 and not GameplayAttributeWriteJournal.can_commit_batch(state.attributes, evaluation.base_mutations, spec.cost_write_journal):
		return _rollback_refusal(state, purge, spec, GameplayEffectApplicationResult.Status.EVALUATION_FAILED)
	purge.commit(state.operations)
	state.forget_purge(purge)
	if not state.accepts_generation(epoch):
		state.components.discard_for(spec)
		return state._refuse(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	var active: ActiveGameplayEffect = GameplayEffectRuntimeExecution.commit(state, spec, evaluation, order)
	if active == null:
		state.components.discard_for(spec)
		return state._refuse(GameplayEffectApplicationResult.Status.EVALUATION_FAILED, spec)
	return GameplayEffectApplicationResult.ok(spec, active)


static func _rollback_refusal(
	state: GameplayEffectRuntimeState, purge: GameplayEffectPurgeTransaction,
	spec: GameplayEffectSpec, refusal: GameplayEffectApplicationResult.Status
) -> GameplayEffectApplicationResult:
	var restored: bool = state._rollback_purge(purge)
	state.components.discard_for(spec)
	return state._refuse(refusal if restored else GameplayEffectApplicationResult.Status.ROLLBACK_FAILED, spec)
