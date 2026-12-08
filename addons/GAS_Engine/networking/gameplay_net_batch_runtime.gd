## Recipient-isolated batches. Atomic means a single staged state update
## (one entity), or a single operation. Arbitrary gameplay callbacks cannot
## be rolled back and must be sent in a non-atomic batch.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetBatchRuntime extends RefCounted

var exchange: GameplayNetExchangePort = GameplayNetExchangePort.new()

var _batch: GameplayNetBatch = null
var _depth: int = 0
var _overflowed: bool = false
const MAX_GATHERED: int = 256


func can_gather(message: GameplayNetMessage) -> bool:
	return _batch != null and message.kind != GameplayNetMessage.Kind.BATCH and message.kind != GameplayNetMessage.Kind.STATE_RESYNC and message.kind != GameplayNetMessage.Kind.STATE_ACK and message.resync_ticket == 0


func gather(message: GameplayNetMessage) -> bool:
	if not can_gather(message):
		return false
	if _batch.messages.size() >= MAX_GATHERED:
		_overflowed = true
		exchange.invalidate(message)
		return true
	_batch.messages.append(message)
	return true


func begin(atomic: bool = true) -> void:
	_depth += 1
	if _batch == null:
		_batch = GameplayNetBatch.new()
		_batch.atomic = atomic
		_overflowed = false


func finish() -> bool:
	if _depth == 0:
		return false
	_depth -= 1
	if _depth > 0:
		return false
	var gathered: GameplayNetBatch = _batch
	_batch = null
	if gathered == null or gathered.messages.is_empty():
		return false
	if _overflowed:
		_overflowed = false
		return _reject_gathered(gathered, _wrap(gathered, gathered.messages[0].to_peer), GameplayNetBatch.REASON_TOO_MANY)
	var groups: Dictionary[int, GameplayNetBatch] = {}
	for member: GameplayNetMessage in gathered.messages:
		var recipient: int = member.to_peer
		var group: GameplayNetBatch = groups.get(recipient)
		if group == null:
			group = GameplayNetBatch.new()
			group.atomic = gathered.atomic
			groups[recipient] = group
		group.messages.append(member)
	# Validate and encode every recipient group before the first send.
	for recipient: int in groups:
		var group: GameplayNetBatch = groups[recipient]
		var wrapper: GameplayNetMessage = _wrap(group, recipient)
		if not group.is_sendable():
			return _reject_gathered(gathered, wrapper, GameplayNetBatch.REASON_TOO_MANY)
		if not exchange.can_publish(wrapper):
			return _reject_gathered(gathered, wrapper, GameplayNetBatch.REASON_MEMBER_REFUSED)
	var sent: bool = true
	for recipient: int in groups:
		var wrapper: GameplayNetMessage = _wrap(groups[recipient], recipient)
		if not exchange.publish(wrapper):
			for member: GameplayNetMessage in wrapper.batch.messages:
				exchange.invalidate(member)
			sent = false
	return sent


func _reject_gathered(gathered: GameplayNetBatch, wrapper: GameplayNetMessage, reason: StringName) -> bool:
	for member: GameplayNetMessage in gathered.messages:
		exchange.invalidate(member)
	exchange.refuse_batch(wrapper, reason)
	return false


func mark_failed(message: GameplayNetMessage) -> void:
	if _batch != null:
		_overflowed = true
	exchange.invalidate(message)


static func _wrap(batch: GameplayNetBatch, recipient: int) -> GameplayNetMessage:
	var wrapper: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.BATCH, batch.messages[0].entity
	)
	wrapper.batch = batch
	wrapper.to_peer = recipient
	return wrapper


## Local routing hints must agree before encoding. Decoded messages have no
## routing hint and are never republished implicitly.
func route_is_safe(message: GameplayNetMessage) -> bool:
	if message.is_state():
		return message.to_peer > 0
	if message.kind != GameplayNetMessage.Kind.BATCH:
		return true
	if message.batch == null or not message.batch.is_readable():
		return false
	for member: GameplayNetMessage in message.batch.messages:
		if member.to_peer != message.to_peer or not route_is_safe(member):
			return false
	return true


func discard() -> void:
	if _batch != null:
		for member: GameplayNetMessage in _batch.messages:
			exchange.invalidate(member)
	_batch = null
	_depth = 0
	_overflowed = false


func is_gathering() -> bool:
	return _depth > 0


func flush() -> bool:
	if _depth == 0:
		return false
	_depth = 1
	return finish()


func honour(
	message: GameplayNetMessage, from_peer: int = GameplayNetRegistry.NO_PEER
) -> bool:
	var batch: GameplayNetBatch = message.batch
	if batch == null or not batch.is_readable():
		return _refused(message)
	for member: GameplayNetMessage in batch.messages:
		if not would_accept(member, from_peer):
			return _refused(message)
	if batch.atomic:
		if batch.messages.size() == 1:
			var member: GameplayNetMessage = batch.messages[0]
			if not exchange.would_apply(member, from_peer):
				return _refused(message)
			return exchange.receive(member, from_peer)
		if not exchange.apply_atomic(batch.messages):
			return _refused(message)
		return true
	var applied: int = 0
	for member: GameplayNetMessage in batch.messages:
		if exchange.receive(member, from_peer):
			applied += 1
	return applied > 0


func _refused(message: GameplayNetMessage) -> bool:
	exchange.refuse_batch(message, GameplayNetBatch.REASON_MEMBER_REFUSED)
	return false


func would_accept(
	message: GameplayNetMessage, from_peer: int = GameplayNetRegistry.NO_PEER
) -> bool:
	return (
		message != null and message.is_complete()
		and exchange.admits_envelope(message, from_peer)
	)
