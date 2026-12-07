## Per-recipient acknowledged baselines and staged state admission.
## A transport acceptance is not a receiver acknowledgement. Until the latest
## reading is acknowledged, the next replication tick sends a full snapshot.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetStateRuntime extends RefCounted

var exchange: GameplayNetExchangePort = GameplayNetExchangePort.new()

var _told: Dictionary[String, GameplayNetState] = {}
var _told_sequence: Dictionary[String, int] = {}
var _pending: Dictionary[String, GameplayNetState] = {}
var _pending_sequence: Dictionary[String, int] = {}
var _counted: Dictionary[int, int] = {}
var _applied_sequence: Dictionary[int, int] = {}
var _received: Dictionary[int, GameplayNetState] = {}
var _applying: bool = false


static func _key(entity: int, recipient: int) -> String:
	return "%d|%d" % [entity, recipient]


func reset_delivery() -> void:
	_told.clear()
	_told_sequence.clear()
	_pending.clear()
	_pending_sequence.clear()
	_applied_sequence.clear()
	_received.clear()


func forget(id: GameplayNetEntityId = null) -> void:
	if id == null:
		reset_delivery()
		_counted.clear()
		return
	_counted.erase(id.value)
	_applied_sequence.erase(id.value)
	_received.erase(id.value)
	for remembered: String in _told_sequence.keys():
		if remembered.begins_with("%d|" % id.value):
			_told.erase(remembered)
			_told_sequence.erase(remembered)
	for remembered: String in _pending_sequence.keys():
		if remembered.begins_with("%d|" % id.value):
			_pending.erase(remembered)
			_pending_sequence.erase(remembered)


func forget_peer(peer: int) -> void:
	for remembered: String in _told_sequence.keys():
		if remembered.ends_with("|%d" % peer):
			_told.erase(remembered)
			_told_sequence.erase(remembered)
	for remembered: String in _pending_sequence.keys():
		if remembered.ends_with("|%d" % peer):
			_pending.erase(remembered)
			_pending_sequence.erase(remembered)
	if not exchange.is_authority() and exchange.is_authority_peer(peer):
		_applied_sequence.clear()
		_received.clear()


func invalidate(message: GameplayNetMessage) -> void:
	if not message.is_state():
		return
	var remembered: String = _key(message.entity.value, message.to_peer)
	_told.erase(remembered)
	_told_sequence.erase(remembered)
	_pending.erase(remembered)
	_pending_sequence.erase(remembered)


func snapshot_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage:
	return _message(GameplayNetMessage.Kind.STATE_SNAPSHOT, id, to_peer)


func delta_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage:
	return _message(GameplayNetMessage.Kind.STATE_DELTA, id, to_peer)


func _message(
	kind: GameplayNetMessage.Kind, id: GameplayNetEntityId, to_peer: int
) -> GameplayNetMessage:
	if not exchange.is_authority() or to_peer <= 0:
		return null
	var now: GameplayNetState = exchange.snapshot_for(id, to_peer)
	if now == null:
		return null
	var remembered: String = _key(id.value, to_peer)
	var sending: GameplayNetState = now
	var baseline: int = 0
	if kind == GameplayNetMessage.Kind.STATE_DELTA:
		var before: GameplayNetState = _told.get(remembered)
		if before == null or _pending.has(remembered):
			kind = GameplayNetMessage.Kind.STATE_SNAPSHOT
		else:
			sending = GameplayReplicationUseCase.delta_between(before, now)
			if sending.is_empty():
				return null
			baseline = _told_sequence[remembered]
	_counted[id.value] = _counted.get(id.value, 0) + 1
	var message: GameplayNetMessage = GameplayNetMessage.of(kind, id)
	message.state = sending
	message.sequence = _counted[id.value]
	message.baseline_sequence = baseline
	message.to_peer = to_peer
	# The transport may deliver and acknowledge synchronously. Install the
	# pending reading before publishing, and never promote it on send alone.
	if exchange.requires_ack():
		_pending[remembered] = now.copied()
		_pending_sequence[remembered] = message.sequence
	else:
		# Explicitly trusted in-process message_ready/receive mode.
		_told[remembered] = now.copied()
		_told_sequence[remembered] = message.sequence
	if not exchange.publish(message):
		invalidate(message)
		return null
	return message


func acknowledge(message: GameplayNetMessage, from_peer: int) -> bool:
	if not exchange.is_authority() or from_peer <= 0:
		return false
	var remembered: String = _key(message.entity.value, from_peer)
	if _pending_sequence.get(remembered, 0) != message.sequence:
		return false
	var confirmed: GameplayNetState = _pending.get(remembered)
	if confirmed == null:
		return false
	_told[remembered] = confirmed
	_told_sequence[remembered] = message.sequence
	_pending.erase(remembered)
	_pending_sequence.erase(remembered)
	return true


