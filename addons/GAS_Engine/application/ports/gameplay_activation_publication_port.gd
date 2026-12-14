## Synchronous activation notifications. No concrete scene facade.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayActivationPublicationPort extends RefCounted


func publish_refused(
	_instance_identity: int, _handle: GameplayAbilityHandle, _error: GameplayAbilityActivationVerdict.Code
) -> void:
	pass


func publish_started(
	_handle: GameplayAbilityHandle, _instance_identity: int, _identity: int
) -> void:
	pass


func publish_granted(_handle: GameplayAbilityHandle) -> void:
	pass


func publish_legacy_refusal(_instance_identity: int, _error: GameplayAbilityActivationVerdict.Code) -> void:
	pass
