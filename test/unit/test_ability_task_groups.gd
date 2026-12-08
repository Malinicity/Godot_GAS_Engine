## Task composition and cancellation through the real registry.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const ActorScript = preload("res://test/fixtures/probe_ability.gd")

var fixture: ASCFixture = null
var ability: GameplayAbility = null


func before_each() -> void:
	fixture = Fixture.create("TaskGroup")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	var handle: GameplayAbilityHandle = fixture.asc.give_ability_script(ActorScript)
	ability = fixture.asc.get_ability_spec(handle).per_actor_instance


func after_each() -> void:
	fixture.asc.cleanup()
	await wait_process_frames(2)
	ability = null
	fixture = null


func _delay(seconds: float) -> AbilityTaskWaitDelay:
	var task: AbilityTaskWaitDelay = AbilityTaskWaitDelay.create(ability, seconds)
	fixture.asc.register_ability_task(task)
	return task


func test_all_waits_for_every_member() -> void:
	var first: AbilityTaskWaitDelay = _delay(1.0)
	var second: AbilityTaskWaitDelay = _delay(2.0)
	var group: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.create(ability, [first, second])
	assert_not_null(fixture.asc.register_ability_task(group))
	fixture.asc.ability_runtime.advance_time(1.0)
	assert_false(group.is_finished())
	fixture.asc.ability_runtime.advance_time(1.0)
	assert_true(group.succeeded_for_activation())
	assert_eq(fixture.asc.ability_runtime.tasks.active_count(), 0)


func test_any_cancels_the_losing_members() -> void:
	var first: AbilityTaskWaitDelay = _delay(1.0)
	var second: AbilityTaskWaitDelay = _delay(2.0)
	var group: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.create(
		ability, [first, second], GameplayAbilityTaskGroup.Mode.ANY
	)
	fixture.asc.register_ability_task(group)
	fixture.asc.ability_runtime.advance_time(1.0)
	assert_true(group.succeeded_for_activation())
	assert_eq(group.winner, 0)
	assert_eq(second.state, GameplayAbilityTask.State.CANCELLED)
	assert_eq(fixture.asc.ability_runtime.tasks.active_count(), 0)


