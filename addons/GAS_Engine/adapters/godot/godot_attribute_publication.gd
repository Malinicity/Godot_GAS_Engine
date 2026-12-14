## Shared Godot output adapter for committed and reactive attribute changes.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotAttributePublication extends RefCounted


static func recompose(
	attributes: GameplayAttributeRuntime, owner: AbilitySystemComponent, source_spec: GameplayEffectSpec
) -> void:
	publish_batch(owner, attributes.recompose_all(), source_spec)


## Every native value is already installed. Do not continue an old batch
## after a publication callback resets or disposes the entity.
static func publish_batch(
	owner: AbilitySystemComponent, mutations: Array[AttributeMutationResult], source_spec: GameplayEffectSpec
) -> void:
	if not is_instance_valid(owner):
		return
	var epoch: int = owner.effects.generation()
	for mutation: AttributeMutationResult in mutations:
		if not is_instance_valid(owner) or owner._disposed or owner.effects.generation() != epoch:
			return
		if not mutation.current_changed or not mutation.is_ok():
			continue
		var stored: AttributeData = owner.attributes.find(mutation.attribute_name)
		if stored != null and is_equal_approx(stored.current_value, mutation.new_current_value):
			publish(owner, mutation, source_spec)


static func publish(
	owner: AbilitySystemComponent, mutation: AttributeMutationResult, source_spec: GameplayEffectSpec
) -> void:
	if is_instance_valid(owner) and mutation.current_changed:
		owner.emit_attribute_changed(mutation, source_spec)
