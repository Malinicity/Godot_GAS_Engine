## Adversarial acceptance for strict network sessions and semantic intents.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")

var _runtime: GameplayNetworkRuntime = null


func after_each() -> void:
	if _runtime != null:
		_runtime.dispose()
		_runtime = null


func _request(id: GameplayNetEntityId, definition: GameplayNetDefinitionId, key: int, sequence: int) -> GameplayNetMessage:
	var message: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.ACTIVATION_REQUEST, id)
	message.definition = definition
	message.prediction_key = GameplayPredictionKey.of(2, key)
	message.sequence = sequence
	return message


func test_effective_grant_and_semantic_retry_are_required() -> void:
	_runtime = GameplayNetworkRuntime.new()
	_runtime.role = GameplayNetAuthority.Role.AUTHORITY
	_runtime.peer = 1
	assert_true(_runtime.enable_strict_authority())
	var fixture: ASCFixture = Fixture.create("StrictAuthority")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	var id: GameplayNetEntityId = GameplayNetEntityId.of(1)
	assert_true(_runtime.attach(fixture.asc, id, 2))
	var scene: PackedScene = AbilityFactory.net_ability(GameplayAbility.NetExecutionPolicy.LOCAL_PREDICTED, "res://test_only/s4_effective.tscn")
	var definition: GameplayNetDefinitionId = _runtime.registry.register_definition(scene)
	assert_false(_runtime.receive_from_peer(_request(id, definition, 1, 1), 2))
	var handle: GameplayAbilityHandle = fixture.asc.give_ability(scene)
	assert_false(_runtime.receive_from_peer(_request(id, definition, 1, 2), 2), "refused intent cannot become a new grant")
	assert_true(_runtime.receive_from_peer(_request(id, definition, 2, 3), 2))
	var spec: GameplayAbilitySpec = fixture.asc.ability_runtime.get_spec(handle)
	assert_not_null(spec)
	if spec == null:
		return
	var instance: ProbeAbility = spec.per_actor_instance as ProbeAbility
	assert_not_null(instance)
	if instance == null:
		return
	assert_eq(instance.activations, 1)
	assert_true(_runtime.receive_from_peer(_request(id, definition, 2, 4), 2))
	assert_eq(instance.activations, 1, "new packet sequence must not start the same semantic intent twice")
	assert_true(_runtime.registry.set_owner(id, 3))
	assert_false(_runtime.receive_from_peer(_request(id, definition, 3, 5), 2))
	assert_true(_runtime.registry.set_owner(id, 2))
	assert_false(_runtime.receive_from_peer(_request(id, definition, 3, 6), 2), "ownership transfer must not revive an already denied intent")
	assert_eq(instance.activations, 1)


func _handshake(server: GameplayNetSessionEnvelope, client: GameplayNetSessionEnvelope) -> void:
	var hello: PackedByteArray = client.client_hello(1, 0)
	var challenge: PackedByteArray = server.read(2, true, hello).reply
	var proof: PackedByteArray = client.read(1, false, challenge).reply
	var ready: PackedByteArray = server.read(2, true, proof).reply
	assert_true(client.read(1, false, ready).established)
	assert_true(server.ready(2))
	assert_true(client.ready(1))


func test_old_connection_packets_cannot_enter_new_session() -> void:
	var server: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	var client: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	_handshake(server, client)
	var payload: PackedByteArray = PackedByteArray([9, 8, 7])
	var old_packet: PackedByteArray = client.wrap(1, payload)
	assert_eq(server.read(2, true, old_packet).payload, payload)
	server.forget(2)
	client.forget(1)
	_handshake(server, client)
	assert_true(server.read(2, true, old_packet).payload.is_empty())
	assert_eq(server.read(2, true, client.wrap(1, payload)).payload, payload)


