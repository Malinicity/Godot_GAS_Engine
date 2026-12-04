## Regression coverage for typed, unbound adapters and independent local registration tokens.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


func test_native_registration_tokens_are_independent_and_not_reused() -> void:
	var bindings: GodotNetEntityBindings = GodotNetEntityBindings.new()
	var first: AbilitySystemComponent = autofree(AbilitySystemComponent.new())
	var second: AbilitySystemComponent = autofree(AbilitySystemComponent.new())
	var original: int = bindings.propose_token(first)
	bindings.bind(1, first, original)
	assert_gt(original, 0)
	assert_eq(bindings.propose_token(first), original)
	assert_same(bindings.resolve(1), first)
	bindings.forget(1)
	assert_eq(bindings.existing_token(first), 0)
	assert_null(bindings.resolve(1))
	var next: int = bindings.propose_token(second)
	assert_gt(next, original)
	bindings.bind(1, second, next)
	assert_same(bindings.resolve(1), second)
	assert_eq(bindings.count(), 1)
	bindings.clear()
	assert_eq(bindings.count(), 0)


func test_unbound_replication_reads_return_typed_empty_arrays() -> void:
	var native: GameplayReplicationEntityPort = GodotReplicationEntity.new(null)
	var plain: GameplayReplicationEntityPort = GameplayReplicationEntityPort.new()
	for reader: GameplayReplicationEntityPort in [native, plain]:
		assert_false(reader.is_available())
		var names: Array[StringName] = reader.attribute_names()
		var tags: Array[StringName] = reader.tag_names()
		var grants: Array[GameplayNetGrantReading] = reader.grants()
		var effects: Array[GameplayNetEffectState] = reader.effect_readings()
		var cues: Array[StringName] = reader.cue_tags()
		assert_true(names.is_empty() and names.is_typed())
		assert_true(tags.is_empty() and tags.is_typed())
		assert_true(grants.is_empty() and grants.is_typed())
		assert_true(effects.is_empty() and effects.is_typed())
		assert_true(cues.is_empty() and cues.is_typed())


func test_context_factory_keeps_callback_type_and_index_distinct() -> void:
	var factory: GameplayEffectComponentContextPort = GameplayEffectComponentContextPort.new()
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(null)
	var context: GameplayEffectComponentRuntimeContext = factory.runtime_for(spec, null, 2, null)
	var removed: GameplayEffectComponentRemovalContext = factory.removal_for(spec, null, 3, null)
	assert_same(context.spec, spec)
	assert_same(removed.spec, spec)
	assert_eq(context.component_index, 2)
	assert_eq(removed.component_index, 3)
	assert_false(context.target_access().is_available())
	assert_false(removed.target_access().is_available())


class CaptureOnlyReader extends GameplayAttributeReadPort:
	func is_available() -> bool:
		return true

	func read_attribute(
		_reference: GameplayAttributeRef, _reading: GameplayAttributeCaptureDefinition.Value
	) -> AttributeCaptureResult:
		var result: AttributeCaptureResult = AttributeCaptureResult.new()
		result.value = 7.0
		return result


func test_capture_ledger_only_requires_attribute_capability() -> void:
	var ledger: GameplayCaptureLedger = GameplayCaptureLedger.new()
	var reader: CaptureOnlyReader = CaptureOnlyReader.new()
	var definition: GameplayAttributeCaptureDefinition = GameplayAttributeCaptureDefinition.new()
	definition.attribute_name = &"Mana"
	assert_true(ledger.register(definition))
	assert_true(ledger.snapshot(GameplayAttributeCaptureDefinition.Actor.SOURCE, reader))
	assert_eq(ledger.resolve(definition, null).value, 7.0)


func test_network_policy_ordinals_and_authority() -> void:
	assert_eq(int(GameplayAbility.NetExecutionPolicy.LOCAL_ONLY), 0)
	assert_eq(int(GameplayAbility.NetExecutionPolicy.LOCAL_PREDICTED), 1)
	assert_eq(int(GameplayAbility.NetExecutionPolicy.SERVER_INITIATED), 2)
	assert_eq(int(GameplayAbility.NetExecutionPolicy.SERVER_ONLY), 3)
	assert_eq(int(GameplayAbility.NetSecurityPolicy.SERVER_ONLY), 3)
	assert_eq(GameplayNetworkRules.start_for(false, GameplayNetworkRules.Execution.SERVER_ONLY), GameplayNetworkRules.Start.REFUSED)
	assert_eq(GameplayNetworkRules.start_for(true, GameplayNetworkRules.Execution.SERVER_ONLY), GameplayNetworkRules.Start.RUN_NOW)
	assert_false(GameplayNetworkRules.accepts_remote_end(GameplayNetworkRules.Security.SERVER_ONLY_TERMINATION, true))
	assert_true(GameplayNetworkRules.accepts_remote_end(GameplayNetworkRules.Security.SERVER_ONLY_EXECUTION, true))


