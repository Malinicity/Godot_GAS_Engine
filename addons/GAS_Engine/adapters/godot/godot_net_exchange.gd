## Weak network adapter; no transport facade dependency in state and batch algorithms.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotNetExchange extends GameplayNetExchangePort

var _runtime: WeakRef = null


func _init(runtime: GameplayNetworkRuntime) -> void:
	_runtime = weakref(runtime) if runtime != null else null


func _target() -> GameplayNetworkRuntime:
	var reference: Object = _runtime.get_ref() if _runtime != null else null
	return reference as GameplayNetworkRuntime


func is_authority() -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.is_authority()


func is_authority_peer(peer: int) -> bool:
	return peer == GameplayNetworkRuntime.AUTHORITY_PEER


func requires_ack() -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.transport != null


func can_request_reconciliation() -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and not runtime.is_authority()


func monotonic_msec() -> int:
	return Time.get_ticks_msec()


func visibility_for(id: GameplayNetEntityId, peer: int) -> int:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime == null or not is_instance_valid(runtime.registry.asc_for(id)):
		return -1
	var mode: GameplayNetReplication.Mode = runtime.registry.replication_mode_for(id, runtime.replication_mode)
	return int(mode) * 2 + int(runtime.registry.is_owned_by(id, peer))


func snapshot_for(id: GameplayNetEntityId, peer: int) -> GameplayNetState:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime == null or not runtime.is_authority() or peer <= 0:
		return null
	var entity: GameplayReplicationEntityPort = resolve_entity(id)
	if entity == null:
		return null
	var mode: GameplayNetReplication.Mode = runtime.registry.replication_mode_for(id, runtime.replication_mode)
	return GameplayReplicationUseCase.snapshot_from(
		entity, int(mode) as GameplayReplicationUseCase.Mode, runtime.registry.is_owned_by(id, peer)
	)


func resolve_prediction_target(id: GameplayNetEntityId) -> GameplayPredictionReversalPort:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime == null:
		return null
	var owner: AbilitySystemComponent = runtime.registry.asc_for(id)
	return GodotPredictionReversal.new(owner) if is_instance_valid(owner) else null


func resolve_entity(id: GameplayNetEntityId) -> GameplayReplicationEntityPort:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime == null:
		return null
	var owner: AbilitySystemComponent = runtime.registry.asc_for(id)
	return GodotReplicationEntity.new(owner, runtime.registry, true) if is_instance_valid(owner) else null


func can_publish(message: GameplayNetMessage) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.can_publish(message)


func publish(message: GameplayNetMessage) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.publish(message)


func refuse_state(message: GameplayNetMessage, reason: GameplayNetExchangePort.StateRefusal) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime == null:
		return
	match reason:
		GameplayNetExchangePort.StateRefusal.UNKNOWN_ENTITY:
			runtime._refuse(message, GameplayNetworkRuntime.REASON_UNKNOWN_ENTITY)
		GameplayNetExchangePort.StateRefusal.OUT_OF_ORDER:
			runtime._refuse(message, GameplayNetworkRuntime.REASON_OUT_OF_ORDER)
		GameplayNetExchangePort.StateRefusal.NOTHING_TO_UPDATE:
			runtime._refuse(message, GameplayNetworkRuntime.REASON_NOTHING_TO_UPDATE)


func refuse_batch(message: GameplayNetMessage, reason: StringName) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime != null:
		runtime._refuse(message, reason)


func notify_activation(entity: GameplayNetEntityId, definition: GameplayNetDefinitionId, running: bool) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime != null:
		runtime.activation_replicated.emit(entity, definition, running)


func notify_state(entity: GameplayNetEntityId, state: GameplayNetState) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime != null:
		runtime.state_applied.emit(entity, state)


func invalidate(message: GameplayNetMessage) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime != null:
		runtime.state.invalidate(message)


func admits_envelope(message: GameplayNetMessage, peer: int) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return (
		runtime != null and GameplayNetAuthority.accepts(runtime.role, message)
		and runtime._identified(message, peer) and runtime.registry.asc_for(message.entity) != null
	)


func would_apply(message: GameplayNetMessage, peer: int) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.would_apply(message, peer)


func receive(message: GameplayNetMessage, peer: int) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.receive_from_peer(message, peer)


func apply_atomic(messages: Array[GameplayNetMessage]) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.state.apply_atomic(messages)
