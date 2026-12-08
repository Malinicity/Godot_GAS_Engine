## Numeric correlation at the synchronous network boundary. The ingress
## ledger supplies process-local causality; wire IDs are correlation, not
## globally unique trace IDs. No messages, Nodes or payloads are retained.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotNetCausalTrace extends RefCounted

var _ledger: GameplayIngressLedger = GameplayIngressLedger.new()


func _init() -> void:
	_ledger.bind_owner(get_instance_id())


func observe(kind: GameplayIngressLedger.Kind, message: GameplayNetMessage, peer: int, epoch: int, action: Callable) -> bool:
	if message != null and kind == GameplayIngressLedger.Kind.NETWORK_PUBLISH:
		message.ensure_sequence()
	var span: GameplayIngressLedger.Span = _ledger.begin(kind, int(message.kind) if message != null else -1)
	span.started_usec = Time.get_ticks_usec()
	span.network_peer = peer
	span.network_epoch = epoch
	if message != null:
		span.network_entity = message.entity.value if message.entity != null else 0
		span.network_recipient = message.to_peer
		span.packet_sequence = message.sequence
		span.network_definition = message.definition.value if message.definition != null else 0
		span.network_run = message.activation.sequence if message.activation != null else 0
		if message.prediction_key != null:
			span.prediction_peer = message.prediction_key.peer
			span.prediction_value = message.prediction_key.value
	var accepted: bool = action.call() == true
	span.finished_usec = Time.get_ticks_usec()
	_ledger.finish(span, accepted)
	return accepted


func recent() -> Array[GameplayIngressLedger.Span]:
	return _ledger.recent()
