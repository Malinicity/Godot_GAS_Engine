## Regression tests for command receipts and checked replication admission.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


class CommandTarget extends GameplayCommandExecutionPort:
	var queue: GameplayAbilityCommandQueue = null
	var nested: GameplayAbilityCommandQueue.Receipt = null

	func entity_identity() -> int:
		return 9

	func is_available() -> bool:
		return true

	func send_self_event(_tag: StringName, _magnitude: float) -> bool:
		if nested == null:
			nested = queue.enqueue_self_event(&"Event.Nested")
		return true


class Replica extends GameplayReplicationEntityPort:
	var refuse_write: bool = false
	var ignore_tag: bool = false
	var writes: int = 0
	var tags: Dictionary[StringName, int] = {}

	func is_available() -> bool:
		return true

	func accepts_attribute(name: StringName) -> bool:
		return name == &"Mana"

	func write_attribute(
		_name: StringName, _has_base: bool, _base: float, _has_current: bool, _current: float
	) -> bool:
		writes += 1
		return not refuse_write

	func tag_names() -> Array[StringName]:
		return tags.keys()

	func tag_count(tag: StringName) -> int:
		return tags.get(tag, 0)

	func add_tag(tag: StringName) -> void:
		if not ignore_tag:
			tags[tag] = tag_count(tag) + 1

	func remove_tag(tag: StringName) -> void:
		if tag_count(tag) <= 1:
			tags.erase(tag)
		else:
			tags[tag] = tag_count(tag) - 1

	func apply_atomic(state: GameplayNetState, names: Array[StringName], desired: Dictionary[StringName, int]) -> bool:
		# Inject a refusal before exposing any mutation.
		if refuse_write and not names.is_empty():
			writes += 1
			return false
		if ignore_tag:
			for tag: StringName in desired:
				if tag_count(tag) != desired[tag]:
					return false
		for name: StringName in names:
			if not write_attribute(name, state.attributes.has(name), state.attributes[name] if state.attributes.has(name) else 0.0, state.current_attributes.has(name), state.current_attributes[name] if state.current_attributes.has(name) else 0.0):
				return false
		for tag: StringName in desired:
			if desired[tag] == 0:
				tags.erase(tag)
			else:
				tags[tag] = desired[tag]
		return true


class Exchange extends GameplayNetExchangePort:
	var replica: Replica = Replica.new()
	var sent: Array[GameplayNetMessage] = []
	var refused: int = 0
	var notified: int = 0

	func requires_ack() -> bool:
		return true

	func resolve_entity(_id: GameplayNetEntityId) -> GameplayReplicationEntityPort:
		return replica

	func publish(message: GameplayNetMessage) -> bool:
		sent.append(message)
		return true

	func refuse_state(_message: GameplayNetMessage, _reason: GameplayNetExchangePort.StateRefusal) -> void:
		refused += 1

	func notify_state(_entity: GameplayNetEntityId, _state: GameplayNetState) -> void:
		notified += 1


func _snapshot(sequence: int) -> GameplayNetMessage:
	var message: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.STATE_SNAPSHOT, GameplayNetEntityId.of(3)
	)
	message.sequence = sequence
	message.state = GameplayNetState.snapshot()
	message.state.attributes[&"Mana"] = 12.0
	return message


func test_receipt_public_mutation_cannot_corrupt_causal_trace() -> void:
	var queue: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
	var target: CommandTarget = CommandTarget.new()
	target.queue = queue
	var receipt: GameplayAbilityCommandQueue.Receipt = queue.enqueue_self_event(&"Event.First")
	var sequence: int = receipt.sequence
	receipt.sequence = 999
	receipt.kind = GameplayAbilityCommandQueue.Kind.REMOVE
	receipt.status = GameplayAbilityCommandQueue.Status.CANCELLED
	receipt.parent_sequence = 999
	receipt.activation_id = 999
	assert_eq(queue.flush_to(target), 1)
	assert_eq(receipt.sequence, sequence)
	assert_eq(receipt.kind, GameplayAbilityCommandQueue.Kind.SELF_EVENT)
	assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	assert_eq(receipt.activation_id, 0)
	assert_eq(target.nested.parent_sequence, sequence)
	assert_eq(queue.recent_trace()[0].sequence, sequence)
	receipt.status = GameplayAbilityCommandQueue.Status.REFUSED
	assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	queue.cancel_pending()
	assert_eq(target.nested.status, GameplayAbilityCommandQueue.Status.CANCELLED)
	target.queue = null


