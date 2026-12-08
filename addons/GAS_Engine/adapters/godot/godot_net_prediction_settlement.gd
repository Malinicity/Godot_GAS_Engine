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
	if runtime == null or _polling or runtime.journal.is_mutating():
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
	runtime.journal.abort_active()
	for intent: GameplayNetPendingIntents.Intent in runtime.pending_intents.drain():
		if runtime.journal.is_mutating():
			_expire.call_deferred(runtime, intent)
		else:
			_expire(runtime, intent)


func _expire(runtime: GameplayNetworkRuntime, intent: GameplayNetPendingIntents.Intent) -> void:
	var id: GameplayNetEntityId = GameplayNetEntityId.of(intent.entity)
	var key: GameplayPredictionKey = GameplayPredictionKey.of(intent.peer, intent.key)
	if intent.admitted_run == 0:
		_reject(runtime, key, id)
	if runtime.registry.asc_for(id) != null:
		runtime.state.request_reconciliation(id)
	runtime.activation_timed_out.emit(key, id)
	if intent.admitted_run == 0:
		runtime.activation_answered.emit(key, null, false)


func settle(message: GameplayNetMessage, apply: bool) -> bool:
	var runtime: GameplayNetworkRuntime = _runtime.get_ref() as GameplayNetworkRuntime
	if runtime == null:
		return false
	if runtime.activation.require_effective_grants:
		if runtime.journal.is_mutating():
			return false
		return _settle_strict(runtime, message, apply)
	if message.kind == GameplayNetMessage.Kind.ACTIVATION_FINISHED or message.kind == GameplayNetMessage.Kind.ACTIVATION_CANCELLED:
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


func _settle_strict(runtime: GameplayNetworkRuntime, message: GameplayNetMessage, apply: bool) -> bool:
	var intent: GameplayNetPendingIntents.Intent = runtime.pending_intents.bound_intent(message)
	if intent == null or message.activation == null or not message.activation.is_valid() or not message.activation.entity.same_as(message.entity) or message.activation.sequence <= 0 or (intent.admitted_run != 0 and intent.admitted_run != message.activation.sequence):
		if apply:
			runtime._refuse(message, GameplayNetworkRuntime.REASON_ALREADY_APPLIED)
		return false
	if not apply:
		return true
	var key: GameplayPredictionKey = GameplayPredictionKey.of(intent.peer, intent.key)
	var entity: GameplayNetEntityId = GameplayNetEntityId.of(intent.entity)
	var assigned: GameplayNetActivationId = GameplayNetActivationId.of(entity, message.activation.sequence)
	if message.kind == GameplayNetMessage.Kind.ACTIVATION_REJECT:
		runtime.pending_intents.consume_answer(message)
		if intent.admitted_run != 0:
			# Ownership/session loss after admission is uncertainty, not a rollback.
			_expire(runtime, intent)
		else:
			_reject(runtime, key, entity)
			runtime.activation_answered.emit(key, assigned, false)
		return true
	var terminal: bool = message.kind == GameplayNetMessage.Kind.ACTIVATION_FINISHED or message.kind == GameplayNetMessage.Kind.ACTIVATION_CANCELLED
	var success: bool = message.kind == GameplayNetMessage.Kind.ACTIVATION_FINISHED
	var first: bool = intent.admitted_run == 0
	runtime.pending_intents.mark_admitted(intent, assigned.sequence, Time.get_ticks_msec())
	if terminal:
		runtime.pending_intents.consume_answer(message)
	if first:
		runtime.journal.accept_separate(key, runtime.pending_intents.lease_keys(intent.peer))
		if intent.prediction_reversed:
			runtime.state.request_reconciliation(entity)
		runtime.activation_answered.emit(GameplayPredictionKey.of(intent.peer, intent.key), GameplayNetActivationId.of(GameplayNetEntityId.of(intent.entity), assigned.sequence), true)
	if terminal:
		runtime.activation_terminal.emit(key, assigned, success)
	return true


static func _reject(runtime: GameplayNetworkRuntime, key: GameplayPredictionKey, entity: GameplayNetEntityId) -> void:
	var descendants: Array[int] = runtime.pending_intents.invalidate_descendants(key)
	var outcome: GameplayPredictionRejection = runtime.journal.reject_routed(key, entity, runtime.state.exchange)
	for value: int in descendants:
		runtime.state.request_reconciliation(GameplayNetEntityId.of(value))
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


func reservation_unresolved(entity: GameplayNetEntityId) -> void:
	var runtime: GameplayNetworkRuntime = _runtime.get_ref() as GameplayNetworkRuntime
	if runtime != null:
		runtime.state.request_reconciliation(entity)


func attached(id: GameplayNetEntityId) -> void:
	var runtime: GameplayNetworkRuntime = _runtime.get_ref() as GameplayNetworkRuntime
	if runtime != null and not runtime.is_authority() and runtime.activation.require_effective_grants and runtime.transport != null and runtime.transport.session_ready(1):
		runtime.state.request_reconciliation(id)
