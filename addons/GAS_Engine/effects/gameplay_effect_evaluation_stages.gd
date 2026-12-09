## Typed evaluation inputs, magnitude resolution and staged modifier/execution math.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayEffectEvaluationStages extends RefCounted



## How this effect's standard modifiers are meant to land.
##
## BASE_MUTATION covers INSTANT and PERIODIC: the modifiers transform the
## durable value once and leave nothing behind. CONTRIBUTION covers DURATION and
## INFINITE: the modifiers join the aggregator and are removed with the effect.
enum Mode {
	BASE_MUTATION = GameplayEffectWritePolicy.Mode.BASE_MUTATION,
	CONTRIBUTION = GameplayEffectWritePolicy.Mode.CONTRIBUTION,
}


## The inputs one evaluation needs, as one typed value.
##
## Bundled so the spec and application order cannot diverge.
class Request extends RefCounted:
	var spec: GameplayEffectSpec = null
	var attributes: GameplayAttributeRuntime = null
	var owner_asc: AbilitySystemComponent = null
	var mode: GameplayEffectEvaluationStages.Mode = Mode.CONTRIBUTION
	var application_order: int = 0
	## Populated from `spec.source_asc`. A magnitude or execution calculation
	## that needs the instigator's ASC reads it from here rather than
	## re-deriving it from a Node each has its own opinion about.
	var source_asc: AbilitySystemComponent = null
	## The active effect this evaluation belongs to, for
	## GameplayEffectExecuteData.effect_handle - null for the initial
	## apply() evaluation, since no handle exists yet at that point for any
	## effect type.
	var effect_handle: GameplayEffectHandle = null
	var environment: GameplayEffectEvaluationPort = null

#region Magnitudes
## Resolve every modifier's authored magnitude once for this evaluation and
## cache each by index, so get_magnitude() answers consistently for the rest
## of it. One modifier failing to resolve fails the whole evaluation, the
## same as any other refusal here.
static func _resolve_authored_magnitudes(
	request: Request, result: GameplayEffectEvaluationResult
) -> bool:
	var spec: GameplayEffectSpec = request.spec
	var context: GameplayMagnitudeContext = request.environment.magnitudes(spec)

	for index: int in spec.modifier_count():
		var modifier: GameplayEffectModifier = spec.lifetime_definition().modifier_at(index)
		if modifier == null or modifier.magnitude == null:
			continue
		if _is_direct_live_self_cycle(modifier):
			result.status = AttributeEvaluationResult.Status.LIVE_MAGNITUDE_CYCLE
			result.error_attribute_name = modifier.resolved_attribute_name()
			return false
		var resolved: GameplayMagnitudeResult = modifier.magnitude.resolve(context)
		if not resolved.is_ok():
			result.status = _translate_magnitude_status(resolved.status)
			result.error_attribute_name = modifier.resolved_attribute_name()
			return false
		spec._cache_evaluation_magnitude(index, resolved.value)
	return true


## A modifier whose magnitude reads, LIVE, the exact TARGET attribute it
## itself writes: the contribution's own output would be an input to
## computing itself, on every single read, not merely on a later reactive
## update - refused before it is ever evaluated once, not just before a
## GameplayLiveMagnitudeBinding would be created for it.
static func _is_direct_live_self_cycle(modifier: GameplayEffectModifier) -> bool:
	var attribute_based: GameplayAttributeBasedMagnitude = modifier.magnitude as GameplayAttributeBasedMagnitude
	if attribute_based == null or attribute_based.capture == null:
		return false
	var capture: GameplayAttributeCaptureDefinition = attribute_based.capture
	return (
		capture.policy == GameplayAttributeCaptureDefinition.Policy.LIVE
		and capture.actor == GameplayAttributeCaptureDefinition.Actor.TARGET
		and capture.resolved_attribute_name() == modifier.resolved_attribute_name()
	)


