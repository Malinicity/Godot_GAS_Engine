## Synchronous activation notifications. No concrete scene facade.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayActivationPublicationPort extends RefCounted


func publish_refused(
	_spec: GameplayAbilitySpec, _handle: GameplayAbilityHandle, _error: GameplayAbilityActivationVerdict.Code
) -> void:
	pass


func publish_started(
	_handle: GameplayAbilityHandle, _instance: GameplayAbility, _identity: int
) -> void:
	pass


func publish_granted(_handle: GameplayAbilityHandle) -> void:
	pass


func publish_legacy_refusal(_instance: GameplayAbility, _error: GameplayAbilityActivationVerdict.Code) -> void:
	pass
