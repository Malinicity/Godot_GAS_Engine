## Effect transition commands; callers never need the owning coordinator.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectLifecyclePort extends RefCounted


func remove_effect(
	_handle: GameplayEffectHandle, _reason: GameplayEffectRemovalReason.Code = GameplayEffectRemovalReason.Code.EXPLICIT
) -> void:
	pass


func tick(_handle: GameplayEffectHandle) -> void:
	pass


func expire(_handle: GameplayEffectHandle) -> void:
	pass
