## Weakly bound effect command adapter. No lookup through the ASC facade.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectLifecycleCommands extends GameplayEffectLifecyclePort

var _runtime: WeakRef = null
var ingress: GameplayIngressLedger = null


func bind(runtime: GameplayEffectRuntime) -> void:
	_runtime = weakref(runtime) if runtime != null else null


func _target() -> GameplayEffectRuntime:
	return _runtime.get_ref() as GameplayEffectRuntime if _runtime != null else null


func remove_effect(
	handle: GameplayEffectHandle, reason: GameplayEffectRemovalReason.Code = GameplayEffectRemovalReason.Code.EXPLICIT
) -> void:
	var runtime: GameplayEffectRuntime = _target()
	if runtime != null:
		var active: ActiveGameplayEffect = runtime.handles.resolve(handle)
		if active != null:
			runtime.remove(active, int(reason) as ActiveGameplayEffect.RemovalReason)


func tick(handle: GameplayEffectHandle) -> void:
	var runtime: GameplayEffectRuntime = _target()
	if runtime != null:
		var active: ActiveGameplayEffect = runtime.handles.resolve(handle)
		if active != null:
			var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.TICK) if ingress != null else null
			runtime.run_periodic_tick(active)
			if ingress != null:
				ingress.finish(span, true)


func expire(handle: GameplayEffectHandle) -> void:
	var runtime: GameplayEffectRuntime = _target()
	if runtime != null:
		var active: ActiveGameplayEffect = runtime.handles.resolve(handle)
		if active != null:
			var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.EXPIRE) if ingress != null else null
			runtime.expire(active)
			if ingress != null:
				ingress.finish(span, true)
