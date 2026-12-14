## Exchange boundary for acknowledged state and recipient-isolated batches.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetExchangePort extends RefCounted

enum StateRefusal { UNKNOWN_ENTITY, OUT_OF_ORDER, NOTHING_TO_UPDATE }


func is_authority() -> bool:
	return false


func is_authority_peer(_peer: int) -> bool:
	return false


func requires_ack() -> bool:
	return false


## Local-only clock; test substitutes can advance without sleeping.
func can_request_reconciliation() -> bool:
	return false


func monotonic_msec() -> int:
	return 0


## Changes whenever the recipient's replication view changes; -1 is unavailable.
func visibility_for(_id: GameplayNetEntityId, _peer: int) -> int:
	return 0


func snapshot_for(_id: GameplayNetEntityId, _peer: int) -> GameplayNetState:
	return null


func resolve_prediction_target(_id: GameplayNetEntityId) -> GameplayPredictionReversalPort:
	return null


func resolve_entity(_id: GameplayNetEntityId) -> GameplayReplicationEntityPort:
	return null


func can_publish(_message: GameplayNetMessage) -> bool:
	return true


func publish(_message: GameplayNetMessage) -> bool:
	return false


func refuse_state(_message: GameplayNetMessage, _reason: GameplayNetExchangePort.StateRefusal) -> void:
	pass


func refuse_batch(_message: GameplayNetMessage, _reason: StringName) -> void:
	pass


func notify_activation(_entity: GameplayNetEntityId, _definition: GameplayNetDefinitionId, _running: bool) -> void:
	pass


func notify_state(_entity: GameplayNetEntityId, _state: GameplayNetState) -> void:
	pass


func invalidate(_message: GameplayNetMessage) -> void:
	pass


func admits_envelope(_message: GameplayNetMessage, _peer: int) -> bool:
	return false


func would_apply(_message: GameplayNetMessage, _peer: int) -> bool:
	return false


func receive(_message: GameplayNetMessage, _peer: int) -> bool:
	return false


func apply_atomic(_messages: Array[GameplayNetMessage]) -> bool:
	return false
