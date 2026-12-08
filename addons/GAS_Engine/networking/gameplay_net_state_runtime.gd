## Per-recipient acknowledged baselines and staged state admission.
## One in-flight reading per entity and recipient. Polls coalesce until ACK;
## a timed retry is a full snapshot of the same reading and sequence.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetStateRuntime extends RefCounted

var exchange: GameplayNetExchangePort = GameplayNetExchangePort.new()

## Recovery retries do not replace the sequence an ACK is travelling back for.
const RETRY_MSEC: int = 500
const MAX_DELIVERY_STREAMS: int = 4096
const MAX_RECOVERIES: int = 4096
const POLL_BUDGET: int = 32

class DeliveryStream extends RefCounted:
	var entity: int = 0
	var recipient: int = 0
	var visibility: int = -1
	var resync_ticket: int = 0
	var resync_at: int = 0
	var pending_ticket: int = 0
	var confirmed: GameplayNetState = null
	var confirmed_sequence: int = 0
	var pending: GameplayNetState = null
	var pending_sequence: int = 0
	var retry_at: int = 0
	var needs_snapshot: bool = false

var _streams: Dictionary[String, DeliveryStream] = {}
var _counted: Dictionary[int, int] = {}
var _applied_sequence: Dictionary[int, int] = {}
var _received: Dictionary[int, GameplayNetState] = {}
var _applying: bool = false
var _applying_entity: int = 0
var _delivery_epoch: int = 0
var _next_ticket: int = 0
var _next_poll: int = 0
var _recovery_cursor: int = 0
var _stream_cursor: int = 0
var _recoveries: Dictionary[int, Recovery] = {}

class Recovery extends RefCounted:
	var ticket: int = 0
	var retry_at: int = 0

static func _key(entity: int, recipient: int) -> String:
	return "%d|%d" % [entity, recipient]
func reset_delivery() -> void:
	_delivery_epoch += 1
	_next_poll = 0
	_recovery_cursor = 0
	_stream_cursor = 0
	_recoveries.clear()
	_streams.clear()
	_applied_sequence.clear()
	_received.clear()

func forget(id: GameplayNetEntityId = null) -> void:
	if id == null:
		reset_delivery()
		_counted.clear()
		return
	if _applying_entity == id.value:
		_delivery_epoch += 1
	_recoveries.erase(id.value)
	_counted.erase(id.value)
	_applied_sequence.erase(id.value)
	_received.erase(id.value)
	for remembered: String in _streams.keys():
		if remembered.begins_with("%d|" % id.value):
			_streams.erase(remembered)

func forget_peer(peer: int) -> void:
	for remembered: String in _streams.keys():
		if remembered.ends_with("|%d" % peer):
			_streams.erase(remembered)
	if not exchange.is_authority() and exchange.is_authority_peer(peer):
		reset_delivery()

func invalidate(message: GameplayNetMessage) -> void:
	if not message.is_state():
		return
	var remembered: String = _key(message.entity.value, message.to_peer)
	var stream: DeliveryStream = _streams.get(remembered)
	if stream != null and (
		stream.pending_sequence == message.sequence
		or (stream.pending == null and stream.confirmed_sequence == message.sequence)
	):
		if exchange.requires_ack():
			stream.pending = null
			stream.pending_sequence = 0
			stream.pending_ticket = message.resync_ticket
			stream.confirmed = null
			stream.confirmed_sequence = 0
			stream.needs_snapshot = true
			stream.retry_at = exchange.monotonic_msec() + RETRY_MSEC
		else:
			_streams.erase(remembered)

## Permissions may change while an ACK is travelling. Never retry a reading
## captured for a different visibility visibility_scope, nor promote its old ACK.
func _stream_for(id: GameplayNetEntityId, peer: int) -> DeliveryStream:
	var remembered: String = _key(id.value, peer)
	var visibility_scope: int = exchange.visibility_for(id, peer)
	if visibility_scope < 0:
		_streams.erase(remembered)
		return null
	var stream: DeliveryStream = _streams.get(remembered)
	if stream == null or stream.visibility != visibility_scope:
		if stream == null and _streams.size() >= MAX_DELIVERY_STREAMS:
			return null
		var replacing: bool = stream != null
		stream = DeliveryStream.new()
		stream.needs_snapshot = replacing
		stream.entity = id.value
		stream.recipient = peer
		stream.visibility = visibility_scope
		_streams[remembered] = stream
	return stream

func snapshot_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage:
	return _message(GameplayNetMessage.Kind.STATE_SNAPSHOT, id, to_peer)

func delta_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage:
	return _message(GameplayNetMessage.Kind.STATE_DELTA, id, to_peer)

