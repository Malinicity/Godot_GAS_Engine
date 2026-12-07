## Recipient-filtered replication projection, diff and application over values and capabilities.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayReplicationUseCase extends RefCounted


enum Mode { FULL, MIXED, MINIMAL }


static func snapshot_from(
	entity: GameplayReplicationEntityPort, mode: GameplayReplicationUseCase.Mode = Mode.FULL,
	for_owner: bool = true
) -> GameplayNetState:
	var state: GameplayNetState = GameplayNetState.snapshot()
	if entity == null or not entity.is_available():
		return state
	for name: StringName in entity.attribute_names():
		state.attributes[name] = entity.base_value(name)
		state.current_attributes[name] = entity.current_value(name)
	for tag: StringName in entity.tag_names():
		state.tags[tag] = entity.tag_count(tag)
	for grant: GameplayNetGrantReading in entity.grants():
		state.abilities.append(grant.definition_id())
		if for_owner and grant.is_running():
			state.running_abilities.append(grant.definition_id())
	state.cues.assign(entity.cue_tags())
	if mode == Mode.FULL or (mode == Mode.MIXED and for_owner):
		for reading: GameplayNetEffectState in entity.effect_readings():
			state.effects.append(reading.copied())
	return state


## What changed between two readings.
##
## Both directions, because a delta that only carried what appeared would leave
## a client holding every buff that ever landed on a character.
static func delta_between(
	before: GameplayNetState, after: GameplayNetState
) -> GameplayNetState:
	var change: GameplayNetState = GameplayNetState.delta()
	if before == null or after == null:
		return change

	for name: StringName in after.attributes:
		if not before.attributes.has(name) or not is_equal_approx(
			before.attributes[name], after.attributes[name]
		):
			change.attributes[name] = after.attributes[name]
	for name: StringName in after.current_attributes:
		if not before.current_attributes.has(name) or not is_equal_approx(
			before.current_attributes[name], after.current_attributes[name]
		):
			change.current_attributes[name] = after.current_attributes[name]
	for tag: StringName in after.tags:
		if before.tags.get(tag, 0) != after.tags[tag]:
			change.tags[tag] = after.tags[tag]
	for tag: StringName in before.tags:
		if not after.tags.has(tag):
			change.removed_tags.append(tag)

	_diff_lists(before.abilities, after.abilities, change.abilities, change.revoked_abilities)
	_diff_lists(
		before.running_abilities,
		after.running_abilities,
		change.running_abilities,
		change.stopped_abilities
	)
	_diff_cues(before.cues, after.cues, change)
	_diff_effects(before, after, change)
	return change


## What appeared and what went away, for two lists of ids.
static func _diff_lists(
	before: Array[int], after: Array[int], appeared: Array[int], gone: Array[int]
) -> void:
	for one: int in after:
		if not before.has(one):
			appeared.append(one)
	for one: int in before:
		if not after.has(one):
			gone.append(one)


static func _diff_cues(
	before: Array[StringName], after: Array[StringName], change: GameplayNetState
) -> void:
	for tag: StringName in after:
		if not before.has(tag):
			change.cues.append(tag)
	for tag: StringName in before:
		if not after.has(tag):
			change.ended_cues.append(tag)


## An effect is news when it appeared or when any of its readings moved: one
## more stack, less time left, newly inhibited.
static func _diff_effects(
	before: GameplayNetState, after: GameplayNetState, change: GameplayNetState
) -> void:
	for one: GameplayNetEffectState in after.effects:
		if not one.same_as(before.effect(one.id)):
			change.effects.append(one.copied())
	for one: GameplayNetEffectState in before.effects:
		if after.effect(one.id) == null:
			change.ended_effects.append(one.id)


static func apply_to(state: GameplayNetState, entity: GameplayReplicationEntityPort) -> bool:
	if state == null or entity == null or not entity.is_available():
		return false
	if not GameplayNetState.valid_tag_counts(state.tags):
		return false
	var desired: Dictionary[StringName, int] = _desired_tags(state, entity)
	if not _tag_work_fits(desired, entity):
		return false
	var names: Array[StringName] = _attribute_names_in(state)
	for name: StringName in names:
		if not entity.accepts_attribute(name):
			return false
		if not is_finite(state.attributes.get(name, 0.0)) or not is_finite(state.current_attributes.get(name, 0.0)):
			return false
	for name: StringName in names:
		if not entity.is_available() or not entity.write_attribute(
			name, state.attributes.has(name), state.attributes.get(name, 0.0),
			state.current_attributes.has(name), state.current_attributes.get(name, 0.0)
		):
			return false
	var remaining: int = GameplayNetState.MAX_TAG_MUTATIONS
	for tag: StringName in desired:
		if not entity.is_available():
			return false
		var held: int = entity.tag_count(tag)
		if held < 0 or held > GameplayNetState.MAX_TAG_MUTATIONS:
			return false
		var work: int = absi(desired[tag] - held)
		if work > remaining or not _hold_exactly(entity, tag, desired[tag], held):
			return false
		remaining -= work
	for tag: StringName in desired:
		if not entity.is_available() or entity.tag_count(tag) != desired[tag]:
			return false
	if not state.is_delta():
		for tag: StringName in entity.tag_names():
			if not desired.has(tag):
				return false
	return entity.is_available()


## Every attribute this reading says anything about, base or current, each
## named once - the two dictionaries do not always agree on which attributes
## they mention, a buff moving current with no base changed under it being
## the ordinary case rather than the exception.
static func _attribute_names_in(state: GameplayNetState) -> Array[StringName]:
	var names: Array[StringName] = []
	for name: StringName in state.attributes:
		names.append(name)
	for name: StringName in state.current_attributes:
		if not names.has(name):
			names.append(name)
	return names


## Removals take precedence. An absent snapshot tag must be removed.
static func _desired_tags(state: GameplayNetState, entity: GameplayReplicationEntityPort) -> Dictionary[StringName, int]:
	var desired: Dictionary[StringName, int] = state.tags.duplicate()
	for tag: StringName in state.removed_tags:
		desired[tag] = 0
	if not state.is_delta():
		for tag: StringName in entity.tag_names():
			if not desired.has(tag):
				desired[tag] = 0
	return desired


static func _tag_work_fits(desired: Dictionary[StringName, int], entity: GameplayReplicationEntityPort) -> bool:
	var remaining: int = GameplayNetState.MAX_TAG_MUTATIONS
	for tag: StringName in desired:
		if tag == &"" or not entity.is_available():
			return false
		var held: int = entity.tag_count(tag)
		if held < 0 or held > GameplayNetState.MAX_TAG_MUTATIONS:
			return false
		var work: int = absi(desired[tag] - held)
		if work > remaining:
			return false
		remaining -= work
	return true


## Keep per-reference notifications, but refuse unexpected count drift.
static func _hold_exactly(entity: GameplayReplicationEntityPort, tag: StringName, wanted: int, held: int) -> bool:
	while held != wanted:
		if not entity.is_available() or entity.tag_count(tag) != held:
			return false
		if held < wanted:
			entity.add_tag(tag)
			held += 1
		else:
			entity.remove_tag(tag)
			held -= 1
	return entity.is_available() and entity.tag_count(tag) == wanted
