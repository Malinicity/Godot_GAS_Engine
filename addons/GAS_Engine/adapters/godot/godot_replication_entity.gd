## Scene-facing replication state access.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotReplicationEntity extends GameplayReplicationEntityPort

var _owner: AbilitySystemComponent = null
var _registry: GameplayNetRegistry = null
var _pinned_id: GameplayNetEntityId = null
var _pinned_generation: int = -1


func _init(owner: AbilitySystemComponent, registry: GameplayNetRegistry = null, pin_registration: bool = false) -> void:
	_owner = owner
	_registry = registry
	if pin_registration and registry != null and is_instance_valid(owner):
		_pinned_id = registry.entity_for(owner)
		_pinned_generation = owner.effects.generation()


func is_available() -> bool:
	return is_instance_valid(_owner) and not _owner._disposed and (_pinned_id == null or (_registry.asc_for(_pinned_id) == _owner and _owner.effects.accepts_generation(_pinned_generation)))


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
		for binding: GameplayCueBinding in active.lifetime_definition().persistent_cues():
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

## One replication row owns both value axes and their storage revisions.
class AttributeReading extends RefCounted:
	var name: StringName = &""
	var storage: AttributeData = null
	var base_revision: int = -1
	var current_revision: int = -1
	var before_current: float = 0.0
	var has_base: bool = false
	var has_current: bool = false
	var base: float = 0.0
	var current: float = 0.0
	var staged: AttributeBaseMutation = null

	func matches(runtime: GameplayAttributeRuntime) -> bool:
		return runtime.find(name) == storage and storage.base_revision() == base_revision and storage.current_revision() == current_revision


func apply_atomic(
	state: GameplayNetState, names: Array[StringName], desired: Dictionary[StringName, int]
) -> bool:
	if not is_available() or not _owner.can_accept_gameplay():
		return false
	var epoch: int = _owner.effects.generation()
	var runtime: GameplayAttributeRuntime = _owner.attributes
	var delta: bool = state.is_delta()
	var tag_revision: int = _owner.tags.revision()
	var rows: Array[AttributeReading] = []
	var old_tags: Dictionary[StringName, int] = {}
	var canonical: Dictionary[StringName, int] = {}
	for tag: StringName in desired:
		var key: StringName = GameplayTagRedirects.resolve(tag)
		if key == &"" or canonical.has(key):
			return false
		canonical[key] = desired[tag]
		old_tags[key] = _owner.tags.count_exact(key)
	for name: StringName in names:
		var row: AttributeReading = _capture_reading(state, name)
		if row == null:
			return false
		rows.append(row)

	var writes: Array[AttributeBaseMutation] = []
	for row: AttributeReading in rows:
		if not _current_epoch(epoch) or not _stage_reading(row):
			return false
		if row.staged != null:
			writes.append(row.staged)

	if not _current_epoch(epoch) or _owner.attributes != runtime or _owner.tags.revision() != tag_revision:
		return false
	for row: AttributeReading in rows:
		if not row.matches(_owner.attributes):
			return false
	for tag: StringName in old_tags:
		if _owner.tags.count_exact(tag) != old_tags[tag]:
			return false
	if not delta:
		for tag: StringName in _owner.tags.active_tags():
			if not canonical.has(tag):
				return false
	if not _bounds_accept_readings(rows):
		return false
	if not GameplayAttributeWriteJournal.commit_prepared_batch(_owner.attributes, writes):
		return false

	var mutations: Array[AttributeMutationResult] = []
	for row: AttributeReading in rows:
		row.storage.invalidate_base_receipts()
		row.storage.write_current_from_replication(row.current)
		if not is_equal_approx(row.before_current, row.current):
			var mutation: AttributeMutationResult = AttributeMutationResult.new()
			mutation.attribute_name = row.name
			mutation.old_current_value = row.before_current
			mutation.new_current_value = row.current
			mutation.current_changed = true
			mutations.append(mutation)
	# Even an equal authoritative reading retires prior prediction ownership.
	if not delta or not canonical.is_empty():
		_owner.tags.invalidate_receipts()
	var notifications: Array[GameplayTagState.ChangeReceipt] = _commit_tags(canonical)
	# This is the commit point. User code runs only after every native write.
	GodotAttributePublication.publish_batch(_owner, mutations, null)
	for receipt: GameplayTagState.ChangeReceipt in notifications:
		if not _current_epoch(epoch):
			return true
		_owner.emit_tag_change(receipt.tag, int(receipt.change) as GameplayTagRuntime.Change, receipt.count_after, receipt.ancestors)
	return true


## A replicated reading supplies authoritative currents; never recompute a
## different local dependency plan over a potentially reduced projection.
func _bounds_accept_readings(rows: Array[AttributeReading]) -> bool:
	var bounds: Dictionary[StringName, StringName] = _owner.attributes.dependent_bounds()
	if bounds.is_empty():
		return true
	var bases: Dictionary[StringName, float] = {}
	var currents: Dictionary[StringName, float] = {}
	for name: StringName in _owner.attributes.all_attribute_names():
		bases[name] = _owner.attributes.get_base_value(name)
		currents[name] = _owner.attributes.get_current_value(name)
	for row: AttributeReading in rows:
		bases[row.name] = row.staged.committed_base_value if row.staged != null else row.storage.base_value
		currents[row.name] = row.current
	for name: StringName in bounds:
		var limit: StringName = bounds[name]
		if not bases.has(name) or not currents.has(limit):
			return false
		if bases[name] > currents[limit] or currents[name] > currents[limit]:
			return false
	return true


func _current_epoch(epoch: int) -> bool:
	return is_available() and _owner.can_accept_gameplay() and _owner.effects.accepts_generation(epoch)


func _capture_reading(state: GameplayNetState, name: StringName) -> AttributeReading:
	var storage: AttributeData = _owner.attributes.find(name)
	if storage == null:
		return null
	var row: AttributeReading = AttributeReading.new()
	row.name = name
	row.storage = storage
	row.base_revision = storage.base_revision()
	row.current_revision = storage.current_revision()
	row.before_current = storage.current_value
	row.has_base = state.attributes.has(name)
	row.has_current = state.current_attributes.has(name)
	row.base = state.attributes.get(name, storage.base_value)
	row.current = state.current_attributes.get(name, storage.current_value)
	return row


func _stage_reading(row: AttributeReading) -> bool:
	if not row.matches(_owner.attributes):
		return false
	if row.has_base:
		row.staged = _owner.attributes.stage_base_write(row.name, row.base)
		if row.staged == null:
			return false
		if not row.has_current:
			var evaluation: AttributeEvaluationResult = _owner.attributes.evaluate(row.name, row.staged)
			if not evaluation.is_ok():
				return false
			row.current = evaluation.final_value
	return is_finite(row.current) and row.matches(_owner.attributes)


func _commit_tags(desired: Dictionary[StringName, int]) -> Array[GameplayTagState.ChangeReceipt]:
	var notifications: Array[GameplayTagState.ChangeReceipt] = []
	for tag: StringName in desired:
		notifications.append_array(_owner.tags.stage_exact_count(tag, desired[tag]))
	return notifications