## GameplayMagnitudeResult's reasons, translated to this evaluator's own
## vocabulary - the one it already reports through, so a caller checking
## `result.status` never has to know two different failure enums exist.
static func _translate_magnitude_status(
	status: GameplayMagnitudeResult.Status
) -> AttributeEvaluationResult.Status:
	match status:
		GameplayMagnitudeResult.Status.MISSING_CAPTURE:
			return AttributeEvaluationResult.Status.MISSING_CAPTURE
		GameplayMagnitudeResult.Status.MISSING_SET_BY_CALLER:
			return AttributeEvaluationResult.Status.MISSING_SET_BY_CALLER
		GameplayMagnitudeResult.Status.ATTRIBUTE_NOT_FOUND:
			return AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
		GameplayMagnitudeResult.Status.CALCULATION_FAILED:
			return AttributeEvaluationResult.Status.MAGNITUDE_CALCULATION_FAILED
		GameplayMagnitudeResult.Status.NON_FINITE_VALUE:
			return AttributeEvaluationResult.Status.NON_FINITE_VALUE
		_:
			return AttributeEvaluationResult.Status.INVALID_MAGNITUDE_DEFINITION
#endregion


#region Execution calculations
## Turn what the executions decided into staged base writes. Always routed
## through the execute-hook - an ExecCalc output triggers pre/post regardless of
## the containing effect's duration policy, unlike a standard modifier.
##
## An attribute the effect's own modifiers also write is skipped here when they
## write the base too, because then both belong in one write: staging it twice
## would move the base twice and fire the execute hook twice for one
## application. Under CONTRIBUTION they never collide - the modifiers become
## contributions and compose over whatever base this leaves behind.
static func _stage_execution_writes(
	request: Request,
	writes: Array[AttributeModifierContribution],
	modifier_targets: Array[StringName],
	result: GameplayEffectEvaluationResult
) -> void:
	var modifiers_write_the_base: bool = request.mode == Mode.BASE_MUTATION
	for attribute_name: StringName in GameplayExecutionPipeline.attributes_of(writes):
		if modifiers_write_the_base and modifier_targets.has(attribute_name):
			continue

		var composed: float = _composed_execution_base(request, attribute_name, writes, result)
		if not result.is_ok():
			return
		if not _stage_effect_mutation(request, attribute_name, composed, result):
			return


## What one attribute is worth once this evaluation's executions have had their
## say - the base itself when none of them named it.
static func _composed_execution_base(
	request: Request,
	attribute_name: StringName,
	writes: Array[AttributeModifierContribution],
	result: GameplayEffectEvaluationResult
) -> float:
	# Which arithmetic this entity composes by is asked of the component every
	# time rather than cached, for the reason GameplayAttributeRuntime gives:
	# the profile is data somebody can change.
	var channel_folded: bool = _channel_folded_profile(request)
	var folded: AttributeAggregateMath.Composed = GameplayExecutionPipeline.compose(
		request.attributes, attribute_name, writes, channel_folded
	)
	if not folded.is_ok():
		result.status = folded.status
		result.error_attribute_name = attribute_name
		return 0.0
	return folded.value


## Stage one attribute's effect-driven base write through
## stage_gameplay_effect_base_write, appending to result.base_mutations on
## success. False means result already carries the failure -
## GAMEPLAY_EFFECT_EXECUTE_REJECTED for a pre-hook veto, the same as any other
## refusal an evaluation can produce.
static func _stage_effect_mutation(
	request: Request, attribute_name: StringName, requested: float, result: GameplayEffectEvaluationResult
) -> bool:
	var data: GameplayEffectExecuteData = GameplayEffectExecuteData.new()
	data.spec = request.spec
	data.effect_handle = request.effect_handle
	request.environment.bind_hook(data)
	data.attribute_name = attribute_name
	data.requested_base = requested
	data.proposed_base = requested

	var staged: AttributeBaseMutation = request.attributes.stage_gameplay_effect_base_write(data)
	if staged == null:
		result.status = AttributeEvaluationResult.Status.GAMEPLAY_EFFECT_EXECUTE_REJECTED
		result.error_attribute_name = attribute_name
		return false
	if not is_finite(staged.committed_base_value):
		result.status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
		result.error_attribute_name = attribute_name
		return false

	result.base_mutations.append(staged)
	return true
#endregion


#region Modifiers
## A standard modifier's resolved magnitude, scaled by the stack it belongs
## to when the effect asks for it. Never applies to an execution
## calculation's own math - that reads spec.stack_count itself and decides.
static func stack_scaled_value(
	spec: GameplayEffectSpec, magnitude: float, channel_folded: bool = false
) -> float:
	return stack_scaled_for(
		spec, magnitude, GameplayEffectModifier.Operation.ADD, channel_folded
	)


