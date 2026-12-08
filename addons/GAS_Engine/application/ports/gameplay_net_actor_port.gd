## Entity capabilities used by network admission and delivery.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetActorPort extends RefCounted


func identity() -> GameplayNetEntityId:
	return GameplayNetEntityId.new()


func execution_of(_definition: Resource) -> GameplayNetworkRules.Execution:
	return GameplayNetworkRules.Execution.LOCAL_ONLY


func security_of(_definition: Resource) -> GameplayNetworkRules.Security:
	return GameplayNetworkRules.Security.CLIENT_OR_SERVER


func replicates_input(_definition: Resource) -> bool:
	return false


func input_slot(_definition: Resource) -> int:
	return GameplayNetMessage.NO_INPUT


## Effective-grant authority path; no authored scene fallback.
func effective_start_allowed(_definition: Resource) -> bool:
	return false


func start_effective(_definition: Resource, _assigned: GameplayNetActivationId) -> bool:
	return false


func input_grants(_definition: Resource) -> Array[GameplayRemoteInputGrant]:
	var empty: Array[GameplayRemoteInputGrant] = []
	return empty


func deliver_input(_handle: GameplayAbilityHandle, _pressed: bool) -> void:
	pass


func accept_aim(
	_activation: GameplayNetActivationId, _aim: GameplayAbilityTargetData, _apply: bool
) -> StringName:
	return GameplayNetCommandPort.REASON_TARGET_UNREACHABLE


func deliver_self_event(_tag: StringName, _magnitude: float) -> void:
	pass
