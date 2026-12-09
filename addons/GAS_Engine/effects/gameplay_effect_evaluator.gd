## Pure evaluation of one spec into staged work.
##
## This class reads state and returns a result. It does not emit signals, write
## to Resources, touch the SceneTree, start timers, write tags or mutate active
## effects. That is what makes a cost preview and the commit that follows it
## provably the same computation: they call this, once each, on the same inputs.
##
## The split is enforced here:
##
##     standard active modifier  -> contribution to the aggregator
##     execution calculation     -> instant mutation of the underlying base
##
## and an attribute that receives both in one evaluation is written once, in a
## defined order: the execution decides the base, and the standard modifiers
## compose over what it decided. That is the order this file has always run in,
## and it is the order the aggregate already works by - a base, and passes over
## it - so there is one rule rather than one per mechanism.
##
## What is still refused is a write whose target is ambiguous: an attribute two
## of this entity's sets declare. Not for want of an order, but because the
## write itself has two possible destinations and picking the set that happens
## to be listed first is an answer that changes when somebody reorders a list.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectEvaluator extends GameplayEffectEvaluationStages

## Evaluate a spec into staged base mutations and contributions.
##
## Nothing here is applied. The caller commits, and only if `is_ok()`.
static func evaluate(request: Request) -> GameplayEffectEvaluationResult:
	if request == null or request.spec == null or request.spec.effect_def == null or request.attributes == null:
		return GameplayEffectEvaluationResult.failure(AttributeEvaluationResult.Status.INVALID_SPEC, &"")

	# The supplied environment and per-evaluation cache never leak into later ticks.
	var supplied: GameplayEffectEvaluationPort = request.environment
	if supplied == null:
		request.environment = GodotEffectEvaluation.new(request.source_asc, request.owner_asc)
	request.spec._begin_evaluation_cache()
	var result: GameplayEffectEvaluationResult = _evaluate_inner(request)
	request.spec._end_evaluation_cache()
	request.environment = supplied
	return result


static func _evaluate_inner(request: Request) -> GameplayEffectEvaluationResult:
	var spec: GameplayEffectSpec = request.spec
	var result: GameplayEffectEvaluationResult = GameplayEffectEvaluationResult.new()

	# Authored magnitudes resolve once, before executions run, so an
	# execution calculation's own get_magnitude()/set_magnitude() sees this
	# evaluation's real values rather than nothing yet prepared.
	if not _resolve_authored_magnitudes(request, result):
		return result

	var produced: GameplayExecutionOutput = request.environment.execute(spec)
	if produced == null:
		return GameplayEffectEvaluationResult.failure(AttributeEvaluationResult.Status.INVALID_SPEC, &"")
	result.execution_output = produced
	if spec.had_invalid_magnitude_access():
		return GameplayEffectEvaluationResult.failure(AttributeEvaluationResult.Status.INVALID_MODIFIER_INDEX, &"")

	var unresolved: GameplayAttributeRef = GameplayExecutionPipeline.first_unresolved(
		produced, request.attributes
	)
	if unresolved != null:
		return GameplayEffectEvaluationResult.failure(
			AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND, unresolved.attribute_name
		)

	var writes: Array[AttributeModifierContribution] = GameplayExecutionPipeline.writes_of(
		produced, request.application_order, spec.stack_count, _channel_folded_profile(request)
	)
	var modifier_targets: Array[StringName] = _modifier_attribute_names(spec)

	# An attribute two of this entity's sets declare - a driver and the vehicle
	# both having `health` - is two attributes with one name, and every write
	# below is addressed by that name. Refused rather than sent to whichever set
	# was listed first, which is an answer that changes when somebody reorders
	# the list and reports nothing when it does.
	var ambiguous: StringName = request.attributes.first_ambiguous(
		GameplayExecutionPipeline.attributes_of(writes)
	)
	if ambiguous == &"":
		ambiguous = request.attributes.first_ambiguous(modifier_targets)
	if ambiguous != &"":
		return GameplayEffectEvaluationResult.failure(AttributeEvaluationResult.Status.AMBIGUOUS_ATTRIBUTE_WRITE, ambiguous)

	_stage_execution_writes(request, writes, modifier_targets, result)
	if not result.is_ok():
		return result

	if request.mode == Mode.CONTRIBUTION:
		_build_contributions(request, modifier_targets, result)
	else:
		_stage_modifier_base_mutations(request, modifier_targets, writes, result)

	return result

#region Affordability
## Whether every attribute this cost touches can pay it in full from its
## durable base. A temporary buff does not subsidise it - Mana base 10 with
## an active +20 cannot pay 20, since committing -20 to base gets reduced by
## the clamp, and a cost the clamp had to shrink was survivable, not
## affordable.
##
## Lives here rather than on the component that exposes it, because it is
## this evaluator's own answer read a second way: it builds the very request
## a commit builds, on an isolated spec copy, so a preview cannot disagree
## with the commit or mutate anything.
static func can_afford(
	effect: GameplayEffect, effect_level: float, asc: AbilitySystemComponent
) -> bool:
	if effect == null:
		return true

	var context: GameplayEffectContext = GameplayEffectContext.new(asc.get_effect_target())
	var probe: GameplayEffectSpec = GameplayEffectSpec.new(effect, context, effect_level)

	var request: Request = Request.new()
	request.spec = probe
	request.attributes = asc.attributes
	request.owner_asc = asc
	request.application_order = 0
	request.mode = Mode.BASE_MUTATION
	request.source_asc = probe.source_asc

	var evaluation: GameplayEffectEvaluationResult = evaluate(request)
	if not evaluation.is_ok():
		return false

	var against_current: bool = asc.uses_channel_folded_contracts()
	for staged: AttributeBaseMutation in evaluation.base_mutations:
		if against_current:
			# The channel-folded question, and the whole question: does it fit in
			# what the attribute is worth right now. The durable base is not what funds a
			# cost there, so its sign says nothing about affordability.
			if not _affordable_from_current(request.attributes, staged):
				return false
			continue

		# A cost cannot create debt merely because an AttributeSet chose not to
		# clamp below zero. This check is independent of clamp behavior.
		if staged.requested_base_value < 0.0:
			return false
		if not is_equal_approx(staged.committed_base_value, staged.requested_base_value):
			return false
	return true


## Whether the charge fits in what the attribute is worth right now.
##
## The channel-folded profile prices against the current value, this engine
## has always priced against the durable base, and on a buffed attribute those
## are different numbers: a shield that adds 50 mana is mana you can spend
## under one contract and cannot under the other. Neither is wrong, and a
## project that changed answer without asking would have every cost silently
## repriced - so the profile decides, and the default keeps what it had.
static func _affordable_from_current(
	attributes: GameplayAttributeRuntime, staged: AttributeBaseMutation
) -> bool:
	var spent: float = staged.old_base_value - staged.requested_base_value
	if spent <= 0.0:
		return true
	return attributes.get_current_value(staged.attribute_name) >= spent
#endregion
