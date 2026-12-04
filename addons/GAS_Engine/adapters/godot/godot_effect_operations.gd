## Shared Godot effect evaluation and publication operations, with no coordinator reference.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectOperations extends GameplayPurgePublicationPort

var owner_asc: AbilitySystemComponent = null
var attributes: GameplayAttributeRuntime = null
var refusal_log: GameplayEffectRefusalLog = null
var cue_params: GameplayCueParamsRuntime = null
var inhibition: GameplayEffectInhibitionRuntime = null
var components: GameplayEffectComponentRuntime = null
var chain: GameplayEffectChainRuntime = null


func evaluate_spec(
	spec: GameplayEffectSpec, order: int, effect_handle: GameplayEffectHandle = null
) -> GameplayEffectEvaluationResult:
	var request: GameplayEffectEvaluator.Request = GameplayEffectEvaluator.Request.new()
	request.spec = spec
	request.attributes = attributes
	request.owner_asc = owner_asc
	request.application_order = order
	request.mode = mode_for(spec)
	request.source_asc = spec.source_asc
	request.effect_handle = effect_handle
	return GameplayEffectEvaluator.evaluate(request)


static func mode_for(spec: GameplayEffectSpec) -> GameplayEffectEvaluator.Mode:
	if spec.effect_def.policy == GameplayEffect.DurationPolicy.INSTANT:
		return GameplayEffectEvaluator.Mode.BASE_MUTATION
	if spec.period > 0.0:
		return GameplayEffectEvaluator.Mode.BASE_MUTATION
	return GameplayEffectEvaluator.Mode.CONTRIBUTION


func report_refusal(evaluation: GameplayEffectEvaluationResult) -> void:
	refusal_log.record(GameplayEffectApplicationResult.failure(
		GameplayEffectApplicationResult.Status.EVALUATION_FAILED, null, evaluation.status, evaluation.error_attribute_name
	))
	GodotEffectPublication.refused(owner_asc, evaluation.status, evaluation.error_attribute_name)


func recompose_and_emit(source_spec: GameplayEffectSpec) -> void:
	GodotAttributePublication.recompose(attributes, owner_asc, source_spec)


func notify_execute_hooks(mutations: Array[AttributeBaseMutation]) -> void:
	for staged: AttributeBaseMutation in mutations:
		if staged.execute_data != null:
			attributes.notify_gameplay_effect_execute(staged.execute_data)


func play_cues(
	bindings: Array[GameplayCueBinding],
	spec: GameplayEffectSpec,
	effect_handle: GameplayEffectHandle = null
) -> void:
	if owner_asc == null:
		return
	for binding: GameplayCueBinding in bindings:
		owner_asc.execute_cue(cue_params_for(binding.cue_tag, spec, effect_handle, binding))


func cue_params_for(
	cue_tag: StringName,
	spec: GameplayEffectSpec,
	effect_handle: GameplayEffectHandle = null,
	binding: GameplayCueBinding = null
) -> GameplayCueParams:
	return cue_params.params_for(cue_tag, spec, effect_handle, binding)


func dispatch_events(spec: GameplayEffectSpec) -> void:
	if owner_asc == null:
		return
	owner_asc.dispatch_effect_events(spec)


func notify_received(spec: GameplayEffectSpec) -> void:
	GodotEffectPublication.received(owner_asc, spec)


func publish_tag_removal(tag: StringName, change: GameplayTagRuntime.Change, count: int) -> void:
	if is_instance_valid(owner_asc):
		owner_asc.emit_tag_change(tag, change, count)


func publish_attribute_mutation(mutation: AttributeMutationResult) -> void:
	GodotAttributePublication.publish(owner_asc, mutation, null)


func publish_purged_effect(active: ActiveGameplayEffect) -> void:
	if inhibition != null:
		inhibition.finalize_purged(active)
	if components != null:
		components.notify_removed(active.spec, active, owner_asc)
	if chain != null:
		chain.fire_on_removal(active, ActiveGameplayEffect.RemovalReason.CLEANSE)
	GodotEffectPublication.removed(owner_asc, active, ActiveGameplayEffect.RemovalReason.CLEANSE)
