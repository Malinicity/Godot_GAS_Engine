## Effect-owned grant retirement by handle; native preparations and authored predicates stay outside.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectGrantRetirementPort extends RefCounted


func is_available() -> bool:
	return false


func retire_grant(_handle: GameplayAbilityHandle, _after_active: bool = false) -> void:
	pass
