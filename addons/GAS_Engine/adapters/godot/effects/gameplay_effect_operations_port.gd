## Effect evaluation and committed outputs; no concrete entity lookup.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectOperationsPort extends GameplayEffectStatePublicationPort


static func mode_for(spec: GameplayEffectSpec) -> GameplayEffectEvaluator.Mode:
	return int(GameplayEffectWritePolicy.mode_for(
		spec.lifetime_definition().clock_rules().policy(), spec.period
	)) as GameplayEffectEvaluator.Mode


## New gameplay admission may be suspended even while the publication
## port remains available to release existing receipts.
func can_admit() -> bool:
	return is_available()


func build_request(_spec: GameplayEffectSpec) -> GameplayEffectComponentApplyRequest:
	return null


func capture_target(_spec: GameplayEffectSpec) -> bool:
	return false


func evaluate_spec(
	_spec: GameplayEffectSpec, _order: int, _effect_handle: GameplayEffectHandle = null
) -> GameplayEffectEvaluationResult:
	return GameplayEffectEvaluationResult.failure(AttributeEvaluationResult.Status.INVALID_SPEC, &"")


func report_refusal(_evaluation: GameplayEffectEvaluationResult) -> void:
	pass


func recompose_and_emit(_source_spec: GameplayEffectSpec) -> void:
	pass


func publish_attribute_changes(mutations: Array[AttributeMutationResult], _source_spec: GameplayEffectSpec) -> void:
	for mutation: AttributeMutationResult in mutations:
		if mutation.current_changed:
			publish_attribute_mutation(mutation)


func publish_tag_receipt(receipt: GameplayTagState.ChangeReceipt) -> void:
	publish_tag_change(receipt.tag, int(receipt.change) as GameplayTagRuntime.Change, receipt.count_after)


func notify_execute_hooks(_mutations: Array[AttributeBaseMutation]) -> void:
	pass


func play_cues(
	_bindings: Array[GameplayCueBinding], _spec: GameplayEffectSpec, _effect_handle: GameplayEffectHandle = null
) -> void:
	pass


func cue_params_for(
	_cue_tag: StringName, _spec: GameplayEffectSpec,
	_effect_handle: GameplayEffectHandle = null, _binding: GameplayCueBinding = null
) -> GameplayCueParams:
	return null


func dispatch_events(_spec: GameplayEffectSpec) -> void:
	pass


func notify_received(_spec: GameplayEffectSpec) -> void:
	pass


func component_applied(_spec: GameplayEffectSpec, _active: ActiveGameplayEffect) -> void:
	pass


func component_executed(_spec: GameplayEffectSpec, _active: ActiveGameplayEffect) -> void:
	pass


func component_removed(_active: ActiveGameplayEffect) -> void:
	pass


func publish_added(_active: ActiveGameplayEffect) -> void:
	pass


func publish_removed(_active: ActiveGameplayEffect, _reason: ActiveGameplayEffect.RemovalReason) -> void:
	pass


func publish_executed(_spec: GameplayEffectSpec, _active: ActiveGameplayEffect) -> void:
	pass


func publish_refreshed(_active: ActiveGameplayEffect) -> void:
	pass


func submit_child(_spec: GameplayEffectSpec) -> void:
	pass


func publish_tag_change(_tag: StringName, _change: GameplayTagRuntime.Change, _count: int) -> void:
	pass


func attach_cues(_active: ActiveGameplayEffect) -> void:
	pass


func detach_cues(active: ActiveGameplayEffect) -> void:
	active.persistent_cue_handles.clear()
