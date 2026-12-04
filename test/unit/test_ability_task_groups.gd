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
