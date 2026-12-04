## Regression coverage for the two source adapters and queued application port.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const ActorScript = preload("res://test/fixtures/probe_ability.gd")
const ExecutionScript = preload("res://test/fixtures/code_execution_ability.gd")
const RemoteScript = preload("res://test/fixtures/code_remote_ability.gd")
const Queue = GameplayAbilityCommandQueue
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
	assert_false(asc.give_ability_script(RemoteScript).is_valid())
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
	var first: Queue.Receipt = asc.command_queue.enqueue_activate(handle)
	var second: Queue.Receipt = asc.command_queue.enqueue_remove(handle)
	assert_eq(first.status, Queue.Status.QUEUED)
	assert_gt(second.sequence, first.sequence)
	assert_eq(asc.command_queue.flush(asc), 2)
	assert_eq(first.status, Queue.Status.SUCCEEDED)
	assert_gt(first.activation_id, 0)
	assert_eq(second.status, Queue.Status.SUCCEEDED)
	assert_null(asc.get_ability_spec(handle))


func test_reentrant_submission_is_processed_only_by_the_next_flush() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var submitted: Array[Queue.Receipt] = []
	var recursive: Array[int] = []
	asc.ability_activated.connect(func(_handle: GameplayAbilityHandle, _ability: GameplayAbility) -> void:
		submitted.append(asc.command_queue.enqueue_remove(handle))
		recursive.append(asc.command_queue.flush(asc))
	)
	var initial: Queue.Receipt = asc.command_queue.enqueue_activate(handle)
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(initial.status, Queue.Status.SUCCEEDED)
	assert_eq(recursive, [0] as Array[int])
	assert_eq(submitted[0].status, Queue.Status.QUEUED)
	assert_not_null(asc.get_ability_spec(handle))
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(submitted[0].status, Queue.Status.SUCCEEDED)


func test_budget_and_cleanup_settle_every_pending_receipt() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var first: Queue.Receipt = asc.command_queue.enqueue_activate(handle)
	var second: Queue.Receipt = asc.command_queue.enqueue_activate(handle)
	assert_eq(asc.command_queue.flush(asc, 1), 1)
	assert_eq(first.status, Queue.Status.SUCCEEDED)
	assert_eq(second.status, Queue.Status.QUEUED)
	asc.cleanup()
	assert_eq(second.status, Queue.Status.CANCELLED)
	assert_eq(asc.command_queue.pending_count(), 0)


func test_queue_copies_handle_identity_and_refuses_stale_handles() -> void:
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var copied: GameplayAbilityHandle = GameplayAbilityHandle.new()
	copied.id = handle.id
	copied.owner_instance_id = handle.owner_instance_id
	var receipt: Queue.Receipt = asc.command_queue.enqueue_activate(copied)
	copied.id = 999999
	assert_eq(asc.command_queue.flush(asc), 1)
	assert_eq(receipt.status, Queue.Status.SUCCEEDED)
	asc.remove_ability_handle(handle)
	var stale: Queue.Receipt = asc.command_queue.enqueue_activate(handle)
	asc.command_queue.flush(asc)
	assert_eq(stale.status, Queue.Status.REFUSED)
	assert_eq(stale.activation.status, GameplayAbilityActivationResult.Status.SPEC_NOT_FOUND)


func test_queue_is_bounded_and_terminal_close_refuses_new_work() -> void:
	var queue: GameplayAbilityCommandQueue = Queue.new()
	var handle: GameplayAbilityHandle = asc.give_ability_script(ActorScript)
	var first: Queue.Receipt = queue.enqueue_activate(handle)
	for index: int in range(Queue.CAPACITY - 1):
		queue.enqueue_activate(handle)
	assert_eq(queue.pending_count(), Queue.CAPACITY)
	assert_eq(queue.enqueue_activate(handle).status, Queue.Status.FULL)
	queue.close()
	assert_eq(first.status, Queue.Status.CANCELLED)
	assert_eq(queue.pending_count(), 0)
	assert_eq(queue.enqueue_activate(handle).status, Queue.Status.CLOSED)
