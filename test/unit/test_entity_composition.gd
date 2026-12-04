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

	func activate(handle: GameplayAbilityHandle) -> GameplayAbilityActivationResult:
		activations.append(handle)
		var result: GameplayAbilityActivationResult = GameplayAbilityActivationResult.new()
		result.status = GameplayAbilityActivationResult.Status.SUCCESS
		result.handle = handle
		result.activation_id = 7
		return result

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
	assert_same(asc.scheduler.effects, asc.effects)
	assert_same(asc.events.ability_runtime, asc.ability_runtime)
	var tags: GameplayTagRuntime = asc.tags
	asc.add_tag(&"State.First")
	asc.cleanup()
	assert_same(asc.tags, tags)
	assert_true(tags.active_tags().is_empty())
	asc.dispose()
	asc.dispose()
	assert_null(asc.scheduler.effects)
	assert_null(asc.effects.owner_asc)
	assert_null(asc.events.owner_asc)
	assert_null(asc.ability_runtime.instancing.ability_runtime)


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
	assert_null(asc.scheduler.effects)
	assert_null(asc.events.ability_runtime)
	assert_true(asc.get_active_effects().is_empty())
	var refused: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_self_event(&"Event.Closed")
	assert_eq(refused.status, GameplayAbilityCommandQueue.Status.CLOSED)
