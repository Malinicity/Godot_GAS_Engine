## Output port for queued commands; activation returns an immutable receipt.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCommandExecutionPort extends RefCounted

enum Retirement { IMMEDIATE, AFTER_ACTIVE_END }

## Opaque but semantically distinct envelopes. The native adapter captures
## and interprets their concrete contents without importing scene types.
class ActivationPayload extends RefCounted:
	pass

class EventPayload extends RefCounted:
	pass

class TargetPayload extends RefCounted:
	pass


func entity_identity() -> int:
	return 0


func is_available() -> bool:
	return false


func activate(_handle: GameplayAbilityHandle) -> GameplayAbilityActivationReceipt:
	return null


func retire(_handle: GameplayAbilityHandle, _policy: GameplayCommandExecutionPort.Retirement) -> bool:
	return false


func send_self_event(_tag: StringName, _magnitude: float) -> bool:
	return false


func activate_captured(_handle: GameplayAbilityHandle, _payload: ActivationPayload) -> GameplayAbilityActivationReceipt:
	return null


func send_event_captured(_payload: EventPayload) -> bool:
	return false


func cancel_activation(_handle: GameplayAbilityHandle, _identity: int) -> bool:
	return false


func submit_target_captured(_handle: GameplayAbilityHandle, _identity: int, _payload: TargetPayload) -> bool:
	return false
