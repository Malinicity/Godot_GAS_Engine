## Shared Godot output adapter for committed and reactive attribute changes.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotAttributePublication extends RefCounted


static func recompose(
	attributes: GameplayAttributeRuntime, owner: AbilitySystemComponent, source_spec: GameplayEffectSpec
) -> void:
	for mutation: AttributeMutationResult in attributes.recompose_all():
		if not mutation.current_changed:
			continue
		publish(owner, mutation, source_spec)


static func publish(
	owner: AbilitySystemComponent, mutation: AttributeMutationResult, source_spec: GameplayEffectSpec
) -> void:
	if is_instance_valid(owner) and mutation.current_changed:
		owner.emit_attribute_changed(mutation, source_spec)
