## Capture outbound bytes and recipient scope before any observer can mutate them.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotNetPublication extends RefCounted

var _runtime: WeakRef = null


func _init(runtime: GameplayNetworkRuntime) -> void:
	_runtime = weakref(runtime)


class StateFence extends RefCounted:
	var entity: int = 0
	var recipient: int = 0
	var visibility: int = -1
	var local_identity: int = 0
	var generation: int = 0
	var routing_epoch: int = 0

	func current(runtime: GameplayNetworkRuntime) -> bool:
		var id: GameplayNetEntityId = GameplayNetEntityId.of(entity)
		var asc: AbilitySystemComponent = runtime.registry.asc_for(id)
		return runtime.registry.routing_epoch() == routing_epoch and is_instance_valid(asc) and asc.get_instance_id() == local_identity and asc.effects.generation() == generation and runtime.state.exchange.visibility_for(id, recipient) == visibility


func _target() -> GameplayNetworkRuntime:
	var reference: Object = _runtime.get_ref() if _runtime != null else null
	return reference as GameplayNetworkRuntime


func can_publish(message: GameplayNetMessage) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime == null or message == null or not runtime.batching.route_is_safe(message):
		return false
	if runtime.activation.require_effective_grants and not _strict_route(runtime, message):
		return false
	return runtime.transport == null or not GameplayNetCodec.encode(message, runtime.names).is_empty()


func publish(message: GameplayNetMessage) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime == null or message == null:
		return false
	message.ensure_sequence()
	if not runtime.batching.route_is_safe(message) or (runtime.activation.require_effective_grants and not _strict_route(runtime, message)):
		if runtime.batching.can_gather(message):
			runtime.batching.mark_failed(message)
		runtime._refuse(message, GameplayNetworkRuntime.REASON_POLICY)
		return false
	var leased: bool = runtime.activation.require_effective_grants and not runtime.is_authority() and message.kind == GameplayNetMessage.Kind.ACTIVATION_REQUEST
	if leased and (runtime.is_batching() or not runtime.pending_intents.admit(message, runtime.peer, Time.get_ticks_msec())):
		runtime._refuse(message, GameplayNetworkRuntime.REASON_POLICY)
		return false
	if runtime.batching.can_gather(message) and not (runtime.activation.require_effective_grants and _activation_reply(message)):
		var captured: GameplayNetMessage = message
		if runtime.transport != null:
			captured = GameplayNetCodec.decode(GameplayNetCodec.encode(message, runtime.names), runtime.names)
			if captured == null:
				runtime.batching.mark_failed(message)
				runtime._refuse(message, GameplayNetworkRuntime.REASON_SEND_FAILED)
				return false
			captured.to_peer = message.to_peer
		return runtime.batching.gather(captured)
	var carrier: GameplayNetTransport = runtime.transport
	if carrier == null:
		runtime.message_ready.emit(message)
		return true
	var packet: PackedByteArray = GameplayNetCodec.encode(message, runtime.names)
	var recipients: Array[int] = _recipients(runtime, message)
	var fences: Array[StateFence] = []
	var captured_route: bool = _capture_fences(runtime, message, fences)
	var epoch: int = runtime.transport_generation
	var reliable: bool = runtime._must_arrive(message)
	runtime.message_ready.emit(message)
	if packet.is_empty() or not captured_route:
		runtime._refuse(message, GameplayNetworkRuntime.REASON_SEND_FAILED)
		return leased
	var sent: bool = not recipients.is_empty()
	for recipient: int in recipients:
		if runtime.transport != carrier or runtime.transport_generation != epoch or not _current_fences(runtime, fences) or not carrier.send(packet, recipient, reliable):
			sent = false
	if not sent:
		runtime._refuse(message, GameplayNetworkRuntime.REASON_SEND_FAILED)
	return sent or leased


static func _recipients(runtime: GameplayNetworkRuntime, message: GameplayNetMessage) -> Array[int]:
	if not runtime.is_authority():
		return [GameplayNetworkRuntime.AUTHORITY_PEER] as Array[int]
	if message.to_peer != GameplayNetMessage.EVERYBODY:
		return [message.to_peer] as Array[int]
	return runtime.transport.peers()


static func _activation_reply(message: GameplayNetMessage) -> bool:
	return message.kind == GameplayNetMessage.Kind.ACTIVATION_CONFIRM or message.kind == GameplayNetMessage.Kind.ACTIVATION_REJECT or message.kind == GameplayNetMessage.Kind.ACTIVATION_FINISHED or message.kind == GameplayNetMessage.Kind.ACTIVATION_CANCELLED


static func _strict_route(runtime: GameplayNetworkRuntime, message: GameplayNetMessage) -> bool:
	if not message.is_complete():
		return false
	if message.kind == GameplayNetMessage.Kind.BATCH:
		for member: GameplayNetMessage in message.batch.messages:
			if not _strict_route(runtime, member):
				return false
	if not runtime.is_authority():
		return true
	if _activation_reply(message):
		return message.to_peer > 0 and message.prediction_key != null and message.prediction_key.peer == message.to_peer
	if not message.is_state():
		return true
	var owner: bool = runtime.registry.is_owned_by(message.entity, message.to_peer)
	var mode: GameplayNetReplication.Mode = runtime.registry.replication_mode_for(message.entity, runtime.replication_mode)
	if not owner and (not message.state.running_abilities.is_empty() or not message.state.stopped_abilities.is_empty()):
		return false
	var full: bool = mode == GameplayNetReplication.Mode.FULL or (mode == GameplayNetReplication.Mode.MIXED and owner)
	return full or (message.state.effects.is_empty() and message.state.ended_effects.is_empty())


static func _capture_fences(runtime: GameplayNetworkRuntime, message: GameplayNetMessage, into: Array[StateFence]) -> bool:
	if message.kind == GameplayNetMessage.Kind.BATCH:
		for member: GameplayNetMessage in message.batch.messages:
			if not _capture_fences(runtime, member, into):
				return false
		return true
	if not message.is_state():
		return true
	var asc: AbilitySystemComponent = runtime.registry.asc_for(message.entity)
	if not is_instance_valid(asc):
		return false
	var fence: StateFence = StateFence.new()
	fence.entity = message.entity.value
	fence.recipient = message.to_peer
	fence.local_identity = asc.get_instance_id()
	fence.generation = asc.effects.generation()
	fence.routing_epoch = runtime.registry.routing_epoch()
	fence.visibility = runtime.state.exchange.visibility_for(message.entity, message.to_peer)
	into.append(fence)
	return fence.visibility >= 0


static func _current_fences(runtime: GameplayNetworkRuntime, fences: Array[StateFence]) -> bool:
	for fence: StateFence in fences:
		if not fence.current(runtime):
			return false
	return true
