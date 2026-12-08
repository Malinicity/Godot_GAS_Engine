## Effect component capabilities, including transactional grant operations.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectComponentTargetPort extends GameplayEffectGrantRetirementPort



func matches(_query: GameplayTagQuery) -> bool:
	return false


func prepare_grant(
	_scene: PackedScene, _level: float, _input_id: int, _source: GameplayAbilitySource
) -> PreparedAbilityGrant:
	var result: PreparedAbilityGrant = PreparedAbilityGrant.new()
	result.validation.status = AbilityGrantValidationResult.Status.INVALID_DEFINITION
	return result


func prepare_script_grant(
	_script: GDScript, _level: float, _input_id: int, _source: GameplayAbilitySource
) -> PreparedAbilityGrant:
	# Unsupported adapters refuse through their existing preparation contract.
	return prepare_grant(null, _level, _input_id, _source)


func discard_grant(_prepared: PreparedAbilityGrant) -> void:
	pass


func commit_grant(_prepared: PreparedAbilityGrant) -> GameplayAbilityHandle:
	return GameplayAbilityHandle.new()



func retire_failed_effect(_active: ActiveGameplayEffect) -> void:
	pass


func cancel_matching(_query: GameplayTagQuery) -> void:
	pass