func test_lost_handshake_answer_can_be_retried() -> void:
	var server: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	var client: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	var hello: PackedByteArray = client.client_hello(1, 0)
	var challenge: PackedByteArray = server.read(2, true, hello).reply
	var proof: PackedByteArray = client.read(1, false, challenge).reply
	server.read(2, true, proof)
	var retry: PackedByteArray = client.client_hello(1, GameplayNetSessionEnvelope.RETRY_MSEC)
	var repeated_proof: PackedByteArray = client.read(1, false, server.read(2, true, retry).reply).reply
	assert_true(client.read(1, false, server.read(2, true, repeated_proof).reply).established)
	assert_true(client.ready(1))


func test_pending_intent_retry_expiration_and_answer_binding() -> void:
	var pending: GameplayNetPendingIntents = GameplayNetPendingIntents.new()
	var id: GameplayNetEntityId = GameplayNetEntityId.of(1)
	var definition: GameplayNetDefinitionId = GameplayNetDefinitionId.from_wire(7)
	var request: GameplayNetMessage = _request(id, definition, 1, 1)
	assert_true(pending.admit(request, 2, 0))
	assert_true(pending.retries(499).is_empty())
	var retry: Array[GameplayNetMessage] = pending.retries(500)
	assert_eq(retry.size(), 1)
	if not retry.is_empty():
		assert_eq(retry[0].prediction_key.value, 1)
	assert_false(pending.matches_answer(_request(id, GameplayNetDefinitionId.from_wire(8), 1, 2)))
	assert_eq(pending.expired(10000).size(), 1)
	assert_true(pending.expired(10001).is_empty())
	assert_false(pending.consume_answer(request))


func test_materialized_state_is_bounded_after_delta_merge() -> void:
	var state: GameplayNetState = GameplayNetState.snapshot()
	for i: int in range(1023):
		state.attributes[StringName("attribute_%d" % i)] = 1.0
	assert_true(state.fits_limits())
	var change: GameplayNetState = GameplayNetState.delta()
	change.attributes[&"overflow"] = 2.0
	assert_true(change.fits_limits())
	var merged: GameplayNetState = GameplayNetState.merge_readings(state, change)
	assert_false(merged.fits_limits())

func test_stale_hello_cannot_pin_a_reused_peer_forever() -> void:
	var server: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	var old_client: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	var fresh_client: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	var stale_hello: PackedByteArray = old_client.client_hello(1, 0)
	var stale_challenge: PackedByteArray = server.read(2, true, stale_hello, 0).reply
	var stale_proof: PackedByteArray = old_client.read(1, false, stale_challenge, 0).reply
	var fresh_hello: PackedByteArray = fresh_client.client_hello(1, 0)
	assert_true(server.read(2, true, fresh_hello, 1).reply.is_empty())
	var deadline: int = GameplayNetSessionEnvelope.CHALLENGE_MSEC
	var fresh_challenge: PackedByteArray = server.read(2, true, fresh_hello, deadline).reply
	assert_false(fresh_challenge.is_empty())
	assert_false(server.read(2, true, stale_proof, deadline).established)
	var fresh_proof: PackedByteArray = fresh_client.read(1, false, fresh_challenge, deadline).reply
	var ready: PackedByteArray = server.read(2, true, fresh_proof, deadline).reply
	assert_true(fresh_client.read(1, false, ready, deadline).established)
	assert_true(server.read(2, true, stale_hello, deadline + 1).reply.is_empty())
	assert_true(server.ready(2))


func test_retry_budget_rotates_under_continuous_due_work() -> void:
	var pending: GameplayNetPendingIntents = GameplayNetPendingIntents.new()
	var id: GameplayNetEntityId = GameplayNetEntityId.of(1)
	var definition: GameplayNetDefinitionId = GameplayNetDefinitionId.from_wire(7)
	for key: int in range(1, GameplayNetPendingIntents.CAPACITY + 1):
		assert_true(pending.admit(_request(id, definition, key, key), 2, 0))
	var visited: Dictionary[int, bool] = {}
	for step: int in range(1, 5):
		var retry: Array[GameplayNetMessage] = pending.retries(step * GameplayNetPendingIntents.RETRY_MSEC)
		assert_eq(retry.size(), GameplayNetPendingIntents.RETRY_BUDGET)
		for message: GameplayNetMessage in retry:
			visited[message.prediction_key.value] = true
	assert_eq(visited.size(), GameplayNetPendingIntents.CAPACITY)


