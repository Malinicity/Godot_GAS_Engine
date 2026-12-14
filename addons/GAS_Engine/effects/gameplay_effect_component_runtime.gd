## Orchestrates a GameplayEffect's components through one application:
## validate, can_apply, prepare/discard, and the applied/executed/removed
## notifications.
##
## Split out of GameplayEffectRuntime the same way AbilityInstancingRuntime is
## split out of AbilityRuntime: a focused collaborator, composed into the
## parent rather than folded inside it. This is not a second effect runtime -
## it owns no active-effect registry of its own.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectComponentRuntime extends RefCounted

## The one RNG every random-dependent component (ChanceToApply) draws from.
## A test seeds this instance, through the same composition chain that
## reaches it, for a deterministic roll - never the engine's global random
## state, which no test can pin down.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func build_request(
	spec: GameplayEffectSpec, contexts: GameplayEffectComponentContextPort
) -> GameplayEffectComponentApplyRequest:
	return contexts.request_for(spec, rng)


#region Preflight
## Whether every component of `effect` is a legal definition.
func validate_all(effect: GameplayEffect) -> GameplayEffectComponentValidationResult:
	if effect == null:
		return GameplayEffectComponentValidationResult.ok()
	return validate_slots(effect, effect.components)


func validate_slots(effect: GameplayEffect, slots: Array[GameplayEffectComponent]) -> GameplayEffectComponentValidationResult:
	for component: GameplayEffectComponent in slots:
		if component == null:
			continue
		var result: GameplayEffectComponentValidationResult = component.validate_definition(effect)
		if not result.is_ok():
			return result
	return GameplayEffectComponentValidationResult.ok()


## The first denial among every component's can_apply(), in declared order,
## or an allowing decision when none deny.
func can_apply_all(request: GameplayEffectComponentApplyRequest) -> GameplayEffectComponentDecision:
	if request.spec == null or request.spec.effect_def == null:
		return GameplayEffectComponentDecision.allow()
	for component: GameplayEffectComponent in request.spec.lifetime_definition().component_slots():
		if component == null:
			continue
		var decision: GameplayEffectComponentDecision = component.can_apply(request)
		if not decision.is_allowed():
			return decision
	return GameplayEffectComponentDecision.allow()
#endregion


#region Preparation
## Prepare every component in declared order, appending one state per
## component to `states` (null for a component with nothing to prepare).
## Returns false on the first rejection, having already discarded everything
## prepared so far, in reverse order, and cleared `states` - the caller's
## cue to refuse the whole application before anything commits.
func prepare_all(
	request: GameplayEffectComponentApplyRequest, states: Array[GameplayEffectComponentState]
) -> bool:
	if request.spec == null or request.spec.effect_def == null:
		return true
	var session: PreparationSession = PreparationSession.new()
	session.request = request
	session.components = request.spec.lifetime_definition().component_slots()
	session.states = states
	return GameplayComponentPreparation.prepare(session)


class PreparationSession extends GameplayComponentPreparationPort:
	var request: GameplayEffectComponentApplyRequest = null
	var components: Array[GameplayEffectComponent] = []
	var states: Array[GameplayEffectComponentState] = []

	func count() -> int:
		return components.size()

	func prepare_at(index: int) -> bool:
		var component: GameplayEffectComponent = components[index]
		if component == null:
			states.append(null)
			return true
		var prepared: GameplayEffectComponentPreparationResult = component.prepare_application(request)
		if not prepared.is_ok():
			return false
		states.append(prepared.state)
		return true

	func discard_at(index: int) -> void:
		var component: GameplayEffectComponent = components[index]
		if component != null:
			component.discard_prepared(states[index])

	func prepared_count() -> int:
		return states.size()

	func clear_prepared() -> void:
		states.clear()


## Discard every state prepare_all() built for `spec`, in reverse order -
## used when something after preparation (a failed capture, a failed
## evaluation) refuses the whole application. Clears the spec's prepared
## states afterward, so a stale reference cannot leak into a later apply().
func discard_for(spec: GameplayEffectSpec) -> void:
	if spec == null or spec.effect_def == null:
		return
	var session: PreparationSession = PreparationSession.new()
	session.components = spec.lifetime_definition().component_slots()
	session.states = spec.prepared_component_states()
	GameplayComponentPreparation.discard(session)
	spec.set_prepared_component_states([])
#endregion


#region Notifications
func notify_applied(
	spec: GameplayEffectSpec, active_effect: ActiveGameplayEffect, contexts: GameplayEffectComponentContextPort
) -> void:
	_notify_runtime(spec, active_effect, contexts, func(c: GameplayEffectComponent, ctx: GameplayEffectComponentRuntimeContext) -> void: c.on_effect_applied(ctx))


func notify_executed(
	spec: GameplayEffectSpec, active_effect: ActiveGameplayEffect, contexts: GameplayEffectComponentContextPort
) -> void:
	_notify_runtime(spec, active_effect, contexts, func(c: GameplayEffectComponent, ctx: GameplayEffectComponentRuntimeContext) -> void: c.on_effect_executed(ctx))


func _notify_runtime(
	spec: GameplayEffectSpec,
	active_effect: ActiveGameplayEffect,
	contexts: GameplayEffectComponentContextPort,
	callback: Callable
) -> void:
	if spec == null or spec.effect_def == null:
		return
	var components: Array[GameplayEffectComponent] = spec.lifetime_definition().component_slots()
	var states: Array[GameplayEffectComponentState] = (
		active_effect.component_states if active_effect != null else []
	)
	for index: int in components.size():
		var component: GameplayEffectComponent = components[index]
		if component == null:
			continue
		var context: GameplayEffectComponentRuntimeContext = contexts.runtime_for(
			spec, active_effect, index, states[index] if index < states.size() else null
		)
		callback.call(component, context)


func notify_removed(
	spec: GameplayEffectSpec, active_effect: ActiveGameplayEffect, contexts: GameplayEffectComponentContextPort
) -> void:
	if spec == null or spec.effect_def == null:
		return
	var components: Array[GameplayEffectComponent] = spec.lifetime_definition().component_slots()
	var states: Array[GameplayEffectComponentState] = (
		active_effect.component_states if active_effect != null else []
	)
	for index: int in components.size():
		var component: GameplayEffectComponent = components[index]
		if component == null:
			continue
		var context: GameplayEffectComponentRemovalContext = contexts.removal_for(
			spec, active_effect, index, states[index] if index < states.size() else null
		)
		component.on_effect_removed(context)
#endregion