func _message(
	kind: GameplayNetMessage.Kind, id: GameplayNetEntityId, to_peer: int, ticket: int = 0
) -> GameplayNetMessage:
	if not exchange.is_authority() or id == null or to_peer <= 0:
		return null
	var stream: DeliveryStream = _stream_for(id, to_peer)
	if stream == null:
		return null
	if stream.pending != null:
		return _retry(stream, id, to_peer)
	if stream.needs_snapshot:
		kind = GameplayNetMessage.Kind.STATE_SNAPSHOT
		if ticket == 0:
			ticket = stream.pending_ticket
	var now: GameplayNetState = exchange.snapshot_for(id, to_peer)
	if now == null or not now.fits_limits():
		if stream.needs_snapshot:
			stream.pending_ticket = ticket
			stream.retry_at = exchange.monotonic_msec() + RETRY_MSEC
		return null
	var sending: GameplayNetState = now
	var baseline: int = 0
	if kind == GameplayNetMessage.Kind.STATE_DELTA:
		if stream.confirmed == null:
			kind = GameplayNetMessage.Kind.STATE_SNAPSHOT
		else:
			sending = GameplayReplicationUseCase.delta_between(stream.confirmed, now)
			if sending.is_empty():
				return null
			baseline = stream.confirmed_sequence
	_counted[id.value] = _counted.get(id.value, 0) + 1
	var message: GameplayNetMessage = GameplayNetMessage.of(kind, id)
	message.state = sending
	message.sequence = _counted[id.value]
	message.baseline_sequence = baseline
	message.resync_ticket = ticket
	message.to_peer = to_peer
	# Install pending before publication: transport may ACK synchronously.
	stream.needs_snapshot = false
	if exchange.requires_ack():
		stream.pending = now.copied()
		stream.pending_sequence = message.sequence
		stream.pending_ticket = ticket
		stream.retry_at = exchange.monotonic_msec() + RETRY_MSEC
	else:
		stream.confirmed = now.copied()
		stream.confirmed_sequence = message.sequence
	if not exchange.publish(message):
		invalidate(message)
		return null
	return message

func _retry(stream: DeliveryStream, id: GameplayNetEntityId, peer: int) -> GameplayNetMessage:
	var clock: int = exchange.monotonic_msec()
	if clock < stream.retry_at:
		return null
	var message: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_SNAPSHOT, id)
	message.sequence = stream.pending_sequence
	message.resync_ticket = stream.pending_ticket
	message.to_peer = peer
	message.state = stream.pending.copied()
	stream.retry_at = clock + RETRY_MSEC
	# Keep the reading even after a failed retry: an earlier copy may arrive.
	return message if exchange.publish(message) else null

func acknowledge(message: GameplayNetMessage, from_peer: int) -> bool:
	if not exchange.is_authority() or message == null or message.entity == null or from_peer <= 0:
		return false
	var remembered: String = _key(message.entity.value, from_peer)
	var stream: DeliveryStream = _streams.get(remembered)
	if stream == null:
		return false
	if stream.visibility != exchange.visibility_for(message.entity, from_peer):
		# An ACK for an older projection cannot promote it. Keep the stream
		# so the poll can publish a fresh view to this same recipient.
		if stream.pending_sequence == message.sequence:
			stream.pending_ticket = 0
		return false
	if stream.pending == null or stream.pending_sequence != message.sequence:
		return false
	stream.confirmed = stream.pending
	stream.confirmed_sequence = message.sequence
	stream.pending = null
	stream.pending_sequence = 0
	stream.pending_ticket = 0
	stream.retry_at = 0
	return true

## Request a full reading, not a guessed inverse. Only the matching ticket
## can retire this debt; retries are paced and keep the same ticket.
func request_reconciliation(id: GameplayNetEntityId) -> bool:
	if id == null or not id.is_valid() or not exchange.can_request_reconciliation():
		return false
	if _recoveries.has(id.value) and _applying_entity != id.value:
		return true
	if not _recoveries.has(id.value) and _recoveries.size() >= MAX_RECOVERIES:
		return false
	return _renew_recovery(id, not _applying)

func _renew_recovery(id: GameplayNetEntityId, send_now: bool) -> bool:
	if not _recoveries.has(id.value) and _recoveries.size() >= MAX_RECOVERIES:
		return false
	_next_ticket += 1
	var recovery: Recovery = Recovery.new()
	recovery.ticket = _next_ticket
	_recoveries[id.value] = recovery
	_received.erase(id.value)
	recovery.retry_at = exchange.monotonic_msec() + RETRY_MSEC
	if send_now:
		_send_recovery(id, recovery)
	return true

func _send_recovery(id: GameplayNetEntityId, recovery: Recovery) -> void:
	recovery.retry_at = exchange.monotonic_msec() + RETRY_MSEC
	var request: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_RESYNC, id)
	request.resync_ticket = recovery.ticket
	exchange.publish(request)