func _reply(asked: GameplayNetMessage, kind: GameplayNetMessage.Kind, run: int, sequence: int) -> GameplayNetMessage:
	var message: GameplayNetMessage = GameplayNetMessage.of(kind, asked.entity)
	message.definition = asked.definition
	message.prediction_key = asked.prediction_key
	message.activation = GameplayNetActivationId.of(asked.entity, run)
	message.sequence = sequence
	return message


func test_terminal_receipt_is_independent_and_correlated() -> void:
	_runtime = GameplayNetworkRuntime.new()
	_runtime.role = GameplayNetAuthority.Role.CLIENT
	_runtime.peer = 2
	assert_true(_runtime.enable_strict_authority())
	var fixture: ASCFixture = Fixture.create("TerminalClient")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	var id: GameplayNetEntityId = GameplayNetEntityId.of(1)
	assert_true(_runtime.attach(fixture.asc, id, 2))
	var definition: GameplayNetDefinitionId = GameplayNetDefinitionId.from_wire(7)
	var admissions: Array[bool] = []
	var terminals: Array[bool] = []
	_runtime.activation_answered.connect(func(_key: GameplayPredictionKey, _run: GameplayNetActivationId, accepted: bool) -> void: admissions.append(accepted))
	_runtime.activation_terminal.connect(func(_key: GameplayPredictionKey, _run: GameplayNetActivationId, succeeded: bool) -> void: terminals.append(succeeded))
	var asked: GameplayNetMessage = _request(id, definition, 1, 1)
	assert_true(_runtime.publish(asked))
	assert_true(_runtime.receive_from_peer(_reply(asked, GameplayNetMessage.Kind.ACTIVATION_CONFIRM, 9, 1), 1))
	assert_eq(admissions.size(), 1)
	assert_true(terminals.is_empty())
	assert_eq(_runtime.pending_intents.size(), 1)
	assert_false(_runtime.receive_from_peer(_reply(asked, GameplayNetMessage.Kind.ACTIVATION_FINISHED, 8, 2), 1))
	assert_true(_runtime.receive_from_peer(_reply(asked, GameplayNetMessage.Kind.ACTIVATION_CONFIRM, 9, 3), 1))
	assert_eq(admissions.size(), 1)
	var cancelled: GameplayNetMessage = _reply(asked, GameplayNetMessage.Kind.ACTIVATION_CANCELLED, 9, 4)
	var wire: PackedByteArray = GameplayNetCodec.encode(cancelled)
	var decoded: GameplayNetMessage = GameplayNetCodec.decode(wire)
	assert_not_null(decoded)
	if decoded == null:
		return
	assert_true(_runtime.receive_from_peer(decoded, 1))
	assert_eq(terminals.size(), 1)
	assert_eq(terminals[0], false)
	assert_eq(_runtime.pending_intents.size(), 0)
	assert_false(_runtime.receive_from_peer(_reply(asked, GameplayNetMessage.Kind.ACTIVATION_CANCELLED, 9, 5), 1))
	var later: GameplayNetMessage = _request(id, definition, 2, 6)
	assert_true(_runtime.publish(later))
	assert_true(_runtime.receive_from_peer(_reply(later, GameplayNetMessage.Kind.ACTIVATION_FINISHED, 10, 7), 1), "terminal may arrive before admission")
	assert_eq(admissions.size(), 2)
	assert_eq(terminals.size(), 2)
	assert_eq(terminals[1], true)
	assert_false(_runtime.receive_from_peer(_reply(later, GameplayNetMessage.Kind.ACTIVATION_CONFIRM, 10, 8), 1))


