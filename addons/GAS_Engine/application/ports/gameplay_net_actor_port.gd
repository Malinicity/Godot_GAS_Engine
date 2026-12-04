## Entity capabilities used by network admission and delivery.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetActorPort extends RefCounted


func identity() -> GameplayNetEntityId:
	return GameplayNetEntityId.new()


func execution_of(_definition: Resource) -> GameplayAbility.NetExecutionPolicy:
	return GameplayAbility.NetExecutionPolicy.LOCAL_ONLY


func security_of(_definition: Resource) -> GameplayAbility.NetSecurityPolicy:
	return GameplayAbility.NetSecurityPolicy.CLIENT_OR_SERVER


func replicates_input(_definition: Resource) -> bool:
	return false


func input_slot(_definition: Resource) -> int:
	return GameplayNetMessage.NO_INPUT


func grants() -> Array[GameplayAbilitySpec]:
	var empty: Array[GameplayAbilitySpec] = []
	return empty


func deliver_input(_spec: GameplayAbilitySpec, _pressed: bool) -> void:
	pass


func accept_aim(
	_activation: GameplayNetActivationId, _aim: GameplayAbilityTargetData, _apply: bool
) -> StringName:
	return GameplayNetCommandPort.REASON_TARGET_UNREACHABLE


func deliver_self_event(_tag: StringName, _magnitude: float) -> void:
	pass