func test_failed_state_write_does_not_advance_sequence_notify_or_ack() -> void:
	var exchange: Exchange = Exchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	var message: GameplayNetMessage = _snapshot(1)
	exchange.replica.refuse_write = true
	assert_false(runtime.apply(message))
	assert_eq(exchange.refused, 1)
	assert_eq(exchange.notified, 0)
	assert_true(exchange.sent.is_empty())
	exchange.replica.refuse_write = false
	assert_true(runtime.apply(message))
	assert_eq(exchange.notified, 1)
	assert_eq(exchange.sent.size(), 1)
	if exchange.sent.is_empty():
		return
	assert_eq(exchange.sent[0].kind, GameplayNetMessage.Kind.STATE_ACK)
	assert_eq(exchange.sent[0].sequence, 1)
	assert_false(runtime.apply(message))
	assert_eq(exchange.sent.size(), 2, "retry re-ACKs without applying twice")
	assert_eq(exchange.notified, 1)
	assert_eq(exchange.replica.writes, 2, "only the failed and successful attempts wrote")


func test_invalid_attribute_and_tag_work_are_refused_before_writes() -> void:
	var target: Replica = Replica.new()
	var state: GameplayNetState = GameplayNetState.snapshot()
	state.attributes[&"Mana"] = 8.0
	state.attributes[&"Unknown"] = 3.0
	assert_false(GameplayReplicationUseCase.apply_to(state, target))
	assert_eq(target.writes, 0)
	state.attributes.erase(&"Unknown")
	state.tags[&"State.Over"] = GameplayNetState.MAX_TAG_COUNT + 1
	assert_false(GameplayReplicationUseCase.apply_to(state, target))
	assert_eq(target.writes, 0)
	state.tags.clear()
	target.tags[&"State.Existing"] = GameplayNetState.MAX_TAG_MUTATIONS + 1
	assert_false(GameplayReplicationUseCase.apply_to(state, target))
	assert_eq(target.writes, 0)


func test_refused_tag_write_does_not_report_success() -> void:
	var target: Replica = Replica.new()
	var state: GameplayNetState = GameplayNetState.delta()
	state.tags[&"State.New"] = 1
	target.ignore_tag = true
	assert_false(GameplayReplicationUseCase.apply_to(state, target))
	assert_eq(target.tag_count(&"State.New"), 0)


func test_wire_rejects_tag_count_above_limit_and_accepts_boundary() -> void:
	var state: GameplayNetState = GameplayNetState.snapshot()
	state.tags[&"State.Count"] = GameplayNetState.MAX_TAG_COUNT
	var writer: GameplayNetBitWriter = GameplayNetBitWriter.new()
	GameplayNetStateSerializer.write(writer, state)
	var bytes: PackedByteArray = writer.finish()
	assert_false(bytes.is_empty())
	var decoded: GameplayNetState = GameplayNetStateSerializer.read(GameplayNetBitReader.new(bytes))
	assert_not_null(decoded)
	if decoded != null:
		assert_eq(decoded.tags[&"State.Count"], GameplayNetState.MAX_TAG_COUNT)
	state.tags[&"State.Count"] += 1
	var invalid: GameplayNetBitWriter = GameplayNetBitWriter.new()
	GameplayNetStateSerializer.write(invalid, state)
	assert_true(invalid.finish().is_empty())
	var raw: GameplayNetBitWriter = GameplayNetBitWriter.new()
	raw.write_bool(false)
	raw.write_bits(1 << GameplayNetStateSerializer.Holds.TAGS, GameplayNetStateSerializer.HOLDS_BITS)
	raw.write_count(1, GameplayNetStateSerializer.MOST_ENTRIES)
	raw.write_name(&"State.Count")
	raw.write_packed(GameplayNetState.MAX_TAG_COUNT + 1)
	var reader: GameplayNetBitReader = GameplayNetBitReader.new(raw.finish())
	assert_null(GameplayNetStateSerializer.read(reader))
	assert_false(reader.is_ok())


func test_aggregate_tag_budget_is_checked_before_any_write() -> void:
	var target: Replica = Replica.new()
	var state: GameplayNetState = GameplayNetState.snapshot()
	state.attributes[&"Mana"] = 8.0
	for index: int in 9:
		state.tags[StringName("State.%d" % index)] = GameplayNetState.MAX_TAG_COUNT
	assert_false(GameplayReplicationUseCase.apply_to(state, target))
	assert_eq(target.writes, 0)
	assert_true(target.tags.is_empty())


func test_refused_atomic_tag_batch_does_not_attempt_attribute_write() -> void:
	var target: Replica = Replica.new()
	var state: GameplayNetState = GameplayNetState.delta()
	state.attributes[&"Mana"] = 8.0
	state.tags[&"State.New"] = 1
	target.ignore_tag = true
	assert_false(GameplayReplicationUseCase.apply_to(state, target))
	assert_eq(target.writes, 0)
	assert_true(target.tags.is_empty())


