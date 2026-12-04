## Builds component contexts without reaching a scene entity. The adapter binds native compatibility fields.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectComponentContextPort extends RefCounted


func request_for(
	spec: GameplayEffectSpec, rng: RandomNumberGenerator
) -> GameplayEffectComponentApplyRequest:
	var request: GameplayEffectComponentApplyRequest = GameplayEffectComponentApplyRequest.new()
	request.spec = spec
	request.rng = rng
	bind_request(request)
	return request


func runtime_for(
	spec: GameplayEffectSpec, active: ActiveGameplayEffect, index: int, state: GameplayEffectComponentState
) -> GameplayEffectComponentRuntimeContext:
	var context: GameplayEffectComponentRuntimeContext = GameplayEffectComponentRuntimeContext.new()
	_configure(context, spec, active, index, state)
	return context


func removal_for(
	spec: GameplayEffectSpec, active: ActiveGameplayEffect, index: int, state: GameplayEffectComponentState
) -> GameplayEffectComponentRemovalContext:
	var context: GameplayEffectComponentRemovalContext = GameplayEffectComponentRemovalContext.new()
	_configure(context, spec, active, index, state)
	return context


func _configure(
	context: GameplayEffectComponentContext, spec: GameplayEffectSpec, active: ActiveGameplayEffect,
	index: int, state: GameplayEffectComponentState
) -> void:
	context.spec = spec
	context.active_effect = active
	context.component_index = index
	context.component_state = state
	bind_context(context)


func bind_request(_request: GameplayEffectComponentApplyRequest) -> void:
	pass


func bind_context(_context: GameplayEffectComponentContext) -> void:
	pass