func test_authority_reports_actual_cancelled_execution_on_retry() -> void:
	_runtime = GameplayNetworkRuntime.new()
	_runtime.role = GameplayNetAuthority.Role.AUTHORITY
	_runtime.peer = 1
	assert_true(_runtime.enable_strict_authority())
	var fixture: ASCFixture = Fixture.create("TerminalAuthority")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	var id: GameplayNetEntityId = GameplayNetEntityId.of(1)
	assert_true(_runtime.attach(fixture.asc, id, 2))
	var scene: PackedScene = AbilityFactory.net_ability(GameplayAbility.NetExecutionPolicy.LOCAL_PREDICTED, "res://test_only/s4_terminal.tscn")
	var definition: GameplayNetDefinitionId = _runtime.registry.register_definition(scene)
	var handle: GameplayAbilityHandle = fixture.asc.give_ability(scene)
	var spec: GameplayAbilitySpec = fixture.asc.get_ability_spec(handle)
	assert_not_null(spec)
	if spec == null:
		return
	var instance: ProbeAbility = spec.per_actor_instance as ProbeAbility
	assert_not_null(instance)
	if instance == null:
		return
	instance.channels = true
	instance.succeeds = false
	var replies: Array[GameplayNetMessage.Kind] = []
	_runtime.message_ready.connect(func(message: GameplayNetMessage) -> void: replies.append(message.kind))
	assert_true(_runtime.receive_from_peer(_request(id, definition, 1, 1), 2))
	assert_true(replies.has(GameplayNetMessage.Kind.ACTIVATION_CONFIRM))
	assert_false(replies.has(GameplayNetMessage.Kind.ACTIVATION_CANCELLED))
	instance.channel_gate.emit()
	await get_tree().process_frame
	assert_true(_runtime.receive_from_peer(_request(id, definition, 1, 2), 2))
	assert_true(replies.has(GameplayNetMessage.Kind.ACTIVATION_CANCELLED))
	assert_eq(instance.activations, 1)

func test_session_data_budget_is_per_connection_and_recovers() -> void:
	var server: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	var client: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
	_handshake(server, client)
	var packet: PackedByteArray = client.wrap(1, PackedByteArray([1]))
	var now: int = Time.get_ticks_msec()
	for _index: int in range(GameplayNetSessionEnvelope.MAX_DATA_PACKETS):
		assert_false(server.read(2, true, packet, now).payload.is_empty())
	assert_true(server.read(2, true, packet, now).payload.is_empty())
	assert_false(server.read(2, true, packet, now + GameplayNetSessionEnvelope.DATA_WINDOW_MSEC).payload.is_empty())

# A deterministic clock isolates the ACK/ownership interleaving from UDP timing.
class ProjectionExchange extends GameplayNetExchangePort:
	var visibility: int = 1
	var clock: int = 0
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
		var reading: GameplayNetState = GameplayNetState.snapshot()
		if visibility == 1:
			reading.effects.append(GameplayNetEffectState.of(1, 7))
		return reading

	func publish(message: GameplayNetMessage) -> bool:
		sent.append(message)
		return true


