## Regression coverage for the two source adapters and queued application port.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const ActorScript = preload("res://test/fixtures/probe_ability.gd")
const ExecutionScript = preload("res://test/fixtures/code_execution_ability.gd")
const RemoteScript = preload("res://test/fixtures/code_remote_ability.gd")
const ACTION: StringName = &"test_code_cast"

var fixture: ASCFixture = null
var asc: AbilitySystemComponent = null


func before_each() -> void:
	fixture = Fixture.create("CodeAuthoring")
	add_child_autofree(fixture.owner)
	asc = fixture.asc
	asc.set_process(false)


func after_each() -> void:
	asc.cleanup()
	await wait_process_frames(2)
	asc = null
	fixture = null


func test_script_grant_uses_the_normal_registry_and_frozen_definition() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	assert_true(handle.is_valid())
	var spec: GameplayAbilitySpec = asc.get_ability_spec(handle)
	assert_not_null(spec)
	assert_null(spec.definition.ability_scene)
	assert_eq(spec.definition.ability_script, ActorScript)
	assert_eq(asc.ability_runtime.queries.spec_for_script(ActorScript), spec)
	var result: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
	assert_true(result.is_ok())
	assert_eq(result.instance, spec.per_actor_instance)
	assert_false(result.instance.is_active)


func test_code_per_execution_creates_distinct_instances_without_a_scene() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ExecutionScript)
	assert_true(handle.is_valid())
	var spec: GameplayAbilitySpec = asc.get_ability_spec(handle)
	assert_null(spec.per_actor_instance)
	var first: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
	var second: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
	assert_true(first.is_ok())
	assert_true(second.is_ok())
	assert_ne(first.instance, second.instance)
	assert_eq(spec.active_count, 0)
	assert_true(spec.active_instances.is_empty())


func test_unsupported_sources_are_refused_without_registering_a_grant() -> void:
	assert_false(asc.give_ability_script(null).is_valid())
	assert_false(asc.give_ability_script(Fixture).is_valid())
	assert_true(asc.get_ability_specs().is_empty())


func test_binding_exists_before_grant_observers_are_called() -> void:
	var options: GameplayAbilityGrantOptions = GameplayAbilityGrantOptions.new()
	options.input_action = ACTION
	var bindings: Array[StringName] = []
	asc.ability_granted.connect(func(handle: GameplayAbilityHandle) -> void:
		bindings.append(asc.get_ability_spec(handle).input_action)
	)
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript, options)
	assert_true(handle.is_valid())
	assert_eq(bindings, [ACTION] as Array[StringName])


