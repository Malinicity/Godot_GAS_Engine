## Weakly bound effect command adapter. No lookup through the ASC facade.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectLifecycleCommands extends GameplayEffectLifecyclePort

var _runtime: WeakRef = null


func bind(runtime: GameplayEffectRuntime) -> void:
	_runtime = weakref(runtime) if runtime != null else null


func _target() -> GameplayEffectRuntime:
	return _runtime.get_ref() as GameplayEffectRuntime if _runtime != null else null


func remove_effect(
	active: ActiveGameplayEffect, reason: ActiveGameplayEffect.RemovalReason = ActiveGameplayEffect.RemovalReason.EXPLICIT
) -> void:
	var runtime: GameplayEffectRuntime = _target()
	if runtime != null:
		runtime.remove(active, reason)


func tick(active: ActiveGameplayEffect) -> void:
	var runtime: GameplayEffectRuntime = _target()
	if runtime != null:
		runtime.run_periodic_tick(active)


func expire(active: ActiveGameplayEffect) -> void:
	var runtime: GameplayEffectRuntime = _target()
	if runtime != null:
		runtime.expire(active)
