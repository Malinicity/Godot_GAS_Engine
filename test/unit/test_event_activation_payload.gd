## What an ability knows about the event that woke it.
##
## An event carries five things: which tag fired, who caused it, who it was
## aimed at, how much of it there was, and the effect context behind it. An
## event-triggered ability used to be handed the last of those and nothing else,
## so an ability that needed the magnitude - a counter-attack scaled to the blow
## it answers, a shield that absorbs what it was hit for - had to go and find it
## in the world. The world has moved on by then: the blow has landed, the
## attacker may be dead, and what it reads is not what happened.
##
## So the event travels with the activation. An ability activated by a call gets
## no event, because there was none, and that is worth asserting too - an
## `get_activation_event()` that returned the last event anybody raised would be
## worse than returning nothing.
##
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")
const Probe = preload("res://test/fixtures/probe_ability.gd")

const REACTS_TO: StringName = &"Event.Struck"
const ABILITY_TAG: StringName = &"Ability.Counter"
const BEFORE_TAG: StringName = &"Caster.Before"
const AFTER_TAG: StringName = &"Caster.After"

var fixture: ASCFixture = null
var asc: AbilitySystemComponent = null


func before_each() -> void:
	fixture = Fixture.create("Defender")
	add_child_autofree(fixture.owner)
	asc = fixture.asc
	asc.set_process(false)


func after_each() -> void:
	fixture = null
	asc = null


#region Getting there
## An ability that wakes when that event is raised.
func _listening() -> GameplayAbilitySpec:
	var probe: ProbeAbility = Probe.build(ABILITY_TAG)
	probe.activation_policy = GameplayAbility.ActivationPolicy.ON_GAMEPLAY_EVENT
	var triggers: Array[GameplayAbilityEventTrigger] = [
		GameplayAbilityEventTrigger.for_tag(REACTS_TO)
	]
	probe.gameplay_event_triggers = triggers
	return AbilityFactory.give(asc, probe)


## An ability nothing wakes: it is called, or it is not activated.
func _called() -> GameplayAbilitySpec:
	return AbilityFactory.give(asc, Probe.build(ABILITY_TAG))


func _blow(magnitude: float) -> GameplayEventData:
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = REACTS_TO
	event.instigator = fixture.owner
	event.target = fixture.owner
	event.magnitude = magnitude
	return event
#endregion


#region What arrives with the activation
## The whole event reaches the ability that reacted to it.
##
## G09. Every field is asserted, not only that something arrived: what was lost
## before was specifically the four the effect context does not carry, and an
## assertion that only checked the tag would pass on a payload with the
## magnitude stripped out.
func test_the_event_that_woke_an_ability_reaches_it_whole() -> void:
	var spec: GameplayAbilitySpec = _listening()

	asc.send_gameplay_event(_blow(37.5))

	var event: GameplayEventData = spec.per_actor_instance.get_activation_event()
	assert_not_null(event, "the ability was handed the event")
	assert_eq(event.event_tag, REACTS_TO, "the tag that fired it")
	assert_almost_eq(event.magnitude, 37.5, 0.0001, "how much of it there was")
	assert_eq(event.instigator, fixture.owner, "who caused it")
	assert_eq(event.target, fixture.owner, "and who it was aimed at")


## An ability activated by a call was not activated by an event, and says so.
##
## The half that keeps the answer honest: returning whatever event happened most
## recently would satisfy every assertion above and be a lie here.
func test_an_ability_activated_by_a_call_reports_no_event() -> void:
	var spec: GameplayAbilitySpec = _called()

	asc.ability_runtime.try_activate(spec.handle)

	assert_null(
		spec.per_actor_instance.get_activation_event(),
		"nothing woke it; it was asked"
	)


## An event raised while an ability is not listening does not reach it.
func test_an_event_nothing_listens_for_reaches_nobody() -> void:
	var spec: GameplayAbilitySpec = _called()
	asc.ability_runtime.try_activate(spec.handle)

	var other: GameplayEventData = _blow(99.0)
	other.event_tag = &"Event.SomethingElse"
	asc.send_gameplay_event(other)

	assert_null(
		spec.per_actor_instance.get_activation_event(),
		"an event it never listened for is not its activation"
	)


## Activating from an event directly carries it just as far.
##
## The runtime's own door, without the event runtime in between: an ability
## woken by a script that already has the event should know as much as one woken
## by the dispatcher.
func test_activating_from_an_event_by_hand_carries_it_too() -> void:
	var spec: GameplayAbilitySpec = _called()

	var result: GameplayAbilityActivationResult = asc.ability_runtime.try_activate_from_event(
		spec.handle, _blow(12.0)
	)

	assert_eq(
		result.status, GameplayAbilityActivationResult.Status.SUCCESS, "it activated"
	)
	assert_almost_eq(
		spec.per_actor_instance.get_activation_event().magnitude,
		12.0,
		0.0001,
		"carrying what it was activated for"
	)

