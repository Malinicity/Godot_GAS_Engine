## Fires GameplayEffectAdditionalEffectsComponent's declared chains: other
## effects applied to the same target after a parent's own application
## commits, or after its removal, gated by whichever target/source queries
## are configured.
##
## Composed into GameplayEffectRuntime, same pattern as
## GameplayEffectStackingRuntime/GameplayEffectInhibitionRuntime. A child's
## own chain_depth (Task 12) is what actually stops a cycle - this runtime
## never counts or tracks depth itself.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectChainRuntime extends RefCounted

var delivery: GameplayNativeChainDelivery = null


## Called once a fresh application, or a stack reapplication, has committed.
func fire_on_application(spec: GameplayEffectSpec) -> void:
	var component: GameplayEffectAdditionalEffectsComponent = spec.lifetime_definition().additional_effects()
	if component == null:
		return
	_apply_matching(component.on_application, spec)


## Called after `active` has been detached and dropped from the registry,
## before the final removal signal - `reason` decides which arrays fire.
## ASC_CLEANUP and GRANT_FINALIZATION_FAILED fire nothing: neither is a
## gameplay-caused removal.
func fire_on_removal(active: ActiveGameplayEffect, reason: ActiveGameplayEffect.RemovalReason) -> void:
	var phase: GameplayEffectChainUseCase.RemovalPhase = GameplayEffectChainUseCase.removal_phase(
		int(reason) as GameplayEffectRemovalReason.Code
	)
	if phase == GameplayEffectChainUseCase.RemovalPhase.NONE or delivery == null:
		return
	var epoch: int = delivery.generation()
	var component: GameplayEffectAdditionalEffectsComponent = active.lifetime_definition().additional_effects()
	if component == null:
		return
	if phase == GameplayEffectChainUseCase.RemovalPhase.NATURAL:
		_apply_matching(component.on_natural_expiration, active.spec)
	else:
		_apply_matching(component.on_premature_removal, active.spec)
	if delivery != null and delivery.accepts_generation(epoch):
		_apply_matching(component.on_any_removal, active.spec)


## Apply what an execution decided to apply as well, once its numbers landed.
##
## An authored chain is decided before the effect is evaluated, which is exactly
## when a calculation's numbers do not exist yet - so "burn them if that hit
## took more than half their health" cannot be authored, only computed.
##
## Through the same child-building an authored chain uses: same derived context,
## same instigator, same depth increment. An execution therefore cannot spawn a
## child that escapes the recursion limit an authored one is held to.
func fire_from_execution(
	evaluation: GameplayEffectEvaluationResult, parent_spec: GameplayEffectSpec
) -> void:
	if evaluation.execution_output == null:
		return
	var session: ChainSession = ChainSession.new()
	session.bridge = self
	session.epoch = delivery.generation() if delivery != null else -1
	session.parent = parent_spec
	session.children = evaluation.execution_output.conditional_effects
	session.from_execution = true
	GameplayEffectChainUseCase.run(session)


func _apply_matching(conditionals: Array[GameplayEffectConditionalEffect], parent_spec: GameplayEffectSpec) -> void:
	var session: ChainSession = ChainSession.new()
	session.bridge = self
	session.epoch = delivery.generation() if delivery != null else -1
	session.parent = parent_spec
	session.conditionals = conditionals
	GameplayEffectChainUseCase.run(session)


## Each invocation has its own native context; nested applications cannot
## overwrite a parent's candidates. Availability is read through the bridge
## on every iteration, including disposal during a child callback.
class ChainSession extends GameplayEffectChainPort:
	var bridge: GameplayEffectChainRuntime = null
	var parent: GameplayEffectSpec = null
	var conditionals: Array[GameplayEffectConditionalEffect] = []
	var children: Array[GameplayEffect] = []
	var from_execution: bool = false
	var epoch: int = -1

	func is_available() -> bool:
		return bridge != null and bridge.delivery != null and bridge.delivery.accepts_generation(epoch)

	func count() -> int:
		return children.size() if from_execution else conditionals.size()

	func admits(index: int) -> bool:
		if index < 0 or index >= count():
			return false
		if from_execution:
			return children[index] != null
		var conditional: GameplayEffectConditionalEffect = conditionals[index]
		return conditional != null and conditional.effect != null and bridge._matches(conditional, parent)

	func submit(index: int) -> void:
		if not is_available() or index < 0 or index >= count():
			return
		var child: GameplayEffect = children[index] if from_execution else conditionals[index].effect
		if child != null:
			var materialized: GameplayEffectSpec = bridge._build_child(child, parent)
			if is_available():
				bridge.delivery.submit(materialized)


## Every query configured on `conditional` must match: target_query against
## this runtime's own target tags, source_query against the parent
## application's own source ASC.
func _matches(conditional: GameplayEffectConditionalEffect, parent_spec: GameplayEffectSpec) -> bool:
	if conditional.target_query != null and not conditional.target_query.is_empty():
		if not delivery.target_matches(conditional.target_query):
			return false
	if conditional.source_query != null and not conditional.source_query.is_empty():
		if delivery == null or not delivery.is_available() or not delivery.source_matches(parent_spec, conditional.source_query):
			return false
	return true


## Carries instigator, causer, ability handle, source object and context
## payloads forward via GameplayEffectContext.derive_child_context() - the
## target is whatever this application copy resolves for itself when
## applied, never the parent's own target_data payload.
func _build_child(child_effect: GameplayEffect, parent_spec: GameplayEffectSpec) -> GameplayEffectSpec:
	var context: GameplayEffectContext = GameplayEffectContext.derive_child_context(parent_spec.context)
	var child: GameplayEffectSpec = GameplayEffectSpec.new(child_effect, context, parent_spec.level)
	child.source_asc = parent_spec.source_asc
	child.source_tags_snapshot = parent_spec.source_tags_snapshot.duplicate()
	child.chain_depth = parent_spec.chain_depth + 1
	return child