func test_old_visibility_ack_does_not_erase_projection_refresh() -> void:
	var exchange: ProjectionExchange = ProjectionExchange.new()
	var state: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	state.exchange = exchange
	var entity: GameplayNetEntityId = GameplayNetEntityId.of(71)
	var request: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_RESYNC, entity)
	request.resync_ticket = 7
	assert_true(state.honour_resync(request, 2))
	assert_eq(exchange.sent.size(), 1)
	if exchange.sent.is_empty():
		return
	var original: GameplayNetMessage = exchange.sent[0]
	assert_eq(original.state.effects.size(), 1)
	var ack: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_ACK, entity)
	ack.sequence = original.sequence
	exchange.visibility = 0
	assert_false(state.acknowledge(ack, 2), "old visibility cannot become a baseline")
	state.poll_recovery()
	assert_eq(exchange.sent.size(), 2, "late ACK cannot erase the recipient stream")
	if exchange.sent.size() < 2:
		return
	var refreshed: GameplayNetMessage = exchange.sent[1]
	assert_eq(refreshed.kind, GameplayNetMessage.Kind.STATE_SNAPSHOT)
	assert_eq(refreshed.resync_ticket, 0, "already received recovery must not be reused")
	assert_eq(refreshed.state.effects.size(), 0)
	assert_gt(refreshed.sequence, original.sequence)
	assert_false(state.acknowledge(ack, 2), "duplicate stale ACK cannot replace the new pending reading")
	ack.sequence = refreshed.sequence
	assert_true(state.acknowledge(ack, 2))

func test_native_prediction_reserves_before_write_and_refunds_at_capacity() -> void:
	_runtime = GameplayNetworkRuntime.new()
	_runtime.role = GameplayNetAuthority.Role.CLIENT
	_runtime.peer = 2
	assert_true(_runtime.enable_strict_authority())
	var fixture: ASCFixture = Fixture.create("BoundedPrediction")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	var id: GameplayNetEntityId = GameplayNetEntityId.of(51)
	assert_true(_runtime.attach(fixture.asc, id, 2))
	fixture.set_base(&"health", 70.0)
	var journal: GameplayPredictionJournal = _runtime.journal
	var key: GameplayPredictionKey = journal.next_key(2)
	assert_true(journal.open_window(key, id))
	for index: int in GameplayPredictionJournal.MAX_ENTITY_OPERATIONS:
		var wanted: float = 69.0 if index % 2 == 0 else 70.0
		var operation: GameplayPredictionOperation = GameplayPredictionOperation.predict_base(key, fixture.asc, &"health", wanted)
		assert_not_null(operation)
		journal.record(operation)
	assert_eq(journal.size(), GameplayPredictionJournal.MAX_ENTITY_OPERATIONS)
	assert_null(GameplayPredictionOperation.predict_base(key, fixture.asc, &"health", 55.0))
	assert_null(GameplayPredictionOperation.predict_cost(key, fixture.asc, &"health", 5.0))
	assert_almost_eq(fixture.base_of(&"health"), 70.0, 0.01)
	assert_eq(journal.reject(key, fixture.asc), GameplayPredictionJournal.MAX_ENTITY_OPERATIONS)
	assert_almost_eq(fixture.base_of(&"health"), 70.0, 0.01)
	assert_true(journal.is_empty())
	var next: GameplayPredictionKey = journal.next_key(2)
	assert_true(journal.open_window(next, id))
	assert_not_null(GameplayPredictionOperation.predict_cost(next, fixture.asc, &"health", 5.0))
	assert_eq(journal.reject(next, fixture.asc), 1)
	assert_almost_eq(fixture.base_of(&"health"), 70.0, 0.01)


class BudgetTarget extends GameplayPredictionReversalPort:
	func is_available() -> bool:
		return true


func _budget_receipt(key: GameplayPredictionKey) -> GameplayPredictionOperation:
	return GameplayPredictionOperation.cost(key, &"health", 1.0)