func test_all_propagates_cancellation_and_rejects_duplicate_members() -> void:
	var first: AbilityTaskWaitDelay = _delay(1.0)
	var second: AbilityTaskWaitDelay = _delay(2.0)
	assert_null(GameplayAbilityTaskGroup.create(ability, [first, first]))
	var group: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.create(ability, [first, second])
	fixture.asc.register_ability_task(group)
	first.cancel(GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	assert_eq(group.cancel_reason, GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	assert_eq(second.cancel_reason, GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	assert_eq(fixture.asc.ability_runtime.tasks.active_count(), 0)


func test_overlapping_prepared_groups_cannot_cancel_each_others_members() -> void:
	var first: AbilityTaskWaitDelay = _delay(1.0)
	var second: AbilityTaskWaitDelay = _delay(2.0)
	var third: AbilityTaskWaitDelay = _delay(3.0)
	var winner: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.create(ability, [first, second])
	var rejected: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.create(ability, [second, third])
	fixture.asc.register_ability_task(winner)
	assert_null(GameplayAbilityTaskGroup.create(ability, [second, third]))
	fixture.asc.register_ability_task(rejected)
	assert_true(rejected.is_finished())
	assert_false(second.is_finished())
	assert_false(third.is_finished())
	fixture.asc.ability_runtime.advance_time(2.0)
	assert_true(winner.succeeded_for_activation())
	assert_false(third.is_finished())


func test_nested_groups_have_one_cancellation_parent() -> void:
	var first: AbilityTaskWaitDelay = _delay(1.0)
	var second: AbilityTaskWaitDelay = _delay(2.0)
	var inner: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.create(ability, [first, second])
	fixture.asc.register_ability_task(inner)
	var third: AbilityTaskWaitDelay = _delay(3.0)
	var outer: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.create(ability, [inner, third])
	fixture.asc.register_ability_task(outer)
	outer.cancel(GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	assert_eq(inner.cancel_reason, GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	assert_eq(first.cancel_reason, GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	assert_eq(second.cancel_reason, GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	assert_eq(third.cancel_reason, GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	assert_eq(fixture.asc.ability_runtime.tasks.active_count(), 0)


func test_cancel_all_rejects_new_registration_from_finished_callback() -> void:
	var first: AbilityTaskWaitDelay = _delay(1.0)
	var attempted: AbilityTaskWaitDelay = AbilityTaskWaitDelay.create(ability, 3.0)
	first.finished.connect(func(_task: GameplayAbilityTask, _ok: bool, _reason: GameplayAbilityTask.CancelReason) -> void:
		assert_null(fixture.asc.register_ability_task(attempted))
	)
	fixture.asc.ability_runtime.tasks.cancel_all(GameplayAbilityTask.CancelReason.ASC_CLEANUP)
	assert_eq(fixture.asc.ability_runtime.tasks.active_count(), 0)
	assert_eq(attempted.state, GameplayAbilityTask.State.CREATED)


func test_prepared_task_from_retired_activation_cannot_join_replacement() -> void:
	var probe: ProbeAbility = ability as ProbeAbility
	probe.channels = true
	fixture.asc.try_activate_ability_handle(ability.get_ability_handle())
	var prepared: AbilityTaskWaitDelay = AbilityTaskWaitDelay.create(ability, 1.0)
	ability.end_ability()
	probe.channel_gate.emit()
	fixture.asc.try_activate_ability_handle(ability.get_ability_handle())
	assert_null(fixture.asc.register_ability_task(prepared))
	assert_eq(prepared.state, GameplayAbilityTask.State.CREATED)
	ability.end_ability()
	probe.channel_gate.emit()


func test_terminal_task_result_survives_duplicate_cancellation() -> void:
	var task: AbilityTaskWaitDelay = _delay(1.0)
	task.cancel(GameplayAbilityTask.CancelReason.CANCEL_TAG)
	var receipt: GameplayAbilityTask.TerminalResult = task.terminal_result()
	assert_not_null(receipt)
	task.cancel(GameplayAbilityTask.CancelReason.MANUAL)
	task.succeed()
	assert_same(task.terminal_result(), receipt)
	assert_eq(receipt.status(), GameplayAbilityTask.State.CANCELLED)
	assert_eq(receipt.reason(), GameplayAbilityTask.CancelReason.CANCEL_TAG)


func test_scoped_task_churn_settles_every_receipt_and_releases_registry() -> void:
	var probe: ProbeAbility = ability as ProbeAbility
	probe.channels = true
	for cycle: int in 100:
		assert_true(fixture.asc.try_activate_ability_handle(ability.get_ability_handle()).is_ok())
		var task: AbilityTaskWaitDelay = _delay(1.0)
		ability.abort_ability()
		probe.channel_gate.emit()
		assert_eq(task.terminal_result().reason(), GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
		assert_eq(fixture.asc.ability_runtime.tasks.active_count(), 0)

func test_recursive_task_clock_does_not_consume_a_second_step() -> void:
	var first: AbilityTaskWaitDelay = _delay(1.0)
	var second: AbilityTaskWaitDelay = _delay(2.0)
	first.finished.connect(func(_task: GameplayAbilityTask, _ok: bool, _reason: GameplayAbilityTask.CancelReason) -> void:
		fixture.asc.ability_runtime.advance_time(1.0)
	, CONNECT_ONE_SHOT)
	fixture.asc.ability_runtime.advance_time(1.0)
	assert_eq(second.state, GameplayAbilityTask.State.RUNNING)
	fixture.asc.ability_runtime.advance_time(1.0)
	assert_eq(second.state, GameplayAbilityTask.State.SUCCEEDED)


func test_running_group_mode_and_terminal_task_state_cannot_be_rewritten() -> void:
	var first: AbilityTaskWaitDelay = _delay(1.0)
	var second: AbilityTaskWaitDelay = _delay(2.0)
	var group: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.create(ability, [first, second])
	fixture.asc.register_ability_task(group)
	group.mode = GameplayAbilityTaskGroup.Mode.ANY
	fixture.asc.ability_runtime.advance_time(1.0)
	assert_eq(group.mode, GameplayAbilityTaskGroup.Mode.ALL)
	assert_false(group.is_finished())
	first.state = GameplayAbilityTask.State.RUNNING
	first.cancel_reason = GameplayAbilityTask.CancelReason.MANUAL
	assert_eq(first.state, GameplayAbilityTask.State.SUCCEEDED)
	assert_eq(first.cancel_reason, GameplayAbilityTask.CancelReason.NONE)
	fixture.asc.ability_runtime.advance_time(1.0)
	assert_true(group.succeeded_for_activation())
