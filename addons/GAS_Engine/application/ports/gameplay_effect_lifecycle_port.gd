## Effect transition commands; callers never need the owning coordinator.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectLifecyclePort extends RefCounted


func remove_effect(
	_active: ActiveGameplayEffect, _reason: ActiveGameplayEffect.RemovalReason = ActiveGameplayEffect.RemovalReason.EXPLICIT
) -> void:
	pass


func tick(_active: ActiveGameplayEffect) -> void:
	pass


func expire(_active: ActiveGameplayEffect) -> void:
	pass
