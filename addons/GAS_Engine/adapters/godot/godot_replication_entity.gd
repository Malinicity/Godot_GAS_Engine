## Scene-facing replication state access.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotReplicationEntity extends GameplayReplicationEntityPort

var _owner: AbilitySystemComponent = null
var _registry: GameplayNetRegistry = null


func _init(owner: AbilitySystemComponent, registry: GameplayNetRegistry = null) -> void:
	_owner = owner
	_registry = registry


func is_available() -> bool:
	return is_instance_valid(_owner) and not _owner._disposed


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


func grants() -> Array[GameplayNetGrantReading]:
	var found: Array[GameplayNetGrantReading] = []
	if not is_available() or _registry == null:
		return found
	for spec: GameplayAbilitySpec in _owner.get_ability_specs():
		if spec == null or spec.definition == null:
			continue
		var named: GameplayNetDefinitionId = _registry.register_definition(spec.definition.source_resource())
		if named.is_valid():
			var running: bool = (
				spec.active_count > 0
				and spec.definition.replication_policy == GameplayAbility.ReplicationPolicy.REPLICATE_YES
			)
			found.append(GameplayNetGrantReading.new(named.value, running))
	return found


func effect_readings() -> Array[GameplayNetEffectState]:
	var found: Array[GameplayNetEffectState] = []
	if not is_available() or _registry == null:
		return found
	for active: ActiveGameplayEffect in _owner.get_active_effects():
		var named: GameplayNetDefinitionId = _registry.register_definition(active.get_effect_def())
		if not named.is_valid():
			continue
		var reading: GameplayNetEffectState = GameplayNetEffectState.of(
			_registry.net_effect_id(active.handle), named.value
		)
		reading.stack_count = active.stack_count
		reading.time_remaining = active.time_remaining
		reading.remaining_turns = active.spec.remaining_turns
		reading.inhibited = active.inhibited
		found.append(reading)
	return found


func cue_tags() -> Array[StringName]:
	var found: Array[StringName] = []
	if not is_available():
		return found
	for active: ActiveGameplayEffect in _owner.get_active_effects():
		for binding: GameplayCueBinding in active.get_effect_def().get_persistent_cue_bindings():
			if binding.replication != GameplayCueBinding.Replication.LOCAL_ONLY and not found.has(binding.cue_tag):
				found.append(binding.cue_tag)
	return found


func accepts_attribute(name: StringName) -> bool:
	return is_available() and _owner.attributes.find(name) != null


func write_attribute(
	name: StringName, has_base: bool, base: float, has_current: bool, current: float
) -> bool:
	if not accepts_attribute(name):
		return false
	var result: AttributeMutationResult = _owner.apply_replicated_attribute(name, has_base, base, has_current, current)
	return result != null and result.is_ok() and is_available()


func add_tag(tag: StringName) -> void:
	if is_available():
		_owner.add_tag(tag)


func remove_tag(tag: StringName) -> void:
	if is_available():
		_owner.remove_tag(tag)
