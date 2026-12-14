## Weakly bound effect command adapter. No lookup through the ASC facade.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectLifecycleCommands extends GameplayEffectLifecyclePort

var _runtime: WeakRef = null
var ingress: GameplayIngressLedger = null


func bind(runtime: GameplayEffectRuntime) -> void:
	_runtime = weakref(runtime) if runtime != null else null


func _target() -> GameplayEffectRuntime:
	var reference: Object = _runtime.get_ref() if _runtime != null else null
	return reference as GameplayEffectRuntime


func remove_effect(
	handle: GameplayEffectHandle, reason: GameplayEffectRemovalReason.Code = GameplayEffectRemovalReason.Code.EXPLICIT
) -> void:
	var runtime: GameplayEffectRuntime = _target()
	if runtime != null:
		var active: ActiveGameplayEffect = runtime.handles.resolve(handle)
		if active != null:
			runtime.remove(active, int(reason) as ActiveGameplayEffect.RemovalReason)


func tick(handle: GameplayEffectHandle) -> void:
	_run_scheduled_operation(handle, GameplayIngressLedger.Kind.TICK)


func expire(handle: GameplayEffectHandle) -> void:
	_run_scheduled_operation(handle, GameplayIngressLedger.Kind.EXPIRE)


## The same handle resolution and causal boundary govern both scheduled operations.
func _run_scheduled_operation(handle: GameplayEffectHandle, kind: GameplayIngressLedger.Kind) -> void:
	var runtime: GameplayEffectRuntime = _target()
	if runtime == null:
		return
	var active: ActiveGameplayEffect = runtime.handles.resolve(handle)
	if active == null:
		return
	var ledger: GameplayIngressLedger = ingress
	var span: GameplayIngressLedger.Span = ledger.begin(kind) if ledger != null else null
	match kind:
		GameplayIngressLedger.Kind.TICK:
			runtime.run_periodic_tick(active)
		GameplayIngressLedger.Kind.EXPIRE:
			runtime.expire(active)
	if ledger != null:
		ledger.finish(span, true)
