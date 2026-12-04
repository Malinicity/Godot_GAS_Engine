## Scene-facing replication state access.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotReplicationEntity extends GameplayReplicationEntityPort

var _owner: AbilitySystemComponent = null


func _init(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner)


func attribute_names() -> Array[StringName]:
	var found: Array[StringName] = []
	if is_available():
		found.assign(_owner.attributes.all_attribute_names())
	return found


func base_value(name: StringName) -> float:
	return _owner.get_attribute_base(name) if is_available() else 0.0


func current_value(name: StringName) -> float:
	return _owner.get_attribute_current(name) if is_available() else 0.0


func tag_names() -> Array[StringName]:
	var found: Array[StringName] = []
	if is_available():
		found.assign(_owner.tags.active_tags())
	return found


func tag_count(tag: StringName) -> int:
	return _owner.tags.count_exact(tag) if is_available() else 0


func grants() -> Array[GameplayAbilitySpec]:
	var found: Array[GameplayAbilitySpec] = []
	if is_available():
		found.assign(_owner.get_ability_specs())
	return found


func active_effects() -> Array[ActiveGameplayEffect]:
	var found: Array[ActiveGameplayEffect] = []
	if is_available():
		found.assign(_owner.get_active_effects())
	return found


func write_attribute(
	name: StringName, has_base: bool, base: float, has_current: bool, current: float
) -> void:
	if is_available():
		_owner.apply_replicated_attribute(name, has_base, base, has_current, current)


func add_tag(tag: StringName) -> void:
	if is_available():
		_owner.add_tag(tag)


func remove_tag(tag: StringName) -> void:
	if is_available():
		_owner.remove_tag(tag)
