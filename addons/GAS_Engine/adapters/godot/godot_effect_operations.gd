## Shared Godot effect evaluation and publication operations, with no coordinator reference.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectOperations extends GameplayEffectOperationsPort

var owner_asc: AbilitySystemComponent = null
var attributes: GameplayAttributeRuntime = null
var refusal_log: GameplayEffectRefusalLog = null
var cue_params: GameplayCueParamsRuntime = null
var _inhibition_ref: WeakRef = null
var live_magnitudes: GameplayLiveMagnitudeRegistry = null
var components: GameplayEffectComponentRuntime = null
var chain: GameplayEffectChainRuntime = null


func evaluate_spec(
	spec: GameplayEffectSpec, order: int, effect_handle: GameplayEffectHandle = null
) -> GameplayEffectEvaluationResult:
	var request: GameplayEffectEvaluator.Request = GameplayEffectEvaluator.Request.new()
	request.spec = spec
	request.attributes = attributes
	request.environment = GodotEffectEvaluation.new(spec.source_asc, owner_asc)
	request.application_order = order
	request.mode = GameplayEffectOperationsPort.mode_for(spec)
	request.effect_handle = effect_handle
	return GameplayEffectEvaluator.evaluate(request)


func report_refusal(evaluation: GameplayEffectEvaluationResult) -> void:
	refusal_log.record(GameplayEffectApplicationResult.failure(
		GameplayEffectApplicationResult.Status.EVALUATION_FAILED, null, evaluation.status, evaluation.error_attribute_name
	))
	GodotEffectPublication.refused(owner_asc, evaluation.status, evaluation.error_attribute_name)


func recompose_and_emit(source_spec: GameplayEffectSpec) -> void:
	GodotAttributePublication.recompose(attributes, owner_asc, source_spec)


func publish_attribute_changes(mutations: Array[AttributeMutationResult], source_spec: GameplayEffectSpec) -> void:
	GodotAttributePublication.publish_batch(owner_asc, mutations, source_spec)


func publish_tag_receipt(receipt: GameplayTagState.ChangeReceipt) -> void:
	if is_available():
		owner_asc.emit_tag_change(receipt.tag, int(receipt.change) as GameplayTagRuntime.Change, receipt.count_after, receipt.ancestors)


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


func publish_tag_removal(tag: StringName, change: GameplayTagState.Change, count: int) -> void:
	publish_tag_change(tag, int(change) as GameplayTagRuntime.Change, count)


func publish_attribute_mutation(mutation: AttributeMutationResult) -> void:
	GodotAttributePublication.publish(owner_asc, mutation, null)


func publish_purged_effect(row: GameplayEffectIndexedRow) -> void:
	var active: ActiveGameplayEffect = row as ActiveGameplayEffect
	if active == null:
		return
	var reference: Object = _inhibition_ref.get_ref() if _inhibition_ref != null else null
	var inhibition: GameplayEffectInhibitionRuntime = reference as GameplayEffectInhibitionRuntime
	if inhibition != null:
		inhibition.finalize_purged(active)
	component_removed(active)
	if chain != null:
		chain.fire_on_removal(active, ActiveGameplayEffect.RemovalReason.CLEANSE)
	GodotEffectPublication.removed(owner_asc, active, ActiveGameplayEffect.RemovalReason.CLEANSE)


func bind_inhibition(runtime: GameplayEffectInhibitionRuntime) -> void:
	_inhibition_ref = weakref(runtime) if runtime != null else null


func is_available() -> bool:
	return is_instance_valid(owner_asc)


func can_admit() -> bool:
	return is_available() and owner_asc.can_accept_gameplay()


func build_request(spec: GameplayEffectSpec) -> GameplayEffectComponentApplyRequest:
	return components.build_request(spec, GodotEffectComponentContexts.new(owner_asc)) if components != null else null


func capture_target(spec: GameplayEffectSpec) -> bool:
	return is_available() and spec.capture_target_attributes(owner_asc)


func component_applied(spec: GameplayEffectSpec, active: ActiveGameplayEffect) -> void:
	if components != null:
		components.notify_applied(spec, active, GodotEffectComponentContexts.new(owner_asc))


