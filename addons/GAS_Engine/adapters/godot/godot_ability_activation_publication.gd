## Publishes typed activation refusals through the legacy scene facade.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotAbilityActivationPublication extends RefCounted


static func refused(
	owner: AbilitySystemComponent, spec: GameplayAbilitySpec,
	handle: GameplayAbilityHandle, error: GameplayAbilityActivationVerdict.Code
) -> void:
	if not is_instance_valid(owner):
		return
	var legacy: AbilityRuntime.ActivationError = int(error) as AbilityRuntime.ActivationError
	owner.ability_activation_failed.emit(spec.per_actor_instance, legacy)
	if is_instance_valid(owner):
		owner.ability_activation_failed_with_tag.emit(handle, legacy, AbilityFailureTags.of(legacy))
