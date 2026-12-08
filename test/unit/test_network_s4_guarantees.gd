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
