## Grant retirement protocol; only semantic rows and handles cross this boundary.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayGrantLifecyclePort extends RefCounted


signal retirement_ready(handle: GameplayAbilityHandle)

var registry: GameplayAbilityGrantRegistry = null


## True means native end listeners still need to be connected.
func begin_retirement(row: GameplayAbilityGrantState) -> bool:
	if row == null:
		return false
	if row.active_count <= 0:
		retirement_ready.emit(row.handle)
		return false
	row.pending_remove = true
	return true


func notify_if_retired(row: GameplayAbilityGrantState) -> void:
	if row != null and row.pending_remove and row.active_count <= 0 and registry != null:
		if registry.resolve(row.handle) == row:
			retirement_ready.emit(row.handle)


func dispose() -> void:
	registry = null
