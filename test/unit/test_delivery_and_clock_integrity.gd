## Deterministic delivery and captured clock policy regressions.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Factory = preload("res://test/fixtures/test_effect_factory.gd")
const Fixture = preload("res://test/fixtures/asc_fixture.gd")


class DelayedExchange extends GameplayNetExchangePort:
	var clock: int = 0
	var visibility: int = 1
	var current: GameplayNetState = GameplayNetState.snapshot()
	var sent: Array[GameplayNetMessage] = []

	func is_authority() -> bool:
		return true

	func requires_ack() -> bool:
		return true

	func monotonic_msec() -> int:
		return clock

	func visibility_for(_id: GameplayNetEntityId, _peer: int) -> int:
		return visibility

	func snapshot_for(_id: GameplayNetEntityId, _peer: int) -> GameplayNetState:
		return current.copied()

	func publish(message: GameplayNetMessage) -> bool:
		sent.append(message)
		return true


func test_high_rtt_retries_preserve_sequence_and_coalesce_latest_reading() -> void:
	var exchange: DelayedExchange = DelayedExchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	var entity: GameplayNetEntityId = GameplayNetEntityId.of(19)
	exchange.current.attributes[&"Mana"] = 10.0
	var first: GameplayNetMessage = runtime.snapshot_for(entity, 2)
	for poll: int in 100:
		exchange.clock += 10
		exchange.current.attributes[&"Mana"] = 11.0 + float(poll)
		var retry: GameplayNetMessage = runtime.delta_for(entity, 2)
		if retry != null:
			assert_eq(retry.sequence, first.sequence)
			assert_eq(retry.kind, GameplayNetMessage.Kind.STATE_SNAPSHOT)
			assert_eq(retry.state.attributes[&"Mana"], 10.0)
	assert_eq(exchange.sent.size(), 3)
	assert_true(runtime.acknowledge(first, 2))
	var latest: GameplayNetMessage = runtime.delta_for(entity, 2)
	assert_eq(latest.kind, GameplayNetMessage.Kind.STATE_DELTA)
	assert_eq(latest.baseline_sequence, first.sequence)
	assert_eq(latest.state.attributes[&"Mana"], 110.0)
	assert_gt(latest.sequence, first.sequence)
	assert_false(runtime.acknowledge(first, 2))


func test_visibility_change_invalidates_pending_and_confirmed_readings() -> void:
	var exchange: DelayedExchange = DelayedExchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	var entity: GameplayNetEntityId = GameplayNetEntityId.of(19)
	exchange.current.running_abilities = [123]
	var private_reading: GameplayNetMessage = runtime.snapshot_for(entity, 2)
	exchange.visibility = 2
	exchange.current.running_abilities.clear()
	assert_false(runtime.acknowledge(private_reading, 2))
	var public_reading: GameplayNetMessage = runtime.delta_for(entity, 2)
	assert_eq(public_reading.kind, GameplayNetMessage.Kind.STATE_SNAPSHOT)
	assert_true(public_reading.state.running_abilities.is_empty())
	assert_gt(public_reading.sequence, private_reading.sequence)
	assert_true(runtime.acknowledge(public_reading, 2))
	exchange.visibility = 3
	var fresh: GameplayNetMessage = runtime.delta_for(entity, 2)
	assert_eq(fresh.kind, GameplayNetMessage.Kind.STATE_SNAPSHOT)
	assert_gt(fresh.sequence, public_reading.sequence)
	runtime.forget_peer(2)
	assert_false(runtime.acknowledge(fresh, 2))


func test_active_lifetime_is_not_rewritten_by_editing_authoring() -> void:
	var fixture: ASCFixture = Fixture.create("Clock")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	var definition: GameplayEffect = Factory.duration([], 2.0)
	var active: ActiveGameplayEffect = Factory.apply(fixture.asc, definition)
	var handle: GameplayEffectHandle = active.handle
	definition.policy = GameplayEffect.DurationPolicy.INFINITE
	definition.duration = 999.0
	assert_same(active.get_effect_def(), definition)
	assert_eq(active.duration_policy(), GameplayEffectTimingState.Policy.DURATION)
	assert_eq(fixture.asc.effects.handles.duration_remaining(handle), 2.0)
	fixture.asc.scheduler.advance_time(2.0)
	assert_null(fixture.asc.get_active_effect(handle))
	var next_effect: ActiveGameplayEffect = Factory.apply(fixture.asc, definition)
	assert_eq(next_effect.duration_policy(), GameplayEffectTimingState.Policy.INFINITE)


func test_turn_clock_rules_are_captured_separately_from_runtime_turns() -> void:
	var definition: GameplayEffect = Factory.turn_based([], 4)
	definition.tick_on_turn_start = false
	definition.period_inhibition_policy = GameplayEffect.PeriodInhibitionPolicy.RESET_PERIOD_ON_UNINHIBIT
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(definition)
	var active: ActiveGameplayEffect = ActiveGameplayEffect.new(spec, 1)
	definition.duration_turns = 99
	definition.tick_on_turn_start = true
	definition.period_inhibition_policy = GameplayEffect.PeriodInhibitionPolicy.SKIP_MISSED_TICKS
	spec.remaining_turns = 2
	assert_eq(active.turns_remaining(), 2)
	assert_eq(active.clock_rules().initial_turns(), 4)
	assert_false(active.clock_rules().ticks_on_turn_start())
	assert_eq(active.clock_rules().inhibition_policy(), GameplayEffectClockRules.Inhibition.RESET_PERIOD_ON_UNINHIBIT)


class UnacknowledgedExchange extends DelayedExchange:
	func requires_ack() -> bool:
		return false


func test_same_recovery_ticket_can_retry_a_lost_unacknowledged_response() -> void:
	var exchange: UnacknowledgedExchange = UnacknowledgedExchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	var request: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_RESYNC, GameplayNetEntityId.of(19))
	request.resync_ticket = 7
	assert_true(runtime.honour_resync(request, 2))
	assert_eq(exchange.sent.size(), 1)
	exchange.clock += GameplayNetStateRuntime.RETRY_MSEC
	assert_true(runtime.honour_resync(request, 2))
	assert_eq(exchange.sent.size(), 2)
	if exchange.sent.size() == 2:
		assert_eq(exchange.sent[1].resync_ticket, request.resync_ticket)
		assert_gt(exchange.sent[1].sequence, exchange.sent[0].sequence)
		assert_eq(exchange.sent[1].to_peer, 2)


func test_idle_poll_retries_the_same_correlated_pending_reading() -> void:
	var exchange: DelayedExchange = DelayedExchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	var request: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_RESYNC, GameplayNetEntityId.of(20))
	request.resync_ticket = 8
	assert_true(runtime.honour_resync(request, 3))
	exchange.clock += GameplayNetStateRuntime.RETRY_MSEC
	runtime.poll_recovery()
	assert_eq(exchange.sent.size(), 2)
	if exchange.sent.size() == 2:
		assert_eq(exchange.sent[1].sequence, exchange.sent[0].sequence)
		assert_eq(exchange.sent[1].resync_ticket, request.resync_ticket)
		assert_true(runtime.acknowledge(exchange.sent[1], 3))
	exchange.clock += GameplayNetStateRuntime.RETRY_MSEC
	runtime.poll_recovery()
	assert_eq(exchange.sent.size(), 2, "ACK settles idle retry")
	assert_true(runtime.honour_resync(request, 3), "duplicate settled request")
	assert_eq(exchange.sent.size(), 2, "a completed ticket cannot restart delivery")