## Reusing the same grant replaces the last payload rather than keeping an
## event from a previous activation.
func test_a_direct_reactivation_replaces_the_previous_event() -> void:
	var spec: GameplayAbilitySpec = _called()
	asc.ability_runtime.try_activate_from_event(spec.handle, _blow(17.0))
	assert_not_null(spec.per_actor_instance.get_activation_event())
	asc.ability_runtime.try_activate(spec.handle)
	assert_null(spec.per_actor_instance.get_activation_event())
#endregion


#region What the context is made of
## An activation context built from an event carries both halves.
func test_a_context_from_an_event_carries_the_event_and_its_effect_context() -> void:
	var event: GameplayEventData = _blow(5.0)
	event.context = GameplayEffectContext.new(fixture.owner)

	var activation: GameplayAbilityActivationContext = (
		GameplayAbilityActivationContext.from_gameplay_event(event)
	)

	assert_eq(activation.gameplay_event, event, "the event")
	assert_eq(activation.effect_context, event.context, "and the context it carried")


## One built from an effect context carries no event, because there was none.
func test_a_context_from_a_call_carries_no_event() -> void:
	var context: GameplayEffectContext = GameplayEffectContext.new(fixture.owner)

	var activation: GameplayAbilityActivationContext = (
		GameplayAbilityActivationContext.from_effect_context(context)
	)

	assert_eq(activation.effect_context, context, "the context it was given")
	assert_null(activation.gameplay_event, "and nothing it was not")
#endregion


func test_activation_owns_the_event_and_each_target_hit() -> void:
	var spec: GameplayAbilitySpec = _called()
	var event: GameplayEventData = _blow(12.0)
	event.context = GameplayEffectContext.new(fixture.owner)
	event.context.target_data.append_location(Vector2(3.0, 5.0))
	event.target_data = event.context.target_data
	asc.ability_runtime.try_activate_from_event(spec.handle, event)
	var captured: GameplayEventData = spec.per_actor_instance.get_activation_event()
	event.magnitude = 99.0
	event.context.target_data.get_all_hits()[0].position_2d = Vector2.ZERO
	event.context.target_data.clear()
	assert_eq(captured.magnitude, 12.0)
	assert_eq(captured.context.target_data.get_all_hits()[0].position_2d, Vector2(3.0, 5.0))
	assert_eq(captured.target_data.get_all_hits().size(), 1)


func test_dispatch_observer_cannot_rewrite_a_later_activation_payload() -> void:
	var spec: GameplayAbilitySpec = _listening()
	asc.gameplay_event_received.connect(func(event: GameplayEventData) -> void:
		event.magnitude = 999.0
		event.event_tag = &"Event.SomethingElse",
		CONNECT_ONE_SHOT
	)
	asc.send_gameplay_event(_blow(37.5))
	var captured: GameplayEventData = spec.per_actor_instance.get_activation_event()
	assert_not_null(captured)
	if captured != null:
		assert_eq(captured.magnitude, 37.5)
		assert_eq(captured.event_tag, REACTS_TO)


class MutatingEventTask extends GameplayAbilityTask:
	func handle_gameplay_event(event: GameplayEventData) -> void:
		event.magnitude = 999.0
		event.event_tag = &"Event.SomethingElse"


func test_waiting_task_cannot_rewrite_event_for_later_activation() -> void:
	var listener: GameplayAbilitySpec = _listening()
	var other: GameplayAbilitySpec = _called()
	var mutator: MutatingEventTask = MutatingEventTask.new()
	mutator.owner_ability = other.per_actor_instance
	assert_not_null(asc.register_ability_task(mutator))
	asc.send_gameplay_event(_blow(37.5))
	var captured: GameplayEventData = listener.per_actor_instance.get_activation_event()
	assert_not_null(captured)
	if captured != null:
		assert_eq(captured.magnitude, 37.5)
		assert_eq(captured.event_tag, REACTS_TO)
	mutator.cancel(GameplayAbilityTask.CancelReason.MANUAL)