func test_queue_orders_activation_then_removal_and_keeps_receipts() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var first: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	var second: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_remove(handle)
	assert_eq(first.status, GameplayAbilityCommandQueue.Status.QUEUED)
	assert_gt(second.sequence, first.sequence)
	assert_eq(asc.command_queue.flush(asc), 2)
	assert_eq(first.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_gt(first.activation_id, 0)
	assert_eq(second.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_null(asc.get_ability_spec(handle))


func test_reentrant_submission_is_processed_only_by_the_next_flush() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var submitted: Array[GameplayAbilityCommandQueue.Receipt] = []
	var recursive: Array[int] = []
	asc.ability_activated.connect(func(_handle: GameplayAbilityHandle, _ability: GameplayAbility) -> void:
		submitted.append(asc.command_queue.enqueue_remove(handle))
		recursive.append(asc.command_queue.flush(asc))
	)
	var initial: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(initial.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(recursive, [0] as Array[int])
	assert_eq(submitted[0].status, GameplayAbilityCommandQueue.Status.QUEUED)
	assert_not_null(asc.get_ability_spec(handle))
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(submitted[0].status, GameplayAbilityCommandQueue.Status.SUCCEEDED)


func test_budget_and_cleanup_settle_every_pending_receipt() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var first: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	var second: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	assert_eq(asc.command_queue.flush(asc, 1), 1)
	assert_eq(first.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(second.status, GameplayAbilityCommandQueue.Status.QUEUED)
	asc.cleanup()
	assert_eq(second.status, GameplayAbilityCommandQueue.Status.CANCELLED)
	assert_eq(asc.command_queue.pending_count(), 0)


func test_queue_copies_handle_identity_and_refuses_stale_handles() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var copied: GameplayAbilityHandle = GameplayAbilityHandle.new()
	copied.id = handle.id
	copied.owner_instance_id = handle.owner_instance_id
	var receipt: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(copied)
	copied.id = 999999
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	asc.remove_ability_handle(handle)
	var stale: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	asc.command_queue.flush(asc)
	assert_eq(stale.status, GameplayAbilityCommandQueue.Status.REFUSED)
	assert_eq(stale.activation.status, GameplayAbilityActivationReceipt.Status.SPEC_NOT_FOUND)


func test_queue_is_bounded_and_terminal_close_refuses_new_work() -> void:
	var queue: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var first: GameplayAbilityCommandQueue.Receipt = queue.enqueue_activate(handle)
	for index: int in range(GameplayAbilityCommandQueue.CAPACITY - 1):
		queue.enqueue_activate(handle)
	assert_eq(queue.pending_count(), GameplayAbilityCommandQueue.CAPACITY)
	assert_eq(queue.enqueue_activate(handle).status, GameplayAbilityCommandQueue.Status.FULL)
	queue.close()
	assert_eq(first.status, GameplayAbilityCommandQueue.Status.CANCELLED)
	assert_eq(queue.pending_count(), 0)
	assert_eq(queue.enqueue_activate(handle).status, GameplayAbilityCommandQueue.Status.CLOSED)


func test_code_network_definition_uses_granted_policy() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(RemoteScript)
	assert_true(handle.is_valid())
	var spec: GameplayAbilitySpec = asc.get_ability_spec(handle)
	assert_eq(spec.definition.source_resource(), RemoteScript)
	assert_eq(GameplayNetAbilityPolicy.execution_of(RemoteScript, asc), GameplayAbility.NetExecutionPolicy.SERVER_INITIATED)
	assert_eq(GameplayNetAbilityPolicy.execution_of(RemoteScript), GameplayAbility.NetExecutionPolicy.LOCAL_ONLY)
	var registry: GameplayNetRegistry = GameplayNetRegistry.new()
	var named: GameplayNetDefinitionId = registry.register_definition(spec.definition.source_resource())
	assert_true(named.is_valid())
	assert_eq(registry.definition_for(named), RemoteScript)


func test_snapshot_rejects_replacement_of_frozen_fields() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var snapshot: GameplayAbilityDefinitionSnapshot = asc.get_ability_spec(handle).definition
	snapshot.net_execution_policy = GameplayAbility.NetExecutionPolicy.SERVER_INITIATED
	snapshot.ability_script = ExecutionScript
	assert_eq(snapshot.net_execution_policy, GameplayAbility.NetExecutionPolicy.LOCAL_ONLY)
	assert_eq(snapshot.ability_script, ActorScript)
	assert_true(snapshot.ability_tags.is_read_only())
	assert_true(snapshot.costs.is_read_only())


func test_delayed_event_obeys_fifo_and_simulation_time() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var seen: Array[float] = []
	asc.gameplay_event_received.connect(func(event: GameplayEventData) -> void:
		seen.append(event.magnitude)
	)
	var event: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_self_event(&"Event.Queued", 3.0, 1.0)
	var later: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	assert_eq(asc.command_queue.flush(asc), 0)
	asc.command_queue.advance_time(0.5)
	assert_eq(asc.command_queue.flush(asc), 0)
	asc.command_queue.advance_time(0.5)
	assert_eq(asc.command_queue.flush(asc), 2)
	assert_eq(event.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(later.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(seen, [3.0] as Array[float])


func test_trace_keeps_causal_parent_and_does_not_expose_storage() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	asc.ability_activated.connect(func(_handle: GameplayAbilityHandle, _ability: GameplayAbility) -> void:
		asc.command_queue.enqueue_remove(handle)
	)
	var original: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	asc.command_queue.flush(asc)
	asc.command_queue.flush(asc)
	var trace: Array[GameplayAbilityCommandQueue.TraceEntry] = asc.command_queue.recent_trace()
	assert_eq(trace.size(), 2)
	assert_eq(trace[1].parent_sequence, original.sequence)
	trace[0].sequence = -1
	assert_eq(asc.command_queue.recent_trace()[0].sequence, original.sequence)


func test_seeded_queue_model_matches_fifo_flush_and_cleanup() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 190713
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var expected: Array[GameplayAbilityCommandQueue.Receipt] = []
	for step: int in range(128):
		match rng.randi_range(0, 2):
			0:
				expected.append(asc.command_queue.enqueue_activate(handle))
			1:
				var budget: int = rng.randi_range(1, 5)
				var count: int = mini(expected.size(), budget)
				assert_eq(asc.command_queue.flush(asc, budget), count)
				for index: int in range(count):
					var done: GameplayAbilityCommandQueue.Receipt = expected.pop_front()
					assert_eq(done.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
			2:
				asc.command_queue.cancel_pending()
				for receipt: GameplayAbilityCommandQueue.Receipt in expected:
					assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.CANCELLED)
				expected.clear()
		assert_eq(asc.command_queue.pending_count(), expected.size())


func test_command_receipt_is_independent_of_mutable_handles() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var queued: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	assert_eq(asc.command_queue.flush(asc), 1)
	var outcome: GameplayAbilityActivationReceipt = queued.activation
	assert_not_null(outcome)
	if outcome == null:
		return
	var spec: GameplayAbilitySpec = asc.get_ability_spec(handle)
	assert_not_null(spec)
	if spec == null:
		return
	assert_same(outcome, spec.last_activation_result)
	var copied: GameplayAbilityHandle = outcome.handle
	var original_id: int = handle.id
	copied.id = -1
	assert_eq(outcome.handle.id, original_id)
	assert_eq(outcome.handle.owner_instance_id, handle.owner_instance_id)
	outcome.handle = null
	outcome.status = GameplayAbilityActivationReceipt.Status.ACTIVATION_FAILED
	outcome.activation_id = 0
	assert_true(asc.remove_ability_handle(handle))
	assert_true(outcome.is_ok())
	assert_eq(outcome.activation_id, queued.activation_id)
	assert_eq(outcome.handle.id, original_id)


func test_previous_activation_result_does_not_resolve_a_reused_actor() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var first: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
	var first_receipt: GameplayAbilityActivationReceipt = first.receipt()
	assert_true(first.is_ok())
	assert_not_null(first.instance)
	var second: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
	assert_true(second.is_ok())
	assert_gt(second.activation_id, first_receipt.activation_id)
	assert_null(first.instance)
	assert_not_null(second.instance)
	first.status = GameplayAbilityActivationResult.Status.ACTIVATION_FAILED
	first.activation_id = second.activation_id
	assert_true(first_receipt.is_ok())
	assert_same(first.receipt(), first_receipt)
	assert_null(first.instance)
	assert_true(asc.remove_ability_handle(handle))
	await wait_process_frames(2)
	assert_null(second.instance)
	assert_true(second.receipt().is_ok())


func test_refused_activation_receipt_captures_identity_without_a_scene() -> void:
	var handle: GameplayAbilityHandle = GameplayAbilityHandle.new()
	handle.owner_instance_id = asc.get_instance_id()
	handle.id = 999999
	var result: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
	var outcome: GameplayAbilityActivationReceipt = result.receipt()
	assert_false(outcome.is_ok())
	assert_eq(outcome.status, GameplayAbilityActivationReceipt.Status.SPEC_NOT_FOUND)
	assert_eq(outcome.activation_id, 0)
	assert_null(result.instance)
	assert_eq(outcome.handle.id, handle.id)
	handle.id = 1
	assert_eq(outcome.handle.id, 999999)


func test_ready_first_skips_future_head_but_preserves_ready_sequence() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	asc.command_queue.delivery_policy = GameplayAbilityCommandQueue.DeliveryPolicy.READY_FIRST
	var delayed: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_self_event(&"Event.Future", 1.0, 5.0)
	var first: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	var second: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate(handle)
	assert_eq(asc.command_queue.flush(asc), 2)
	assert_eq(first.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(second.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(delayed.status, GameplayAbilityCommandQueue.Status.QUEUED)
	asc.command_queue.advance_time(5.0)
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(delayed.settled_at() - delayed.admitted_at(), 5.0)
	assert_eq(asc.command_queue.recent_trace()[0].sequence, first.sequence)


func test_scoped_cancel_cannot_abort_a_replacement_activation() -> void:
	var ability: GameplayAbility = ExplicitLifecycleAbility.new()
	ability.auto_end_on_activate_return = false
	ability.retrigger_while_active = true
	var spec: GameplayAbilitySpec = TestAbilityFactory.give(asc, ability)
	var first: GameplayAbilityActivationResult = asc.try_activate_ability_handle(spec.handle)
	var cancel: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_cancel(spec.handle, first.activation_id)
	var replacement: GameplayAbilityActivationResult = asc.try_activate_ability_handle(spec.handle)
	assert_gt(replacement.activation_id, first.activation_id)
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(cancel.status, GameplayAbilityCommandQueue.Status.REFUSED)
	assert_true(replacement.instance.is_active)
	var current: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_cancel(spec.handle, replacement.activation_id)
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(current.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)


func test_captured_event_is_not_rewritten_after_enqueue() -> void:
	var seen: Array[float] = []
	asc.gameplay_event_received.connect(func(event: GameplayEventData) -> void:
		seen.append(event.magnitude)
	)
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = &"Event.Captured"
	event.magnitude = 7.0
	var receipt: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_gameplay_event(event)
	event.magnitude = 99.0
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(seen, [7.0] as Array[float])


func test_global_frame_budget_rotates_among_more_queues_than_slots() -> void:
	var allocator: GodotCommandFrameBudget = GodotCommandFrameBudget.new()
	var queues: Array[GameplayAbilityCommandQueue] = []
	for index: int in 260:
		var queue: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
		queue.enqueue_self_event(&"Event.Pending")
		queues.append(queue)
		allocator.claim(queue, 0)
	var total: int = 0
	var served: int = 0
	var seen: Dictionary[int, bool] = {}
	for frame: int in [1, 2]:
		total = 0
		for index: int in queues.size():
			var slots: int = allocator.claim(queues[index], frame)
			total += slots
			if slots > 0:
				seen[index] = true
		assert_eq(total, GodotCommandFrameBudget.GLOBAL_BUDGET)
	served = seen.size()
	assert_eq(served, queues.size())


func test_queued_context_is_captured_before_delivery() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = &"Event.Activation"
	event.magnitude = 8.0
	var context: GameplayAbilityActivationContext = GameplayAbilityActivationContext.from_gameplay_event(event)
	var receipt: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_activate_with(handle, context)
	event.magnitude = 90.0
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	var instance: GameplayAbility = asc.get_ability_spec(handle).per_actor_instance
	assert_eq(instance.get_activation_event().magnitude, 8.0)


func test_target_data_receipt_cannot_address_an_ended_activation() -> void:
	var ability: GameplayAbility = ExplicitLifecycleAbility.new()
	ability.auto_end_on_activate_return = false
	var spec: GameplayAbilitySpec = TestAbilityFactory.give(asc, ability)
	var running: GameplayAbilityActivationResult = asc.try_activate_ability_handle(spec.handle)
	var data: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	var pending: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_target_data(spec.handle, running.activation_id, data)
	running.instance.end_ability()
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(pending.status, GameplayAbilityCommandQueue.Status.REFUSED)


func test_manual_entity_steps_do_not_share_automatic_frame_quota() -> void:
	var other: ASCFixture = Fixture.create("ManualCommandTarget")
	add_child_autofree(other.owner)
	other.asc.set_process(false)
	var first: GameplayAbilityCommandQueue.Receipt = asc.command_queue.enqueue_self_event(&"Event.Manual")
	var second: GameplayAbilityCommandQueue.Receipt = other.asc.command_queue.enqueue_self_event(&"Event.Manual")
	asc._process(0.0)
	other.asc._process(0.0)
	assert_eq(first.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(second.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)


func test_scoped_target_waiters_receive_independent_captured_payloads() -> void:
	var ability: GameplayAbility = ExplicitLifecycleAbility.new()
	ability.auto_end_on_activate_return = false
	var spec: GameplayAbilitySpec = TestAbilityFactory.give(asc, ability)
	var running: GameplayAbilityActivationResult = asc.try_activate_ability_handle(spec.handle)
	assert_true(running.is_ok())
	var first: AbilityTaskWaitTargetData = running.instance.wait_target_data()
	var second: AbilityTaskWaitTargetData = running.instance.wait_target_data()
	var data: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	data.append_node(fixture.owner)
	first.finished.connect(func(task: GameplayAbilityTask, _ok: bool, _reason: GameplayAbilityTask.CancelReason) -> void:
		var waiter: AbilityTaskWaitTargetData = task as AbilityTaskWaitTargetData
		waiter.target_data.clear()
		data.clear()
	, CONNECT_ONE_SHOT)
	running.instance.submit_target_data(data)
	assert_eq(first.state, GameplayAbilityTask.State.SUCCEEDED)
	assert_eq(second.state, GameplayAbilityTask.State.SUCCEEDED)
	assert_true(second.target_data != data and second.target_data != first.target_data)
	assert_eq(second.target_data.get_target_nodes(), [fixture.owner] as Array[Node])
	running.instance.end_ability()
