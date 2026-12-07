## Regression coverage for the first hexagonal boundary and entity lifecycle.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const EffectFactory = preload("res://test/fixtures/test_effect_factory.gd")


class RecordingTarget extends GameplayCommandExecutionPort:
	var identity: int = 11
	var available: bool = true
	var activations: Array[GameplayAbilityHandle] = []
	var retirements: Array[GameplayCommandExecutionPort.Retirement] = []
	var event_tag: StringName = &""
	var magnitude: float = 0.0

	func entity_identity() -> int:
		return identity

	func is_available() -> bool:
		return available

	func activate(handle: GameplayAbilityHandle) -> GameplayAbilityActivationReceipt:
		activations.append(handle)
		return GameplayAbilityActivationReceipt.new(
			GameplayAbilityActivationReceipt.Status.SUCCESS, handle, 7
		)

	func retire(_handle: GameplayAbilityHandle, policy: GameplayCommandExecutionPort.Retirement) -> bool:
		retirements.append(policy)
		return true

	func send_self_event(tag: StringName, amount: float) -> bool:
		event_tag = tag
		magnitude = amount
		return true


func test_command_execution_accepts_a_port_without_a_scene_node() -> void:
	var queue: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
	var target: RecordingTarget = RecordingTarget.new()
	var handle: GameplayAbilityHandle = GameplayAbilityHandle.new()
	handle.owner_instance_id = target.identity
	handle.id = 1
	var activation: GameplayAbilityCommandQueue.Receipt = queue.enqueue_activate(handle)
	var removal: GameplayAbilityCommandQueue.Receipt = queue.enqueue_remove(
		handle, AbilityRuntime.AbilityRemovalPolicy.AFTER_ACTIVE_END
	)
	var event: GameplayAbilityCommandQueue.Receipt = queue.enqueue_self_event(&"Event.Port", 4.0)
	assert_eq(queue.flush_to(target), 3)
	assert_eq(activation.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(activation.activation_id, 7)
	assert_true(target.activations[0].same_as(handle))
	assert_eq(removal.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(target.retirements[0], GameplayCommandExecutionPort.Retirement.AFTER_ACTIVE_END)
	assert_eq(event.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(target.event_tag, &"Event.Port")
	assert_eq(target.magnitude, 4.0)
	var other: RecordingTarget = RecordingTarget.new()
	other.identity = 12
	queue.enqueue_activate(handle)
	assert_eq(queue.flush_to(other), 0)
	assert_eq(queue.pending_count(), 1)
	queue.close()


func test_domain_tags_own_counts_and_never_expose_mutable_membership() -> void:
	var state: GameplayTagState = GameplayTagState.new()
	assert_eq(state.add(&"State.Rooted"), GameplayTagState.Change.ADDED)
	assert_eq(state.add(&"State.Rooted"), GameplayTagState.Change.INCREMENTED)
	assert_eq(state.add(&"State.Stunned"), GameplayTagState.Change.ADDED)
	assert_eq(state.count(&"State"), 3)
	assert_eq(state.count_exact(&"State"), 0)
	var snapshot: Array[StringName] = state.active_tags()
	snapshot.clear()
	assert_eq(state.count(&"State"), 3)
	assert_eq(state.remove(&"State.Rooted"), GameplayTagState.Change.DECREMENTED)
	assert_eq(state.clear(&"State.Rooted"), GameplayTagState.Change.REMOVED)
	assert_false(state.has(&"State.Root"))
	assert_true(state.has(&"State"))
	state.clear_all()
	assert_true(state.active_tags().is_empty())


func test_composition_has_stable_entity_local_runtime_identity() -> void:
	var first: ASCFixture = Fixture.create("First")
	var second: ASCFixture = Fixture.create("Second")
	add_child_autofree(first.owner)
	add_child_autofree(second.owner)
	var asc: AbilitySystemComponent = first.asc
	assert_ne(asc.ability_runtime, second.asc.ability_runtime)
	assert_ne(asc.tags, second.asc.tags)
	assert_ne(asc.command_queue, second.asc.command_queue)
	assert_same(asc.effects.attributes, asc.attributes)
	assert_same(asc.effects.tags, asc.tags)
	assert_same(asc.scheduler.membership, asc.effects.membership)
	assert_same(asc.scheduler.commands, asc.effects.inhibition.commands)
	assert_same(asc.ability_runtime.active_effect_membership, asc.effects.membership)
	var delivery: GodotGameplayEventDelivery = asc.events.delivery
	assert_true(delivery.is_available())
	assert_ne(delivery, second.asc.events.delivery)
	var tags: GameplayTagRuntime = asc.tags
	asc.add_tag(&"State.First")
	asc.cleanup()
	assert_same(asc.tags, tags)
	assert_true(tags.active_tags().is_empty())
	asc.dispose()
	asc.dispose()
	assert_null(asc.scheduler.membership)
	assert_null(asc.scheduler.commands)
	assert_false(asc.effects.operations.is_available())
	assert_false(asc.effects.inhibition.operations.is_available())
	assert_null(asc.events.delivery)
	assert_false(delivery.is_available())
	assert_null(asc.ability_runtime.instancing.registry)
	assert_null(asc.ability_runtime.lifecycle.registry)
	assert_null(asc.effects.inhibition.commands)
	assert_null(asc.effects.stacking.commands)


func test_terminal_request_from_reset_callback_finishes_after_reset() -> void:
	var fixture: ASCFixture = Fixture.create("Reentrant")
	add_child_autofree(fixture.owner)
	var asc: AbilitySystemComponent = fixture.asc
	var effect: GameplayEffect = EffectFactory.infinite([
		EffectFactory.add(TestAttributeSet.ATTACK, 3.0)
	])
	var active: ActiveGameplayEffect = EffectFactory.apply(asc, effect)
	assert_not_null(active)
	asc.active_effect_removed.connect(func(_removed: ActiveGameplayEffect) -> void: asc.dispose())
	asc.cleanup()
	assert_null(asc.scheduler.membership)
	assert_null(asc.scheduler.commands)
	assert_null(asc.events.delivery)
	assert_true(asc.get_active_effects().is_empty())
	var refused: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_self_event(&"Event.Closed")
	assert_eq(refused.status, GameplayAbilityCommandQueue.Status.CLOSED)


class RecordingEventDelivery extends GameplayEventDispatchPort:
	var available: bool = true
	var close_on_publish: bool = false
	var steps: Array[StringName] = []
	var activated: Array[int] = []
	var event: GameplayEventData = null
	var specs: Array[GameplayAbilitySpec] = []

	func is_available() -> bool:
		return available

	func event_tag() -> StringName:
		return event.event_tag

	func capture_missing_tags() -> void:
		steps.append(&"capture")
		event.instigator_tags = [&"Actor.Probe"]

	func deliver_waiting_tasks() -> void:
		steps.append(&"tasks")

	func listeners() -> Array[GameplayAbilityHandle]:
		var found: Array[GameplayAbilityHandle] = []
		for spec: GameplayAbilitySpec in GodotGameplayEventDelivery.eligible_listeners(event.event_tag, specs):
			found.append(spec.handle)
		return found

	func publish() -> void:
		steps.append(&"publish")
		if close_on_publish:
			available = false

	func accepts(handle: GameplayAbilityHandle) -> bool:
		steps.append(&"accept")
		return handle.id != 2

	func activate(handle: GameplayAbilityHandle) -> void:
		steps.append(&"activate")
		activated.append(handle.id)


static func _event_listener(id: int, tag: StringName) -> GameplayAbilitySpec:
	var spec: GameplayAbilitySpec = GameplayAbilitySpec.new()
	spec.definition = GameplayAbilityDefinitionSnapshot.new()
	spec.definition.activation_policy = GameplayAbility.ActivationPolicy.ON_GAMEPLAY_EVENT
	spec.definition.gameplay_event_triggers = [GameplayAbilityEventTrigger.for_tag(tag)]
	spec.handle = GameplayAbilityHandle.new()
	spec.handle.owner_instance_id = 1
	spec.handle.id = id
	return spec


func test_event_dispatch_uses_a_typed_port_in_publication_order() -> void:
	var delivery: RecordingEventDelivery = RecordingEventDelivery.new()
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = &"Event.Hit.Critical"
	var specs: Array[GameplayAbilitySpec] = [
		_event_listener(1, &"Event.Hit"),
		_event_listener(2, &"Event.Hit.Critical"),
		_event_listener(3, &"Event.Heal"),
	]
	delivery.event = event
	delivery.specs.assign(specs)
	GameplayEventDispatcher.dispatch(delivery)
	assert_eq(delivery.steps, [&"capture", &"tasks", &"publish", &"accept", &"activate", &"accept"] as Array[StringName])
	assert_eq(delivery.activated, [1] as Array[int])
	assert_eq(event.instigator_tags, [&"Actor.Probe"] as Array[StringName])


func test_event_dispatch_stops_if_the_port_is_retired_by_publication() -> void:
	var delivery: RecordingEventDelivery = RecordingEventDelivery.new()
	delivery.close_on_publish = true
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = &"Event.Close"
	delivery.event = event
	delivery.specs.append(_event_listener(1, event.event_tag))
	GameplayEventDispatcher.dispatch(delivery)
	assert_eq(delivery.steps, [&"capture", &"tasks", &"publish"] as Array[StringName])
	assert_true(delivery.activated.is_empty())


func test_legacy_tag_mutations_share_the_canonical_enum_values() -> void:
	var runtime: GameplayTagRuntime = GameplayTagRuntime.new()
	var tag: StringName = &"State.EnumContract"
	assert_eq(runtime.remove(tag), GameplayTagRuntime.Change.NONE)
	assert_eq(runtime.add(tag), GameplayTagState.Change.ADDED)
	assert_eq(runtime.add(tag), GameplayTagState.Change.INCREMENTED)
	assert_eq(runtime.remove(tag), GameplayTagState.Change.DECREMENTED)
	assert_eq(runtime.clear(tag), GameplayTagState.Change.REMOVED)
	assert_eq(runtime.count_exact(tag), 0)


func test_grant_registry_owns_identity_order_and_terminal_state() -> void:
	var registry: GameplayAbilityGrantRegistry = GameplayAbilityGrantRegistry.new()
	registry.bind_owner(71)
	var first: GameplayAbilitySpec = GameplayAbilitySpec.new()
	first.handle = registry.issue_handle()
	var second: GameplayAbilitySpec = GameplayAbilitySpec.new()
	second.handle = registry.issue_handle()
	assert_true(registry.register(first))
	assert_true(registry.register(second))
	assert_false(registry.register(first))
	var ordered: Array[GameplayAbilityGrantState] = registry.snapshot()
	assert_eq(ordered.size(), 2)
	if ordered.size() != 2:
		return
	assert_same(ordered[0], first)
	assert_same(ordered[1], second)
	var foreign: GameplayAbilityHandle = GameplayAbilityHandle.new()
	foreign.owner_instance_id = 72
	foreign.id = first.handle.id
	assert_null(registry.resolve(foreign))
	var copy: Array[GameplayAbilityGrantState] = registry.snapshot()
	copy.clear()
	assert_same(registry.resolve(first.handle), first)
	registry.forget(first)
	assert_null(registry.resolve(first.handle))
	registry.clear()
	assert_gt(registry.issue_handle().id, second.handle.id)
	registry.close()
	registry.bind_owner(72)
	assert_false(registry.issue_handle().is_valid())
	assert_true(registry.snapshot().is_empty())


func test_query_collaborators_do_not_keep_their_coordinator_alive() -> void:
	var runtime: AbilityRuntime = AbilityRuntime.new()
	var reader: AbilityQueryRuntime = runtime.queries
	var semantics: AbilityTagSemanticsRuntime = runtime.tag_semantics
	var cooldown: AbilityCooldownRuntime = runtime.cooldowns
	reader.registry = runtime.grants
	semantics.registry = runtime.grants
	var watched: WeakRef = weakref(runtime)
	runtime = null
	assert_true(watched.get_ref() == null, "read collaborators do not own the coordinator")
	assert_same(reader.registry, semantics.registry)
	assert_not_null(cooldown)
	assert_null(reader.spec_for_input(0))


class RecordingChainDelivery extends GameplayNativeChainDelivery:
	var submitted: Array[GameplayEffectSpec] = []
	var available: bool = true

	func is_available() -> bool:
		return available

	func submit(spec: GameplayEffectSpec) -> void:
		submitted.append(spec)
		available = false


func test_effect_chain_uses_port_and_stops_after_retirement() -> void:
	var delivery: RecordingChainDelivery = RecordingChainDelivery.new()
	var chain: GameplayEffectChainRuntime = GameplayEffectChainRuntime.new()
	chain.delivery = delivery
	var modifiers: Array[GameplayEffectModifier] = []
	var child_effect: GameplayEffect = EffectFactory.infinite(modifiers)
	var conditional: GameplayEffectConditionalEffect = EffectFactory.conditional_effect(child_effect)
	var conditionals: Array[GameplayEffectConditionalEffect] = [conditional, conditional]
	var parent_effect: GameplayEffect = EffectFactory.with_additional_effects(
		EffectFactory.infinite(modifiers), conditionals
	)
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(parent_effect, null, 2.0)
	spec.chain_depth = 3
	spec.source_tags_snapshot = [&"Caster.Probe"]
	chain.fire_on_application(spec)
	assert_eq(delivery.submitted.size(), 1)
	if delivery.submitted.size() != 1:
		return
	assert_eq(delivery.submitted[0].chain_depth, 4)
	assert_eq(delivery.submitted[0].level, 2.0)
	assert_same(delivery.submitted[0].effect_def, child_effect)
	assert_eq(delivery.submitted[0].source_tags_snapshot, spec.source_tags_snapshot)


func test_remaining_collaborators_do_not_retain_coordinators() -> void:
	var abilities: AbilityRuntime = AbilityRuntime.new()
	var effects: GameplayEffectRuntime = GameplayEffectRuntime.new()
	var instancing: GameplayAbilityInstancingPort = abilities.instancing
	var lifecycle: AbilityLifecycleRuntime = abilities.lifecycle
	var policies: AbilityActivationPolicyRuntime = abilities.policies
	var inhibition: GameplayEffectInhibitionRuntime = effects.inhibition
	var stacking: GameplayEffectStackingRuntime = effects.stacking
	instancing.registry = abilities.grants
	lifecycle.registry = abilities.grants
	lifecycle.instancing = instancing
	lifecycle.gate = abilities.gate
	policies.lifecycle = lifecycle
	policies.registry = abilities.grants
	inhibition.membership = effects.membership
	stacking.membership = effects.membership
	stacking.operations = effects.operations
	var ability_ref: WeakRef = weakref(abilities)
	var effect_ref: WeakRef = weakref(effects)
	abilities = null
	effects = null
	assert_true(ability_ref.get_ref() == null, "ability coordinator was released")
	assert_true(effect_ref.get_ref() == null, "effect coordinator was released")
	assert_same(policies.lifecycle, lifecycle)
	assert_same(inhibition.membership, stacking.membership)


func test_active_membership_preserves_order_and_index_on_restore() -> void:
	var registry: GameplayEffectActiveRegistry = GameplayEffectActiveRegistry.new()
	var modifiers: Array[GameplayEffectModifier] = []
	var definition: GameplayEffect = EffectFactory.infinite(modifiers)
	var first: ActiveGameplayEffect = ActiveGameplayEffect.new(GameplayEffectSpec.new(definition), 1)
	var second: ActiveGameplayEffect = ActiveGameplayEffect.new(GameplayEffectSpec.new(definition), 2)
	registry.append(first)
	registry.append(second)
	assert_eq(registry.index.filed_count(), 2)
	var position: int = registry.extract(first)
	assert_eq(position, 0)
	assert_false(registry.contains(first))
	assert_eq(registry.index.filed_count(), 1)
	registry.restore(first, position)
	assert_true(registry.contains(first))
	assert_eq(registry.index.filed_count(), 2)
	var ordered: Array[ActiveGameplayEffect] = registry.snapshot()
	assert_eq(ordered.size(), 2)
	if ordered.size() == 2:
		assert_same(ordered[0], first)
		assert_same(ordered[1], second)
	registry.clear()
	assert_eq(registry.index.filed_count(), 0)
	assert_eq(registry.size(), 0)


func test_effect_publication_preserves_committed_membership_and_removal_receipts() -> void:
	var fixture: ASCFixture = Fixture.create("Publication")
	add_child_autofree(fixture.owner)
	var asc: AbilitySystemComponent = fixture.asc
	asc.set_process(false)
	var observations: Array[String] = []
	var removal_tags: Array[int] = []
	var effect: GameplayEffect = EffectFactory.granting(EffectFactory.infinite([]), [&"State.Publication"])
	asc.active_effect_added.connect(func(row: ActiveGameplayEffect) -> void:
		observations.append("registered" if asc.effects.contains_active(row) else "missing")
	)
	asc.active_effect_removed.connect(func(row: ActiveGameplayEffect) -> void:
		observations.append("still_registered" if asc.effects.contains_active(row) else "removed")
	)
	asc.gameplay_effect_removal_finished.connect(
		func(row: ActiveGameplayEffect, reason: ActiveGameplayEffect.RemovalReason) -> void:
			observations.append("finished" if reason == ActiveGameplayEffect.RemovalReason.EXPLICIT else "wrong_reason")
			removal_tags.append(row.granted_tags.size())
	)
	var active: ActiveGameplayEffect = EffectFactory.apply(asc, effect)
	assert_not_null(active)
	if active == null:
		return
	asc.remove_active_effect(active)
	assert_eq(observations, ["registered", "removed", "finished"] as Array[String])
	assert_eq(removal_tags, [1] as Array[int])
	assert_true(active.granted_tags.is_empty())
