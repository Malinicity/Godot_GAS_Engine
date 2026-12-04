## Ability source and instance lifecycle port. Native scene operations are adapter responsibilities.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityInstancingPort extends RefCounted

signal retirement_ready(handle: GameplayAbilityHandle)

var registry: GameplayAbilityGrantRegistry = null


func prepare_grant(
	_source_definition: Resource, _level: float, _input_id: int, _source: GameplayAbilitySource
) -> PreparedAbilityGrant:
	var result: PreparedAbilityGrant = PreparedAbilityGrant.new()
	result.validation.status = AbilityGrantValidationResult.Status.INVALID_DEFINITION
	return result


func instance_for_activation(_spec: GameplayAbilitySpec) -> GameplayAbility:
	return null


func adopt_grant(_spec: GameplayAbilitySpec, _instance: GameplayAbility) -> void:
	pass


func retire_instance(_instance: GameplayAbility) -> void:
	pass


func deliver_input(_instance: GameplayAbility, _pressed: bool, _execution: bool) -> void:
	pass


func mark_pending_removal(_spec: GameplayAbilitySpec) -> void:
	pass


func dispose() -> void:
	registry = null


func owns_instance(_instance: GameplayAbility) -> bool:
	return false