# S0: admission, snapshot ownership and external delivery.
func test_task_callbacks_cannot_change_admitted_tags_for_later_consumers() -> void:
	var listener: GameplayAbilitySpec = _listening()
	var waiter: GameplayAbility = _called().per_actor_instance
	var first: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_events(REACTS_TO)
	var second: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_events(REACTS_TO)
	asc.add_tag(BEFORE_TAG)
	first.event_received.connect(func(event: GameplayEventData) -> void:
		event.instigator_tags.clear()
		event.target_tags.clear()
		asc.remove_tag(BEFORE_TAG)
		asc.add_tag(AFTER_TAG)
	)
	var sent: GameplayEventData = _blow(5.0)
	assert_true(asc.try_send_gameplay_event(sent))
	assert_not_null(second.matched_event)
	var activated: GameplayEventData = listener.per_actor_instance.get_activation_event()
	assert_not_null(activated)
	if second.matched_event != null and activated != null:
		assert_true(second.matched_event.instigator_tags.has(BEFORE_TAG))
		assert_true(second.matched_event.target_tags.has(BEFORE_TAG))
		assert_false(second.matched_event.instigator_tags.has(AFTER_TAG))
		assert_eq(activated.instigator_tags, second.matched_event.instigator_tags)
		assert_eq(activated.target_tags, second.matched_event.target_tags)
	assert_true(sent.instigator_tags.has(BEFORE_TAG))
	assert_true(sent.target_tags.has(BEFORE_TAG))
	assert_true(asc.has_tag(AFTER_TAG))


func test_captured_empty_tags_are_not_recaptured_after_a_task_callback() -> void:
	var listener: GameplayAbilitySpec = _listening()
	var waiter: GameplayAbility = _called().per_actor_instance
	var task: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_events(REACTS_TO)
	task.event_received.connect(func(_event: GameplayEventData) -> void: asc.add_tag(AFTER_TAG))
	assert_true(asc.try_send_gameplay_event(_blow(3.0)))
	var activated: GameplayEventData = listener.per_actor_instance.get_activation_event()
	assert_not_null(activated)
	if activated != null:
		assert_true(activated.instigator_tags.is_empty())
		assert_true(activated.target_tags.is_empty())
		assert_true(activated.instigator_tags_captured)
		assert_true(activated.target_tags_captured)


func test_explicit_nonempty_and_empty_tag_readings_are_authoritative() -> void:
	var listener: GameplayAbilitySpec = _listening()
	asc.add_tag(AFTER_TAG)
	var sent: GameplayEventData = _blow(4.0)
	sent.instigator_tags = [BEFORE_TAG]
	sent.target_tags_captured = true
	assert_true(asc.try_send_gameplay_event(sent))
	var activated: GameplayEventData = listener.per_actor_instance.get_activation_event()
	assert_not_null(activated)
	if activated != null:
		assert_eq(activated.instigator_tags, [BEFORE_TAG] as Array[StringName])
		assert_true(activated.target_tags.is_empty())


func test_nested_dispatch_preserves_outer_snapshot_and_one_shot_cardinality() -> void:
	var waiter: GameplayAbility = _called().per_actor_instance
	var once: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_event(REACTS_TO)
	var continuous: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_events(REACTS_TO)
	var once_seen: Array[float] = []
	var magnitudes: Array[float] = []
	var readings: Array[GameplayEventData] = []
	asc.add_tag(BEFORE_TAG)
	once.event_received.connect(func(event: GameplayEventData) -> void:
		once_seen.append(event.magnitude)
		if event.magnitude == 1.0:
			asc.remove_tag(BEFORE_TAG)
			asc.add_tag(AFTER_TAG)
			asc.send_gameplay_event(_blow(2.0))
	)
	continuous.event_received.connect(func(event: GameplayEventData) -> void:
		magnitudes.append(event.magnitude)
		readings.append(event)
	)
	asc.send_gameplay_event(_blow(1.0))
	assert_eq(once_seen, [1.0] as Array[float])
	assert_eq(once.state, GameplayAbilityTask.State.SUCCEEDED)
	assert_eq(magnitudes, [2.0, 1.0] as Array[float])
	if readings.size() == 2:
		assert_true(readings[0].instigator_tags.has(AFTER_TAG))
		assert_true(readings[1].instigator_tags.has(BEFORE_TAG))
		assert_false(readings[1].instigator_tags.has(AFTER_TAG))


class UncopyablePayload extends GameplayEffectContextPayload:
	func create_application_copy() -> GameplayEffectContextPayload:
		return null


