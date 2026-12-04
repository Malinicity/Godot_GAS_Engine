## Output port for queued commands. The compatibility activation result is
## retained until the separate immutable activation-result migration.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCommandExecutionPort extends RefCounted

enum Retirement { IMMEDIATE, AFTER_ACTIVE_END }


func entity_identity() -> int:
	return 0


func is_available() -> bool:
	return false


func activate(_handle: GameplayAbilityHandle) -> GameplayAbilityActivationResult:
	return null


func retire(_handle: GameplayAbilityHandle, _policy: GameplayCommandExecutionPort.Retirement) -> bool:
	return false


func send_self_event(_tag: StringName, _magnitude: float) -> bool:
	return false
