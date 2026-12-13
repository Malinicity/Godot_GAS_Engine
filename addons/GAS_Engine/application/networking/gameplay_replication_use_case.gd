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

	# Avoid allocating temporary membership maps for empty wire cohorts.
	# A one-sided cohort must still emit every addition or retirement in order.
	if not before.abilities.is_empty() or not after.abilities.is_empty():
		_diff_lists(before.abilities, after.abilities, change.abilities, change.revoked_abilities)
	if not before.running_abilities.is_empty() or not after.running_abilities.is_empty():
		_diff_lists(
			before.running_abilities,
			after.running_abilities,
			change.running_abilities,
			change.stopped_abilities
		)
	if not before.cues.is_empty() or not after.cues.is_empty():
		_diff_cues(before.cues, after.cues, change)
	if not before.effects.is_empty() or not after.effects.is_empty():
		_diff_effects(before, after, change)
	return change


## What appeared and what went away, for two lists of ids.
static func _diff_lists(
	before: Array[int], after: Array[int], appeared: Array[int], gone: Array[int]
) -> void:
	# Local sets are not an authoritative order or a cached state. Preserve
	# duplicate occurrences and input order in the output exactly as before.
	var previous: Dictionary[int, bool] = {}
	var current: Dictionary[int, bool] = {}
	for one: int in before:
		previous[one] = true
	for one: int in after:
		current[one] = true
		if not previous.has(one):
			appeared.append(one)
	for one: int in before:
		if not current.has(one):
			gone.append(one)


static func _diff_cues(
	before: Array[StringName], after: Array[StringName], change: GameplayNetState
) -> void:
	var previous: Dictionary[StringName, bool] = _cue_membership(before)
	var current: Dictionary[StringName, bool] = _cue_membership(after)
	for tag: StringName in after:
		if not previous.has(tag):
			change.cues.append(tag)
	for tag: StringName in before:
		if not current.has(tag):
			change.ended_cues.append(tag)

## An effect is news when it appeared or when any of its readings moved: one
## more stack, less time left, newly inhibited.
static func _diff_effects(
	before: GameplayNetState, after: GameplayNetState, change: GameplayNetState
) -> void:
	# Index once per reading: both former effect(id) searches scanned every
	# row. Keep the first occurrence, as effect(id) does, even for an
	# unvalidated direct-call reading with duplicate IDs.
	var previous: Dictionary[int, GameplayNetEffectState] = {}
	var current: Dictionary[int, bool] = {}
	for one: GameplayNetEffectState in before.effects:
		if not previous.has(one.id):
			previous[one.id] = one
	for one: GameplayNetEffectState in after.effects:
		current[one.id] = true
		var prior: GameplayNetEffectState = previous.get(one.id)
		if not one.same_as(prior):
			change.effects.append(one.copied())
	for one: GameplayNetEffectState in before.effects:
		if not current.has(one.id):
			change.ended_effects.append(one.id)

static func apply_to(state: GameplayNetState, entity: GameplayReplicationEntityPort) -> bool:
	if state == null or entity == null or not entity.is_available():
		return false
	if not state.fits_limits():
		return false
	var desired: Dictionary[StringName, int] = _desired_tags(state, entity)
	if not _tag_work_fits(desired, entity):
		return false
	var names: Array[StringName] = _attribute_names_in(state)
	for name: StringName in names:
		if not entity.accepts_attribute(name):
			return false
		var base: float = state.attributes.get(name, 0.0)
		var current: float = state.current_attributes.get(name, 0.0)
		if not is_finite(base) or not is_finite(current):
			return false
	return entity.apply_atomic(state, names, desired)


## Every attribute this reading says anything about, base or current, each
## named once - the two dictionaries do not always agree on which attributes
## they mention, a buff moving current with no base changed under it being
## the ordinary case rather than the exception.
static func _attribute_names_in(state: GameplayNetState) -> Array[StringName]:
	var names: Array[StringName] = []
	for name: StringName in state.attributes:
		names.append(name)
	for name: StringName in state.current_attributes:
		if not state.attributes.has(name):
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


## Membership only; never use dictionary iteration to decide wire order.
static func _cue_membership(tags: Array[StringName]) -> Dictionary[StringName, bool]:
	var found: Dictionary[StringName, bool] = {}
	for tag: StringName in tags:
		found[tag] = true
	return found