func test_invalid_and_uncopyable_events_are_refused_before_any_delivery() -> void:
	var listener: GameplayAbilitySpec = _listening()
	var waiter: GameplayAbility = _called().per_actor_instance
	var task: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_events(REACTS_TO)
	watch_signals(asc)
	assert_false(asc.try_send_gameplay_event(null))
	var empty: GameplayEventData = _blow(1.0)
	empty.event_tag = &""
	assert_false(asc.try_send_gameplay_event(empty))
	var broken: GameplayEventData = _blow(2.0)
	broken.context = GameplayEffectContext.new(fixture.owner)
	broken.context.add_payload(UncopyablePayload.new())
	assert_false(asc.try_send_gameplay_event(broken))
	assert_null(task.matched_event)
	assert_null(listener.per_actor_instance.get_activation_event())
	assert_signal_not_emitted(asc, "gameplay_event_received")


func test_unowned_and_freed_event_actors_have_safe_empty_readings() -> void:
	var listener: GameplayAbilitySpec = _listening()
	var actor: Node = Node.new()
	var sent: GameplayEventData = _blow(1.0)
	sent.instigator = actor
	sent.target = actor
	assert_true(asc.try_send_gameplay_event(sent))
	var first: GameplayEventData = listener.per_actor_instance.get_activation_event()
	assert_not_null(first)
	if first != null:
		assert_eq(first.instigator, actor)
		assert_true(first.instigator_tags.is_empty())
	actor.free()
	sent.magnitude = 2.0
	sent.instigator_tags_captured = false
	sent.target_tags_captured = false
	assert_true(asc.try_send_gameplay_event(sent))
	var second: GameplayEventData = listener.per_actor_instance.get_activation_event()
	assert_not_null(second)
	if second != null:
		assert_null(second.instigator)
		assert_null(second.target)
		assert_true(second.instigator_tags.is_empty())
		assert_true(second.target_tags.is_empty())


func test_cross_asc_waiters_get_independent_readings_before_public_mutation() -> void:
	var source: ASCFixture = Fixture.create("ExternalEmitter")
	add_child_autofree(source.owner)
	source.asc.add_tag(BEFORE_TAG)
	var waiter: GameplayAbility = _called().per_actor_instance
	source.asc.gameplay_event_received.connect(func(event: GameplayEventData) -> void:
		event.magnitude = -1.0
		event.instigator_tags.clear()
	)
	var first: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_events(REACTS_TO, false, source.asc)
	var second: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_events(REACTS_TO, false, source.asc)
	first.event_received.connect(func(event: GameplayEventData) -> void:
		event.magnitude = 99.0
		event.instigator_tags.clear()
	)
	var received: Array[float] = []
	second.event_received.connect(func(event: GameplayEventData) -> void: received.append(event.magnitude))
	var sent: GameplayEventData = _blow(7.0)
	sent.instigator = source.owner
	sent.target = source.owner
	assert_true(source.asc.try_send_gameplay_event(sent))
	assert_eq(received, [7.0] as Array[float])
	assert_not_null(second.matched_event)
	if second.matched_event != null:
		assert_true(second.matched_event.instigator_tags.has(BEFORE_TAG))
	first.cancel(GameplayAbilityTask.CancelReason.MANUAL)
	second.cancel(GameplayAbilityTask.CancelReason.MANUAL)
	assert_false(source.asc.events.has_external_task(first))
	assert_false(source.asc.events.has_external_task(second))
	source.asc.send_gameplay_event(_blow(8.0))
	assert_eq(received, [7.0] as Array[float])


func test_external_subscription_releases_when_the_source_disposes_first() -> void:
	var source: ASCFixture = Fixture.create("RetiringEmitter")
	add_child_autofree(source.owner)
	var waiter: GameplayAbility = _called().per_actor_instance
	var task: AbilityTaskWaitGameplayEvent = waiter.wait_gameplay_events(REACTS_TO, false, source.asc)
	assert_true(source.asc.events.has_external_task(task))
	source.asc.dispose()
	assert_false(source.asc.events.has_external_task(task))
	task.cancel(GameplayAbilityTask.CancelReason.MANUAL)
	assert_true(task.is_finished())

func test_activation_context_readers_cannot_rewrite_the_canonical_capture() -> void:
	var spec: GameplayAbilitySpec = _listening()
	var event: GameplayEventData = _blow(19.0)
	event.context = GameplayEffectContext.new(fixture.owner)
	event.context.target_data = GameplayAbilityTargetData.new()
	event.context.target_data.append_node(fixture.owner)
	asc.send_gameplay_event(event)
	var instance: GameplayAbility = spec.per_actor_instance
	var first: GameplayEventData = instance.get_activation_event()
	first.magnitude = 99.0
	first.context.target_data.clear()
	var second: GameplayEventData = instance.get_activation_event()
	assert_eq(second.magnitude, 19.0)
	assert_eq(second.context.target_data.get_target_nodes(), [fixture.owner] as Array[Node])
	assert_not_same(first, second)
