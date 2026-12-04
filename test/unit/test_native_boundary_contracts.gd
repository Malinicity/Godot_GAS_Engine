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
		var grants: Array[GameplayAbilitySpec] = reader.grants()
		var effects: Array[ActiveGameplayEffect] = reader.active_effects()
		assert_true(names.is_empty() and names.is_typed())
		assert_true(tags.is_empty() and tags.is_typed())
		assert_true(grants.is_empty() and grants.is_typed())
		assert_true(effects.is_empty() and effects.is_typed())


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
