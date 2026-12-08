## Local host clock, strict intent settlement and compensation/recovery routing.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotNetPredictionSettlement extends RefCounted

var _runtime: WeakRef = null
var _polling: bool = false


func _init(runtime: GameplayNetworkRuntime) -> void:
	_runtime = weakref(runtime)


func poll() -> void:
	var runtime: GameplayNetworkRuntime = _runtime.get_ref() as GameplayNetworkRuntime
	if runtime == null or _polling:
		return
	_polling = true
	if runtime.transport != null:
		runtime.transport.poll_sessions()
	if runtime.activation.require_effective_grants and not runtime.is_authority():
		var now: int = Time.get_ticks_msec()
		for intent: GameplayNetPendingIntents.Intent in runtime.pending_intents.expired(now):
			_expire(runtime, intent)
		for request: GameplayNetMessage in runtime.pending_intents.retries(now):
			if runtime.pending_intents.matches_answer(request):
				runtime.publish(request)
	runtime.state.poll_recovery()
	_polling = false


func abandon() -> void:
	var runtime: GameplayNetworkRuntime = _runtime.get_ref() as GameplayNetworkRuntime
	if runtime == null:
		return
	for intent: GameplayNetPendingIntents.Intent in runtime.pending_intents.drain():
		_expire(runtime, intent)


func _expire(runtime: GameplayNetworkRuntime, intent: GameplayNetPendingIntents.Intent) -> void:
	var id: GameplayNetEntityId = GameplayNetEntityId.of(intent.entity)
	var key: GameplayPredictionKey = GameplayPredictionKey.of(intent.peer, intent.key)
	_reject(runtime, key, id)
	if runtime.registry.asc_for(id) != null:
		runtime.state.request_reconciliation(id)
	runtime.activation_timed_out.emit(key, id)
	runtime.activation_answered.emit(key, null, false)


func settle(message: GameplayNetMessage, apply: bool) -> bool:
	var runtime: GameplayNetworkRuntime = _runtime.get_ref() as GameplayNetworkRuntime
	if runtime == null:
		return false
	if runtime.activation.require_effective_grants:
		var admitted: bool = runtime.pending_intents.consume_answer(message) if apply else runtime.pending_intents.matches_answer(message)
		if not admitted:
			if apply:
				runtime._refuse(message, GameplayNetworkRuntime.REASON_ALREADY_APPLIED)
			return false
	if not apply:
		return true
	var accepted: bool = message.kind == GameplayNetMessage.Kind.ACTIVATION_CONFIRM
	if accepted:
		runtime.journal.accept(message.prediction_key)
	else:
		_reject(runtime, message.prediction_key, message.entity)
	runtime.activation_answered.emit(message.prediction_key, message.activation, accepted)
	return true


static func _reject(runtime: GameplayNetworkRuntime, key: GameplayPredictionKey, entity: GameplayNetEntityId) -> void:
	var outcome: GameplayPredictionRejection = runtime.journal.reject_routed(key, entity, runtime.state.exchange)
	if outcome.requires_reconciliation():
		for value: int in outcome.unresolved_entities():
			runtime.state.request_reconciliation(GameplayNetEntityId.of(value))
		runtime.prediction_reconciliation_required.emit(entity, outcome)


func reconnected(remote_peer: int) -> void:
	var runtime: GameplayNetworkRuntime = _runtime.get_ref() as GameplayNetworkRuntime
	if runtime == null or runtime.is_authority() or remote_peer != 1 or runtime.transport == null:
		return
	if not runtime.activation.require_effective_grants:
		return
	runtime.peer = runtime.transport.local_peer()
	for asc: AbilitySystemComponent in runtime.registry.registered_ascs():
		runtime.state.request_reconciliation(runtime.registry.entity_for(asc))


func attached(id: GameplayNetEntityId) -> void:
	var runtime: GameplayNetworkRuntime = _runtime.get_ref() as GameplayNetworkRuntime
	if runtime != null and not runtime.is_authority() and runtime.activation.require_effective_grants and runtime.transport != null and runtime.transport.session_ready(1):
		runtime.state.request_reconciliation(id)
