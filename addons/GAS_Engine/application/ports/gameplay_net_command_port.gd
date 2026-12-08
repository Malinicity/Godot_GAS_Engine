## Transport and registration operations required by request/activation policy.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetCommandPort extends RefCounted

const REASON_UNKNOWN_DEFINITION: StringName = &"unknown_definition"
const REASON_NOT_OWNED: StringName = &"not_owned"
const REASON_POLICY: StringName = &"policy_refuses"
const REASON_PEER_MISMATCH: StringName = &"peer_mismatch"
const REASON_TARGET_UNKNOWN: StringName = &"target_unknown"
const REASON_TARGET_UNREACHABLE: StringName = &"target_unreachable"
const REASON_TARGET_INVALID: StringName = &"target_invalid"
const REASON_ACTIVATION_UNKNOWN: StringName = &"activation_unknown"


func is_authority() -> bool:
	return false


func register_definition(_definition: Resource) -> GameplayNetDefinitionId:
	return GameplayNetDefinitionId.new()


func definition_for(_id: GameplayNetDefinitionId) -> Resource:
	return null


func actor_for(_id: GameplayNetEntityId) -> GameplayNetActorPort:
	return null


func owner_of(_id: GameplayNetEntityId) -> int:
	return GameplayNetRegistrationLedger.NO_PEER


func is_owned_by(id: GameplayNetEntityId, peer: int) -> bool:
	return peer != GameplayNetRegistrationLedger.NO_PEER and owner_of(id) == peer


func encode_aim(_data: GameplayAbilityTargetData) -> GameplayNetAim:
	return null


func decode_aim(_aim: GameplayNetAim) -> GameplayAbilityTargetData:
	return null


func encode_event(_event: GameplayEventData) -> GameplayEventWire:
	return null


func publish(_message: GameplayNetMessage) -> bool:
	return false


func refuse(_message: GameplayNetMessage, _reason: StringName) -> void:
	pass


func can_open_prediction() -> bool:
	return true


func discard_prediction(_key: GameplayPredictionKey) -> void:
	pass


func next_prediction() -> GameplayPredictionKey:
	return null


func open_prediction(_key: GameplayPredictionKey, _entity: GameplayNetEntityId) -> void:
	pass


func try_open_prediction(key: GameplayPredictionKey, entity: GameplayNetEntityId) -> bool:
	open_prediction(key, entity)
	return true


func notify_activation(
	_entity: GameplayNetEntityId, _definition: Resource,
	_key: GameplayPredictionKey, _assigned: GameplayNetActivationId
) -> void:
	pass