func test_global_prediction_capacity_and_deterministic_release() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	journal.strict_reservations = true
	var target: BudgetTarget = BudgetTarget.new()
	var keys: Array[GameplayPredictionKey] = []
	var entities: int = ceili(float(GameplayPredictionJournal.MAX_OPERATIONS) / float(GameplayPredictionJournal.MAX_ENTITY_OPERATIONS))
	for index: int in range(entities):
		var id: GameplayNetEntityId = GameplayNetEntityId.of(index + 1)
		var key: GameplayPredictionKey = journal.next_key(2)
		keys.append(key)
		assert_true(journal.open_window(key, id))
		for _slot: int in GameplayPredictionJournal.MAX_ENTITY_OPERATIONS:
			var receipt: GameplayPredictionOperation = journal.transact(key, id, target, _budget_receipt)
			if receipt == null:
				fail_test("capacity refused before the defined limit")
				return
	assert_eq(journal.size(), GameplayPredictionJournal.MAX_OPERATIONS)
	var extra: GameplayNetEntityId = GameplayNetEntityId.of(entities + 1)
	assert_false(journal.open_window(journal.next_key(2), extra))
	assert_eq(journal.accept(keys[0]), GameplayPredictionJournal.MAX_ENTITY_OPERATIONS)
	assert_true(journal.open_window(journal.next_key(2), extra))
	journal.clear()
	assert_true(journal.is_empty())
	assert_true(journal.has_capacity(extra.value))


func test_reservation_reentry_and_cancel_before_commit() -> void:
	_runtime = GameplayNetworkRuntime.new()
	_runtime.role = GameplayNetAuthority.Role.CLIENT
	_runtime.peer = 2
	assert_true(_runtime.enable_strict_authority())
	var fixture: ASCFixture = Fixture.create("ReentrantPrediction")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	var id: GameplayNetEntityId = GameplayNetEntityId.of(52)
	assert_true(_runtime.attach(fixture.asc, id, 2))
	fixture.set_base(&"health", 70.0)
	var journal: GameplayPredictionJournal = _runtime.journal
	var key: GameplayPredictionKey = journal.next_key(2)
	assert_true(journal.open_window(key, id))
	var result: GameplayPredictionOperation = journal.transact(key, id, GodotPredictionReversal.new(fixture.asc), func(reserved: GameplayPredictionKey) -> GameplayPredictionOperation:
		assert_null(GameplayPredictionOperation.predict_cost(reserved, fixture.asc, &"health", 2.0))
		assert_eq(journal.accept(reserved), 0)
		assert_almost_eq(fixture.base_of(&"health"), 70.0, 0.01)
		var receipt: GameplayPredictionOperation = GameplayPredictionOperation._predict_base(reserved, fixture.asc, &"health", 65.0, GameplayPredictionOperation.Kind.COST)
		journal.abort_active()
		return receipt
	)
	assert_null(result)
	assert_true(journal.is_empty())
	assert_false(journal.is_mutating())
	assert_almost_eq(fixture.base_of(&"health"), 70.0, 0.01)
	assert_not_null(GameplayPredictionOperation.predict_cost(key, fixture.asc, &"health", 5.0))
	assert_eq(journal.reject(key, fixture.asc), 1)
	assert_almost_eq(fixture.base_of(&"health"), 70.0, 0.01)


## A malformed producer which made no mutation cannot strand the reservation.
func test_invalid_producer_result_releases_reservation() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	journal.strict_reservations = true
	var target: BudgetTarget = BudgetTarget.new()
	var id: GameplayNetEntityId = GameplayNetEntityId.of(1)
	var key: GameplayPredictionKey = journal.next_key(2)
	assert_true(journal.open_window(key, id))
	var scalar: GameplayPredictionOperation = journal.transact(key, id, target, func(_reserved: GameplayPredictionKey) -> int:
		return 7
	)
	assert_null(scalar)
	assert_false(journal.is_mutating())
	assert_true(journal.is_empty())
	var unrelated: GameplayPredictionOperation = journal.transact(key, id, target, func(_reserved: GameplayPredictionKey) -> RefCounted:
		return RefCounted.new()
	)
	assert_null(unrelated)
	assert_false(journal.is_mutating())
	assert_true(journal.is_empty())
	assert_not_null(journal.transact(key, id, target, _budget_receipt))
	assert_eq(journal.size(), 1)
	assert_eq(journal.accept(key), 1)
	assert_true(journal.has_capacity(id.value))
