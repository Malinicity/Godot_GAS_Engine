## The numeric trace has stable, bounded, detached readings.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


func test_network_spans_preserve_local_causality_and_wire_identity() -> void:
	var runtime: GameplayNetworkRuntime = GameplayNetworkRuntime.new()
	var outer: GameplayIngressLedger = GameplayIngressLedger.new()
	outer.bind_owner(91)
	var parent: GameplayIngressLedger.Span = outer.begin(GameplayIngressLedger.Kind.EVENT)
	var message: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.GENERIC_CONFIRM, GameplayNetEntityId.of(123))
	message.sequence = 17
	runtime.receive_from_peer(message, 2)
	outer.finish(parent, true)
	var rows: Array[GameplayIngressLedger.Span] = runtime.causal_trace.recent()
	assert_eq(rows.size(), 1)
	if rows.size() == 1:
		var row: GameplayIngressLedger.Span = rows[0]
		assert_eq(row.parent_id, parent.id)
		assert_eq(row.network_entity, 123)
		assert_eq(row.packet_sequence, 17)
		assert_eq(row.network_peer, 2)
		assert_gte(row.finished_usec, row.started_usec)
		row.network_entity = -1
		assert_eq(runtime.causal_trace.recent()[0].network_entity, 123)
	assert_eq(GameplayIngressLedger.active_id(), 0)
	for _step: int in range(GameplayIngressLedger.CAPACITY + 9):
		runtime.receive_packet(PackedByteArray(), 2)
	rows = runtime.causal_trace.recent()
	assert_eq(rows.size(), GameplayIngressLedger.CAPACITY)
	for row: GameplayIngressLedger.Span in rows:
		assert_eq(row.kind, GameplayIngressLedger.Kind.NETWORK_DECODE_REFUSED)
		assert_false(row.accepted)
	runtime.dispose()