## Only the authenticated sender receives a projection for its own visibility.
func honour_resync(message: GameplayNetMessage, peer: int) -> bool:
	if not exchange.is_authority() or peer <= 0 or message == null or not message.is_complete() or message.kind != GameplayNetMessage.Kind.STATE_RESYNC:
		return false
	var stream: DeliveryStream = _stream_for(message.entity, peer)
	if stream == null:
		return false
	var clock: int = exchange.monotonic_msec()
	if message.resync_ticket < stream.resync_ticket:
		return true
	if message.resync_ticket == stream.resync_ticket:
		if stream.pending != null and stream.pending_ticket == stream.resync_ticket:
			_retry(stream, message.entity, peer)
			return true
		if exchange.requires_ack() and stream.confirmed != null:
			return true
	if clock < stream.resync_at:
		return false
	stream.resync_ticket = message.resync_ticket
	stream.resync_at = clock + RETRY_MSEC
	stream.confirmed = null
	stream.pending = null
	return _message(GameplayNetMessage.Kind.STATE_SNAPSHOT, message.entity, peer, message.resync_ticket) != null

## A runtime can be shared by many ASCs. Pace polling once per clock interval.
func poll_recovery() -> void:
	var clock: int = exchange.monotonic_msec()
	if _applying or clock < _next_poll:
		return
	_next_poll = clock + 100
	var recoveries: Array[int] = []
	recoveries.assign(_recoveries.keys())
	for _offset: int in mini(POLL_BUDGET, recoveries.size()):
		var value: int = recoveries[_recovery_cursor % recoveries.size()]
		_recovery_cursor = (_recovery_cursor + 1) % recoveries.size()
		var recovery: Recovery = _recoveries.get(value)
		if recovery != null and clock >= recovery.retry_at:
			_send_recovery(GameplayNetEntityId.of(value), recovery)
	var streams: Array[String] = []
	streams.assign(_streams.keys())
	for _offset: int in mini(POLL_BUDGET, streams.size()):
		var remembered: String = streams[_stream_cursor % streams.size()]
		_stream_cursor = (_stream_cursor + 1) % streams.size()
		var stream: DeliveryStream = _streams.get(remembered)
		if stream == null:
			continue
		var id: GameplayNetEntityId = GameplayNetEntityId.of(stream.entity)
		var visibility: int = exchange.visibility_for(id, stream.recipient)
		if visibility != stream.visibility:
			if visibility < 0:
				_streams.erase(remembered)
			else:
				_message(GameplayNetMessage.Kind.STATE_SNAPSHOT, id, stream.recipient, stream.pending_ticket)
			continue
		if (stream.pending == null and not stream.needs_snapshot) or clock < stream.retry_at:
			continue
		if stream.needs_snapshot:
			stream.retry_at = clock + RETRY_MSEC
			_message(GameplayNetMessage.Kind.STATE_SNAPSHOT, id, stream.recipient, stream.pending_ticket)
		else:
			_retry(stream, id, stream.recipient)

func _valid_next(message: GameplayNetMessage, previous: int) -> bool:
	if not message.is_state() or message.state == null or not message.state.fits_limits() or message.sequence <= previous:
		return false
	var recovery: Recovery = _recoveries.get(message.entity.value)
	if recovery != null:
		return message.kind == GameplayNetMessage.Kind.STATE_SNAPSHOT and not message.state.is_delta() and message.baseline_sequence == 0 and message.resync_ticket == recovery.ticket
	if message.resync_ticket != 0:
		return false
	if message.kind == GameplayNetMessage.Kind.STATE_DELTA:
		return message.state.is_delta() and previous > 0 and message.baseline_sequence == previous
	return not message.state.is_delta() and message.baseline_sequence == 0

func apply(message: GameplayNetMessage, commit: bool = true) -> bool:
	if message == null or message.entity == null:
		return false
	var entity: GameplayReplicationEntityPort = exchange.resolve_entity(message.entity)
	var previous: int = _applied_sequence.get(message.entity.value, 0)
	# An already applied retry only re-ACKs the exact confirmed sequence.
	# A failed apply erased its materialized reading and can never use this path.
	if (
		not _applying and entity != null and entity.is_available()
		and exchange.requires_ack() and previous > 0 and message.sequence == previous
		and message.is_state() and message.state != null and message.state.fits_limits() and _received.has(message.entity.value)
	):
		if commit:
			_send_ack(message)
		return not commit
	if entity == null or not entity.is_available() or _applying or not _valid_next(message, previous):
		if commit:
			var reason: GameplayNetExchangePort.StateRefusal = GameplayNetExchangePort.StateRefusal.UNKNOWN_ENTITY
			if entity != null and entity.is_available():
				reason = GameplayNetExchangePort.StateRefusal.OUT_OF_ORDER if message.sequence <= previous else GameplayNetExchangePort.StateRefusal.NOTHING_TO_UPDATE
			exchange.refuse_state(message, reason)
			if entity != null and entity.is_available() and exchange.can_request_reconciliation() and exchange.requires_ack() and message.sequence > previous and _applying_entity != message.entity.value:
				request_reconciliation(message.entity)
		return false
	if not commit:
		return true
	var staged: GameplayNetState = _merge(_received.get(message.entity.value), message.state)
	if staged == null or not staged.fits_limits():
		if exchange.requires_ack():
			request_reconciliation(message.entity)
		return false
	return _commit(message, staged, entity)