## What one modifier of a stack is worth, by what its operation means.
static func stack_scaled_for(
	spec: GameplayEffectSpec,
	magnitude: float,
	operation: GameplayEffectModifier.Operation,
	channel_folded: bool = false
) -> float:
	if spec == null or spec.effect_def == null or not spec.lifetime_definition().scales_stacks():
		return magnitude
	return AttributeAggregateMath.stack_scaled(
		magnitude, float(spec.stack_count), operation, channel_folded
	)


static func _stack_scaled_magnitude(
	spec: GameplayEffectSpec, index: int, channel_folded: bool
) -> float:
	var modifier: GameplayEffectModifier = spec.lifetime_definition().modifier_at(index)
	return stack_scaled_for(spec, spec.get_magnitude(index), modifier.operation, channel_folded)


## Which arithmetic this request's entity composes by.
##
## Asked of the component every time rather than cached, for the reason
## GameplayAttributeRuntime gives: the profile is data somebody can change.
static func _channel_folded_profile(request: Request) -> bool:
	return request.environment.target_reads().channel_folded()


## Every attribute a standard modifier writes to, without duplicates.
static func _modifier_attribute_names(spec: GameplayEffectSpec) -> Array[StringName]:
	var names: Array[StringName] = []
	for index: int in spec.modifier_count():
		var modifier: GameplayEffectModifier = spec.lifetime_definition().modifier_at(index)
		var target: StringName = modifier.resolved_attribute_name() if modifier != null else &""
		if not target.is_empty() and not names.has(target):
			names.append(target)
	return names


## Build one contribution per modifier, for an effect that stays active.
## Whether this one modifier applies to this pairing at all.
##
## A condition on the modifier rather than on the effect, which is what lets one
## effect hit harder against the undead and normally against everything else
## without being authored twice. Unmet is not a refusal: the modifier simply is
## not part of this application, and the rest of the effect goes on as written.
##
## The source is judged by the tags it had when the application was made, not by
## whatever it carries now - it is the same snapshot every other capture reads,
## for the same reason.
static func _qualifies(request: Request, modifier: GameplayEffectModifier) -> bool:
	if modifier.source_requirements != null:
		if not modifier.source_requirements.matches_tags(request.spec.source_tags_snapshot):
			return false
	if modifier.target_requirements != null:
		var carried: Array[StringName] = request.environment.target_reads().held_tags()
		if not modifier.target_requirements.matches_tags(carried):
			return false
	return true


static func _build_contributions(
	request: Request, modifier_targets: Array[StringName], result: GameplayEffectEvaluationResult
) -> void:
	var spec: GameplayEffectSpec = request.spec
	for attribute_name: StringName in modifier_targets:
		if not request.attributes.has(attribute_name):
			result.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
			result.error_attribute_name = attribute_name
			result.contributions.clear()
			return
		# A meta attribute holds nothing between applications, so a lasting
		# contribution to one is a contradiction in the authoring. Refused here,
		# while somebody can still be told which effect did it.
		var declared: AttributeData = request.attributes.find(attribute_name)
		if declared != null and declared.is_meta:
			result.status = AttributeEvaluationResult.Status.META_ATTRIBUTE_CANNOT_PERSIST
			result.error_attribute_name = attribute_name
			result.contributions.clear()
			return

	for index: int in spec.modifier_count():
		var modifier: GameplayEffectModifier = spec.lifetime_definition().modifier_at(index)
		if modifier == null or modifier.resolved_attribute_name().is_empty():
			continue
		if not _qualifies(request, modifier):
			continue

		var magnitude: float = _stack_scaled_magnitude(spec, index, _channel_folded_profile(request))
		if not is_finite(magnitude):
			result.status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
			result.error_attribute_name = modifier.resolved_attribute_name()
			result.contributions.clear()
			return

		if modifier.operation == GameplayEffectModifier.Operation.DIVIDE and is_zero_approx(magnitude):
			result.status = AttributeEvaluationResult.Status.DIVISION_BY_ZERO
			result.error_attribute_name = modifier.resolved_attribute_name()
			result.contributions.clear()
			return

		# An operation outside the enum entirely - a resource written by another
		# version, or set from code. `_compose()` has a `_:` branch for it, but that
		# runs long after the effect is registered, so the refusal has nowhere to go
		# and the attribute silently stops recomposing for EVERY effect, not just
		# this one. Refused here, beside its two siblings, so no contribution ever
		# carries one - asked of the enum's keys, as `values()` builds an array a call.
		if GameplayEffectModifier.Operation.find_key(modifier.operation) == null:
			result.status = AttributeEvaluationResult.Status.INVALID_OPERATION
			result.error_attribute_name = modifier.resolved_attribute_name()
			result.contributions.clear()
			return

		var contribution: AttributeModifierContribution = AttributeModifierContribution.new()
		contribution.attribute_name = modifier.resolved_attribute_name()
		contribution.operation = modifier.operation
		contribution.evaluation_channel = modifier.evaluation_channel
		contribution.magnitude = magnitude
		contribution.modifier_index = index
		contribution.application_order = request.application_order
		result.contributions.append(contribution)

	if not result.contributions.is_empty():
		var aggregate_check: AttributeAggregateValidationResult = (
			request.attributes.validate_additional_contributions(result.contributions)
		)
		if not aggregate_check.is_ok():
			result.status = aggregate_check.status
			result.error_attribute_name = aggregate_check.attribute_name
			result.contributions.clear()