func component_executed(spec: GameplayEffectSpec, active: ActiveGameplayEffect) -> void:
	if components != null:
		components.notify_executed(spec, active, GodotEffectComponentContexts.new(owner_asc))


func component_removed(active: ActiveGameplayEffect) -> void:
	if components != null:
		components.notify_removed(active.spec, active, GodotEffectComponentContexts.new(owner_asc))


func publish_added(active: ActiveGameplayEffect) -> void:
	GodotEffectPublication.added(owner_asc, active)


func publish_removed(active: ActiveGameplayEffect, reason: ActiveGameplayEffect.RemovalReason) -> void:
	GodotEffectPublication.removed(owner_asc, active, reason)


func publish_executed(spec: GameplayEffectSpec, active: ActiveGameplayEffect) -> void:
	GodotEffectPublication.executed(owner_asc, spec, active)


func publish_stack_changed(handle: GameplayEffectHandle, before: int, after: int) -> void:
	GodotEffectPublication.stack_changed(owner_asc, handle, before, after)


func publish_refreshed(active: ActiveGameplayEffect) -> void:
	GodotEffectPublication.refreshed(owner_asc, active)


func publish_overflow(handle: GameplayEffectHandle) -> void:
	GodotEffectPublication.overflowed(owner_asc, handle)


func submit_child(spec: GameplayEffectSpec) -> void:
	if is_available():
		owner_asc.apply_effect_spec_result(spec)


func publish_tag_change(tag: StringName, change: GameplayTagRuntime.Change, count: int) -> void:
	if is_available():
		owner_asc.emit_tag_change(tag, change, count)


func publish_inhibition(handle: GameplayEffectHandle, inhibited: bool) -> void:
	GodotEffectPublication.inhibition_changed(owner_asc, handle, inhibited)


func publish_requirement_cycle(handle: GameplayEffectHandle) -> void:
	GodotEffectPublication.requirement_cycle_aborted(owner_asc, handle)


func attach_cues(active: ActiveGameplayEffect) -> void:
	if owner_asc == null:
		return
	for binding: GameplayCueBinding in active.lifetime_definition().persistent_cues():
		var params: GameplayCueParams = cue_params.params_for(
			binding.cue_tag, active.spec, active.handle, binding
		)
		active.persistent_cue_handles.append(owner_asc.activate_persistent_cue(params))


## Ends and pools every persistent cue this effect is currently running,
## whether from an inhibit or the effect's own removal - `_detach()` is the
## one place either reaches. Paired by index with the bindings that started
## them, which `_activate_persistent_cues` builds in the same order.
func detach_cues(active: ActiveGameplayEffect) -> void:
	if owner_asc != null:
		var bindings: Array[GameplayCueBinding] = active.lifetime_definition().persistent_cues()
		for i: int in active.persistent_cue_handles.size():
			var ending: GameplayCueBinding = bindings[i] if i < bindings.size() else null
			var tag: StringName = ending.cue_tag if ending != null else &""
			var params: GameplayCueParams = cue_params.params_for(
				tag, active.spec, active.handle, ending
			)
			owner_asc.deactivate_persistent_cue(active.persistent_cue_handles[i], params)
	active.persistent_cue_handles.clear()


## Applies the effect's PeriodInhibitionPolicy at the moment of reattaching.
## Ticks owed while inhibited were already skipped by GameplayEffectScheduler
## without running - this only handles the catch-up/reset on the way back.
##
## Both restarting policies say the same thing to the clock, so both ask
## ActiveGameplayEffect.restart_period_clock() rather than spelling it out.
## The stacking runtime spelled it out too, and spelled it wrong.
func dispose() -> void:
	if live_magnitudes != null:
		live_magnitudes.owner_asc = null
		live_magnitudes.attributes = null
	if cue_params != null:
		cue_params.owner_asc = null
		cue_params.attributes = null
		cue_params.tags = null
	owner_asc = null
	attributes = null
	refusal_log = null
	cue_params = null
	live_magnitudes = null
	_inhibition_ref = null
	components = null
	chain = null