func _valid_next(message: GameplayNetMessage, previous: int) -> bool:
	if not message.is_state() or message.state == null or message.sequence <= previous:
		return false
	if message.kind == GameplayNetMessage.Kind.STATE_DELTA:
		return message.state.is_delta() and previous > 0 and message.baseline_sequence == previous
	return not message.state.is_delta() and message.baseline_sequence == 0


func apply(message: GameplayNetMessage, commit: bool = true) -> bool:
	var entity: GameplayReplicationEntityPort = exchange.resolve_entity(message.entity)
	var previous: int = _applied_sequence.get(message.entity.value, 0)
	if entity == null or not entity.is_available() or _applying or not _valid_next(message, previous):
		if commit:
			var reason: GameplayNetExchangePort.StateRefusal = GameplayNetExchangePort.StateRefusal.UNKNOWN_ENTITY
			if entity != null and entity.is_available():
				reason = GameplayNetExchangePort.StateRefusal.OUT_OF_ORDER if message.sequence <= previous else GameplayNetExchangePort.StateRefusal.NOTHING_TO_UPDATE
			exchange.refuse_state(message, reason)
		return false
	if not commit:
		return true
	var staged: GameplayNetState = _merge(_received.get(message.entity.value), message.state)
	if staged == null:
		return false
	return _commit(message, staged, entity)


## Atomic multi-message state batches have one target. Stage every member
## against the preceding staged sequence, and commit one consolidated reading.
## Commands, multiple targets and arbitrary callbacks are not transactions.
func apply_atomic(messages: Array[GameplayNetMessage]) -> bool:
	if messages.is_empty() or _applying:
		return false
	var first: GameplayNetMessage = messages[0]
	var id: int = first.entity.value
	var entity: GameplayReplicationEntityPort = exchange.resolve_entity(first.entity)
	if entity == null or not entity.is_available():
		return false
	var previous: int = _applied_sequence.get(id, 0)
	var before: GameplayNetState = _received.get(id)
	var staged: GameplayNetState = before
	var full: bool = false
	for member: GameplayNetMessage in messages:
		if member.entity.value != id or not _valid_next(member, previous):
			return false
		staged = _merge(staged, member.state)
		if staged == null:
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
	var applied: bool = GameplayReplicationUseCase.apply_to(message.state, entity)
	if not applied:
		# Native callbacks may have published earlier writes. Require a full
		# reading, not a claimed atomic rollback.
		_received.erase(message.entity.value)
		_applying = false
		exchange.refuse_state(message, GameplayNetExchangePort.StateRefusal.NOTHING_TO_UPDATE)
		return false
	_applied_sequence[message.entity.value] = message.sequence
	_received[message.entity.value] = staged
	for value: int in message.state.running_abilities:
		exchange.notify_activation(message.entity, GameplayNetDefinitionId.from_wire(value), true)
	for value: int in message.state.stopped_abilities:
		exchange.notify_activation(message.entity, GameplayNetDefinitionId.from_wire(value), false)
	exchange.notify_state(message.entity, message.state)
	_applying = false
	if exchange.requires_ack():
		var ack: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_ACK, message.entity)
		ack.sequence = message.sequence
		exchange.publish(ack)
	return true


## Pure materialization; no callbacks while staging.
static func _merge(before: GameplayNetState, change: GameplayNetState) -> GameplayNetState:
	if not change.is_delta():
		return change.copied()
	if before == null:
		return null
	var result: GameplayNetState = before.copied()
	result.attributes.merge(change.attributes, true)
	result.current_attributes.merge(change.current_attributes, true)
	result.tags.merge(change.tags, true)
	for tag: StringName in change.removed_tags:
		result.tags.erase(tag)
	_merge_ids(result.abilities, change.abilities, change.revoked_abilities)
	_merge_ids(result.running_abilities, change.running_abilities, change.stopped_abilities)
	for tag: StringName in change.ended_cues:
		result.cues.erase(tag)
	for tag: StringName in change.cues:
		if not result.cues.has(tag):
			result.cues.append(tag)
	for effect_id: int in change.ended_effects:
		var ended: GameplayNetEffectState = result.effect(effect_id)
		if ended != null:
			result.effects.erase(ended)
	for effect: GameplayNetEffectState in change.effects:
		var replaced: GameplayNetEffectState = result.effect(effect.id)
		if replaced != null:
			result.effects.erase(replaced)
		result.effects.append(effect.copied())
	return result


static func _merge_ids(into: Array[int], added: Array[int], removed: Array[int]) -> void:
	for value: int in removed:
		into.erase(value)
	for value: int in added:
		if not into.has(value):
			into.append(value)
