## Recipient-isolated batches. Atomic means a single staged state update
## (one entity), or a single operation. Arbitrary gameplay callbacks cannot
## be rolled back and must be sent in a non-atomic batch.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetBatchRuntime extends RefCounted

var _net_ref: WeakRef = null

var net: GameplayNetworkRuntime:
	get:
		if _net_ref == null:
			return null
		var candidate: Variant = _net_ref.get_ref()
		if candidate is GameplayNetworkRuntime:
			var resolved: GameplayNetworkRuntime = candidate
			return resolved
		return null
	set(value):
		_net_ref = weakref(value) if value != null else null

var _batch: GameplayNetBatch = null
var _depth: int = 0


func gather(message: GameplayNetMessage) -> bool:
	if _batch == null or message.kind == GameplayNetMessage.Kind.BATCH:
		return false
	_batch.messages.append(message)
	return true


func begin(atomic: bool = true) -> void:
	_depth += 1
	if _batch == null:
		_batch = GameplayNetBatch.new()
		_batch.atomic = atomic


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
	var groups: Dictionary[int, GameplayNetBatch] = {}
	for member: GameplayNetMessage in gathered.messages:
		var recipient: int = member.to_peer
		var group: GameplayNetBatch = groups.get(recipient)
		if group == null:
			group = GameplayNetBatch.new()
			group.atomic = gathered.atomic
			groups[recipient] = group
		group.messages.append(member)
	# Validate every routing group before transmitting any. A batch exceeding
	# its limit is explicitly refused, not silently truncated.
	for group: GameplayNetBatch in groups.values():
		if not group.is_sendable():
			for member: GameplayNetMessage in gathered.messages:
				net.state.invalidate(member)
			net._refuse(_wrap(group, group.messages[0].to_peer), GameplayNetBatch.REASON_TOO_MANY)
			return false
	var sent: bool = true
	for recipient: int in groups:
		var wrapper: GameplayNetMessage = _wrap(groups[recipient], recipient)
		if not net.publish(wrapper):
			for member: GameplayNetMessage in wrapper.batch.messages:
				net.state.invalidate(member)
			sent = false
	return sent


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
			net.state.invalidate(member)
	_batch = null
	_depth = 0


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
			if not net.would_apply(member, from_peer):
				return _refused(message)
			return net.receive_from_peer(member, from_peer)
		if not net.state.apply_atomic(batch.messages):
			return _refused(message)
		return true
	var applied: int = 0
	for member: GameplayNetMessage in batch.messages:
		if net.receive_from_peer(member, from_peer):
			applied += 1
	return applied > 0


func _refused(message: GameplayNetMessage) -> bool:
	net._refuse(message, GameplayNetBatch.REASON_MEMBER_REFUSED)
	return false


func would_accept(
	message: GameplayNetMessage, from_peer: int = GameplayNetRegistry.NO_PEER
) -> bool:
	return (
		message != null and message.is_complete()
		and GameplayNetAuthority.accepts(net.role, message)
		and net._identified(message, from_peer)
		and net.registry.asc_for(message.entity) != null
	)