## Atomic multi-message state batches have one target. Stage every member
## against the preceding staged sequence, and commit one consolidated reading.
## Commands, multiple targets and arbitrary callbacks are not transactions.
func apply_atomic(messages: Array[GameplayNetMessage]) -> bool:
	if messages.is_empty() or messages.size() > GameplayNetBatch.MAX_MESSAGES or _applying:
		return false
	var first: GameplayNetMessage = messages[0]
	if first == null or first.entity == null:
		return false
	var id: int = first.entity.value
	if _recoveries.has(id):
		return false
	var entity: GameplayReplicationEntityPort = exchange.resolve_entity(first.entity)
	if entity == null or not entity.is_available():
		return false
	var previous: int = _applied_sequence.get(id, 0)
	var before: GameplayNetState = _received.get(id)
	var staged: GameplayNetState = before
	var full: bool = false
	var remaining: int = GameplayNetState.MAX_TOTAL_ENTRIES
	for member: GameplayNetMessage in messages:
		if member == null or member.entity == null or member.entity.value != id or not _valid_next(member, previous):
			return false
		remaining -= member.state.entry_count()
		if remaining < 0:
			return false
		staged = _merge(staged, member.state)
		if staged == null or not staged.fits_limits():
			return false
		previous = member.sequence
		full = full or not member.state.is_delta()
	var consolidated: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.STATE_SNAPSHOT if full else GameplayNetMessage.Kind.STATE_DELTA,
		first.entity
	)
	consolidated.sequence = previous
	consolidated.state = staged if full else GameplayReplicationUseCase.delta_between(before, staged)
	return _commit(consolidated, staged, entity)

func _commit(message: GameplayNetMessage, staged: GameplayNetState, entity: GameplayReplicationEntityPort) -> bool:
	_applying = true
	_applying_entity = message.entity.value
	var epoch: int = _delivery_epoch
	var applied: bool = GameplayReplicationUseCase.apply_to(message.state, entity) and entity.is_available()
	if epoch != _delivery_epoch:
		_applying = false
		_applying_entity = 0
		return false
	if not applied:
		# Native callbacks may have published earlier writes. Require a full
		# reading, not a claimed atomic rollback.
		_received.erase(message.entity.value)
		_applying = false
		_applying_entity = 0
		exchange.refuse_state(message, GameplayNetExchangePort.StateRefusal.NOTHING_TO_UPDATE)
		if exchange.requires_ack() and exchange.can_request_reconciliation():
			# A rejected correlated snapshot must not request its own frozen
			# contents forever. Rotate the ticket without synchronous recursion.
			_renew_recovery(message.entity, false)
		return false
	var recovery: Recovery = _recoveries.get(message.entity.value)
	if recovery != null and recovery.ticket == message.resync_ticket:
		_recoveries.erase(message.entity.value)
	_applied_sequence[message.entity.value] = message.sequence
	if not _recoveries.has(message.entity.value):
		_received[message.entity.value] = staged
	for value: int in message.state.running_abilities:
		if epoch != _delivery_epoch:
			break
		exchange.notify_activation(message.entity, GameplayNetDefinitionId.from_wire(value), true)
	for value: int in message.state.stopped_abilities:
		if epoch != _delivery_epoch:
			break
		exchange.notify_activation(message.entity, GameplayNetDefinitionId.from_wire(value), false)
	if epoch == _delivery_epoch:
		exchange.notify_state(message.entity, message.state.copied())
	_applying = false
	_applying_entity = 0
	if epoch != _delivery_epoch:
		return false
	if not entity.is_available():
		_received.erase(message.entity.value)
		if exchange.requires_ack() and exchange.can_request_reconciliation():
			_renew_recovery(message.entity, false)
		return false
	if exchange.requires_ack() and not _recoveries.has(message.entity.value):
		_send_ack(message)
	return true

func _send_ack(message: GameplayNetMessage) -> void:
	var ack: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_ACK, message.entity)
	ack.sequence = message.sequence
	exchange.publish(ack)

## Pure materialization; no callbacks while staging.
static func _merge(before: GameplayNetState, change: GameplayNetState) -> GameplayNetState:
	return GameplayNetState.merge_readings(before, change)
