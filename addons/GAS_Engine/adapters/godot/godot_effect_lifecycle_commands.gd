## Scene-owned implementation of typed lifecycle commands.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectLifecycleCommands extends GameplayEffectLifecyclePort

var _owner: AbilitySystemComponent = null


func bind(owner: AbilitySystemComponent) -> void:
	_owner = owner


func remove_effect(
	active: ActiveGameplayEffect, reason: ActiveGameplayEffect.RemovalReason = ActiveGameplayEffect.RemovalReason.EXPLICIT
) -> void:
	if is_instance_valid(_owner):
		_owner.effects.remove(active, reason)


func tick(active: ActiveGameplayEffect) -> void:
	if is_instance_valid(_owner):
		_owner.effects.run_periodic_tick(active)