## Apply the canonical formula to each affected attribute's BASE and stage the
## outcome. This is the instant and periodic path: the transformation happens
## once and nothing is registered with the aggregator.
static func _stage_modifier_base_mutations(
	request: Request,
	modifier_targets: Array[StringName],
	writes: Array[AttributeModifierContribution],
	result: GameplayEffectEvaluationResult
) -> void:
	for attribute_name: StringName in modifier_targets:
		if not request.attributes.has(attribute_name):
			result.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
			result.error_attribute_name = attribute_name
			result.base_mutations.clear()
			return

		# Starting from what the executions made of it, which is the defined
		# order: the calculation decides the base and these compose over it.
		var starting: float = _composed_execution_base(request, attribute_name, writes, result)
		if not result.is_ok():
			result.base_mutations.clear()
			return

		var composed: float = _compose_for_attribute(request, attribute_name, starting, result)
		if not result.is_ok():
			result.base_mutations.clear()
			return

		if not _stage_effect_mutation(request, attribute_name, composed, result):
			result.base_mutations.clear()
			return


## The canonical order applied to one attribute using only THIS spec's modifiers.
##
## The aggregator applies the same order over active contributions. Both had to
## exist because the inputs differ - a base transformation versus a live stack -
## but the arithmetic is written once in each and verified against the same
## table of cases: base 10, +10, x2 is 40 in both.
static func _compose_for_attribute(
	request: Request,
	attribute_name: StringName,
	base: float,
	result: GameplayEffectEvaluationResult
) -> float:
	var spec: GameplayEffectSpec = request.spec
	var total_add: float = 0.0
	var product_multiply: float = 1.0
	var product_divide: float = 1.0
	var winning_index: int = -1
	var winning_magnitude: float = 0.0

	for index: int in spec.modifier_count():
		var modifier: GameplayEffectModifier = spec.lifetime_definition().modifier_at(index)
		if modifier == null or modifier.resolved_attribute_name() != attribute_name:
			continue

		var magnitude: float = _stack_scaled_magnitude(spec, index, _channel_folded_profile(request))
		if not is_finite(magnitude):
			result.status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
			result.error_attribute_name = attribute_name
			return 0.0

		match modifier.operation:
			GameplayEffectModifier.Operation.ADD:
				total_add += magnitude
			GameplayEffectModifier.Operation.MULTIPLY:
				product_multiply *= magnitude
			GameplayEffectModifier.Operation.DIVIDE:
				if is_zero_approx(magnitude):
					result.status = AttributeEvaluationResult.Status.DIVISION_BY_ZERO
					result.error_attribute_name = attribute_name
					return 0.0
				product_divide *= magnitude
			GameplayEffectModifier.Operation.OVERRIDE:
				# Within one effect the higher modifier index wins.
				if index > winning_index:
					winning_index = index
					winning_magnitude = magnitude
			_:
				result.status = AttributeEvaluationResult.Status.INVALID_OPERATION
				result.error_attribute_name = attribute_name
				return 0.0

	var composed: float = ((base + total_add) * product_multiply) / product_divide
	if winning_index >= 0:
		composed = winning_magnitude

	if not is_finite(composed):
		result.status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
		result.error_attribute_name = attribute_name
		return 0.0

	return composed
#endregion