class RecoveryExchange extends Exchange:
	var clock: int = 0
	var runtime: GameplayNetStateRuntime = null
	var recover_on_notify: bool = false

	func can_request_reconciliation() -> bool:
		return true

	func monotonic_msec() -> int:
		return clock

	func notify_state(entity: GameplayNetEntityId, state: GameplayNetState) -> void:
		super.notify_state(entity, state)
		if recover_on_notify:
			recover_on_notify = false
			runtime.request_reconciliation(entity)


func test_failed_recovery_reading_rotates_ticket_without_recursive_publication() -> void:
	var exchange: RecoveryExchange = RecoveryExchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	var response: GameplayNetMessage = _snapshot(1)
	assert_true(runtime.request_reconciliation(response.entity))
	assert_eq(exchange.sent.size(), 1)
	response.resync_ticket = exchange.sent[0].resync_ticket
	exchange.replica.refuse_write = true
	assert_false(runtime.apply(response))
	assert_eq(exchange.sent.size(), 1, "no synchronous recovery loop")
	exchange.clock += GameplayNetStateRuntime.RETRY_MSEC
	runtime.poll_recovery()
	assert_eq(exchange.sent.size(), 2)
	if exchange.sent.size() != 2:
		return
	var replacement: GameplayNetMessage = _snapshot(2)
	replacement.resync_ticket = exchange.sent[1].resync_ticket
	assert_gt(replacement.resync_ticket, response.resync_ticket)
	exchange.replica.refuse_write = false
	assert_false(runtime.apply(response))
	assert_true(runtime.apply(replacement))
	assert_eq(exchange.notified, 1)
	assert_eq(exchange.sent[-1].kind, GameplayNetMessage.Kind.STATE_ACK)


func test_reconciliation_requested_during_publication_survives_commit() -> void:
	var exchange: RecoveryExchange = RecoveryExchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	exchange.runtime = runtime
	exchange.recover_on_notify = true
	var message: GameplayNetMessage = _snapshot(1)
	assert_true(runtime.apply(message))
	assert_true(exchange.sent.is_empty(), "defer recovery until publication unwinds")
	exchange.clock += GameplayNetStateRuntime.RETRY_MSEC
	runtime.poll_recovery()
	assert_eq(exchange.sent.size(), 1)
	if not exchange.sent.is_empty():
		assert_eq(exchange.sent[0].kind, GameplayNetMessage.Kind.STATE_RESYNC)
	exchange.runtime = null


class MultiRecoveryExchange extends RecoveryExchange:
	var other: Replica = Replica.new()
	var retire_other: bool = false

	func resolve_entity(id: GameplayNetEntityId) -> GameplayReplicationEntityPort:
		return replica if id.value == 3 else other

	func notify_state(entity: GameplayNetEntityId, state: GameplayNetState) -> void:
		super.notify_state(entity, state)
		if retire_other:
			retire_other = false
			runtime.forget(GameplayNetEntityId.of(4))


func test_recovery_tickets_cannot_settle_another_entity() -> void:
	var exchange: MultiRecoveryExchange = MultiRecoveryExchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	var first: GameplayNetMessage = _snapshot(1)
	var second: GameplayNetMessage = _snapshot(1)
	second.entity = GameplayNetEntityId.of(4)
	assert_true(runtime.request_reconciliation(first.entity))
	assert_true(runtime.request_reconciliation(second.entity))
	var ticket_a: int = exchange.sent[0].resync_ticket
	var ticket_b: int = exchange.sent[1].resync_ticket
	second.resync_ticket = ticket_a
	assert_false(runtime.apply(second))
	assert_eq(exchange.other.writes, 0)
	second.resync_ticket = ticket_b
	first.resync_ticket = ticket_a
	assert_true(runtime.apply(second))
	assert_true(runtime.apply(first))
	assert_eq(exchange.replica.writes, 1)
	assert_eq(exchange.other.writes, 1)


func test_retiring_another_entity_during_publication_does_not_suppress_ack() -> void:
	var exchange: MultiRecoveryExchange = MultiRecoveryExchange.new()
	var runtime: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	runtime.exchange = exchange
	exchange.runtime = runtime
	exchange.retire_other = true
	assert_true(runtime.apply(_snapshot(1)))
	assert_eq(exchange.sent.size(), 1)
	if not exchange.sent.is_empty():
		assert_eq(exchange.sent[0].kind, GameplayNetMessage.Kind.STATE_ACK)
	exchange.runtime = null