func test_remote_input_projection_refuses_ambiguity_and_copies_handle() -> void:
	var handle: GameplayAbilityHandle = GameplayAbilityHandle.new()
	handle.owner_instance_id = 5
	handle.id = 7
	var first: GameplayRemoteInputGrant = GameplayRemoteInputGrant.new(
		handle, 2, GameplayNetworkRules.Security.CLIENT_OR_SERVER, true, true
	)
	var second: GameplayRemoteInputGrant = GameplayRemoteInputGrant.new(
		handle, 2, GameplayNetworkRules.Security.SERVER_ONLY, false, false
	)
	var candidates: Array[GameplayRemoteInputGrant] = [first, second]
	assert_null(GameplayRemoteInputGrant.unique_for_slot(candidates, 2))
	candidates.pop_back()
	assert_same(GameplayRemoteInputGrant.unique_for_slot(candidates, 2), first)
	assert_null(GameplayRemoteInputGrant.unique_for_slot(candidates, -1))
	assert_true(first.permits(true))
	assert_true(first.permits(false))
	assert_false(second.permits(true))
	handle.id = 99
	assert_eq(first.handle().id, 7)
	var returned: GameplayAbilityHandle = first.handle()
	returned.id = 88
	assert_eq(first.handle().id, 7)


func test_tag_logic_and_grammar_without_authored_resources() -> void:
	var empty: Array[bool] = []
	assert_true(GameplayTagLogic.combine(GameplayTagLogic.Operator.ALL, empty))
	assert_false(GameplayTagLogic.combine(GameplayTagLogic.Operator.ANY, empty))
	assert_true(GameplayTagLogic.combine(GameplayTagLogic.Operator.NONE, empty))
	assert_true(GameplayTagGrammar.is_valid("State.Stunned"))
	assert_false(GameplayTagGrammar.is_valid("state.Stunned"))
	assert_false(GameplayTagGrammar.is_valid("State..Stunned"))
	assert_eq(GameplayTagRegistry.TAG_PATTERN, GameplayTagGrammar.PATTERN)


class ReplicaProjection extends GameplayReplicationEntityPort:
	var effect_reads: int = 0
	var effect: GameplayNetEffectState = GameplayNetEffectState.of(9, 12)

	func is_available() -> bool:
		return true

	func grants() -> Array[GameplayNetGrantReading]:
		var found: Array[GameplayNetGrantReading] = [
			GameplayNetGrantReading.new(7, true), GameplayNetGrantReading.new(8, false)
		]
		return found

	func cue_tags() -> Array[StringName]:
		var found: Array[StringName] = [&"Cue.Probe"]
		return found

	func effect_readings() -> Array[GameplayNetEffectState]:
		effect_reads += 1
		var found: Array[GameplayNetEffectState] = [effect]
		return found


func test_replication_projection_does_not_read_private_effects_for_other_peers() -> void:
	var projection: ReplicaProjection = ReplicaProjection.new()
	var other: GameplayNetState = GameplayReplicationUseCase.snapshot_from(
		projection, GameplayReplicationUseCase.Mode.MIXED, false
	)
	assert_eq(projection.effect_reads, 0)
	assert_eq(other.abilities, [7, 8] as Array[int])
	assert_true(other.running_abilities.is_empty())
	assert_true(other.effects.is_empty())
	assert_eq(other.cues, [&"Cue.Probe"] as Array[StringName])
	var owner: GameplayNetState = GameplayReplicationUseCase.snapshot_from(
		projection, GameplayReplicationUseCase.Mode.MIXED, true
	)
	assert_eq(projection.effect_reads, 1)
	assert_eq(owner.running_abilities, [7] as Array[int])
	assert_eq(owner.effects.size(), 1)
	projection.effect.stack_count = 10
	assert_eq(owner.effects[0].stack_count, 1)
	var minimal: GameplayNetState = GameplayReplicationUseCase.snapshot_from(
		projection, GameplayReplicationUseCase.Mode.MINIMAL, true
	)
	assert_true(minimal.effects.is_empty())
	assert_eq(projection.effect_reads, 1)


func test_animation_claim_values_do_not_need_native_surface() -> void:
	var receipt: GameplayAnimationClaim = GameplayAnimationClaim.new(41, 7, 2, &"Cast")
	assert_eq(receipt.surface_identity(), 41)
	assert_true(receipt.matches(7, 2, &"Cast"))
	assert_false(receipt.matches(7, 3, &"Cast"))
	assert_false(receipt.matches(8, 2, &"Cast"))
	assert_false(receipt.matches(7, 2, &"Other"))
