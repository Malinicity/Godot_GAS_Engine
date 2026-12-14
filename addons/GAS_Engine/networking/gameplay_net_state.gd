## What one entity's ability system looks like, as something that can travel.
##
## A snapshot and a delta are the same shape, which is deliberate: a late
## joiner is a peer whose whole state is news, and a peer that has been here all
## along is one whose news happens to be small. Two shapes would be two readers,
## and the second one is where a late joiner ends up with half a character.
##
## What is in it is the seven things the phase names - attributes, tags,
## abilities, active effects, stacks, remaining duration and turns, cues - and a
## delta is the same object holding only what changed, plus what went away.
## Removals are separate because an absence cannot be expressed by a value: a
## tag that is gone and a tag nobody mentioned look identical in a dictionary.
##
## How a reading crosses is GameplayNetStateSerializer's. Nothing in here is an
## object a receiver would have to construct, which is what lets it cross at all.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetState extends RefCounted

## Whether this is everything about an entity or only what changed.
##
## Carried rather than inferred, because the difference is not visible in the
## data: a full state that happens to be empty is a character with nothing on
## it, and a delta that happens to be empty is nothing having happened.
enum Kind { SNAPSHOT, DELTA }

## Reference count replication limits; local gameplay tag storage is unaffected.
const MAX_TAG_COUNT: int = 1023
const MAX_TAG_MUTATIONS: int = 8192
const MAX_LIST_ENTRIES: int = 1023
const MAX_TOTAL_ENTRIES: int = 8192


static func valid_tag_counts(counts: Dictionary[StringName, int]) -> bool:
	var total: int = 0
	for tag: StringName in counts:
		var count: int = counts[tag]
		if tag == &"" or count < 0 or count > MAX_TAG_COUNT:
			return false
		total += count
		if total > MAX_TAG_MUTATIONS:
			return false
	return true

var kind: GameplayNetState.Kind = Kind.SNAPSHOT

## Attribute base values.
var attributes: Dictionary[StringName, float] = {}

## The composed value each of those base values reads as right now - AUD-08.
##
## Sent alongside the base rather than instead of it, because the two answer
## different questions and a receiver that only had one would have to guess
## the other: `current` is what a health bar shows, and `base` is what a
## percentage-of-base cost or a `PRE_ATTRIBUTE_BASE_CHANGE` clamp needs to mean
## anything on the machine that predicted spending one. The client never
## derives `current` from `base` itself - it does not re-simulate, and under
## MIXED it is not even told the contributions that would let it - so a
## snapshot that named only `base` left every buff invisible until the next
## full one, however public the number it produced was.
var current_attributes: Dictionary[StringName, float] = {}

## Tag reference counts. Counts and not presence, because a tag held twice and
## released once is still held.
var tags: Dictionary[StringName, int] = {}

## The definitions this entity is granted, by net definition id.
var abilities: Array[int] = []

## Which of those grants are running right now.
##
## Only the ones whose grant says REPLICATE_YES, and only towards the peer
## that owns the entity. Most abilities are in neither list: what a melee
## swing is doing between starting and ending is nobody's business but the
## machine running it, and saying so every reading is bandwidth spent on
## something no other machine acts on.
##
## Ids rather than instances. A Node crossing a wire is a class name the
## receiver would have to construct, and a run named by the definition it is
## a run of is one both machines already agree about.
var running_abilities: Array[int] = []

## What is running on it.
var effects: Array[GameplayNetEffectState] = []

## The cue tags currently playing, for the persistent ones. A one-shot cue is
## an event rather than state and travels as its own message.
var cues: Array[StringName] = []

## What went away, on a delta. Empty on a snapshot, where the absence of a
## thing is already the whole of the news about it.
var removed_tags: Array[StringName] = []
var revoked_abilities: Array[int] = []
var stopped_abilities: Array[int] = []
var ended_effects: Array[int] = []
var ended_cues: Array[StringName] = []


static func snapshot() -> GameplayNetState:
	return GameplayNetState.new()


static func delta() -> GameplayNetState:
	var made: GameplayNetState = GameplayNetState.new()
	made.kind = Kind.DELTA
	return made


func is_delta() -> bool:
	return kind == Kind.DELTA


## Whether this says nothing at all.
##
## Worth asking before sending: a delta computed every frame is mostly empty,
## and sending an empty one is bandwidth spent to say that nothing happened.
func is_empty() -> bool:
	return (
		attributes.is_empty()
		and current_attributes.is_empty()
		and tags.is_empty()
		and abilities.is_empty()
		and running_abilities.is_empty()
		and stopped_abilities.is_empty()
		and effects.is_empty()
		and cues.is_empty()
		and removed_tags.is_empty()
		and revoked_abilities.is_empty()
		and ended_effects.is_empty()
		and ended_cues.is_empty()
	)


## The effect with this id, or null.
func effect(id: int) -> GameplayNetEffectState:
	for one: GameplayNetEffectState in effects:
		if one.id == id:
			return one
	return null


## A copy nothing else holds a piece of.
##
## A snapshot is kept as "what the peer was last told" and compared against the
## next one; sharing the effect objects between the two would leave the
## comparison asking whether an object equals itself.
## Bound direct calls and merged readings as well as serialized lists.
func fits_limits() -> bool:
	if not valid_tag_counts(tags) or not _finite_values(attributes) or not _finite_values(current_attributes):
		return false
	var lengths: Array[int] = _list_lengths()
	var total: int = 0
	for length: int in lengths:
		if length > MAX_LIST_ENTRIES:
			return false
		total += length
		if total > MAX_TOTAL_ENTRIES:
			return false
	var seen: Dictionary[int, bool] = {}
	for reading: GameplayNetEffectState in effects:
		if reading == null or not reading.is_valid() or seen.has(reading.id) or not is_finite(reading.time_remaining):
			return false
		seen[reading.id] = true
	return true


static func _finite_values(values: Dictionary[StringName, float]) -> bool:
	for name: StringName in values:
		if name == &"" or not is_finite(values[name]) or absf(values[name]) > 3.4028234663852886e38:
			return false
	return true


func _list_lengths() -> Array[int]:
	return [attributes.size(), current_attributes.size(), tags.size(), abilities.size(), running_abilities.size(), effects.size(), cues.size(), removed_tags.size(), revoked_abilities.size(), stopped_abilities.size(), ended_effects.size(), ended_cues.size()] as Array[int]


func entry_count() -> int:
	var total: int = 0
	for length: int in _list_lengths():
		total += length
	return total


func copied() -> GameplayNetState:
	var theirs: GameplayNetState = GameplayNetState.new()
	theirs.kind = kind
	theirs.attributes = attributes.duplicate()
	theirs.current_attributes = current_attributes.duplicate()
	theirs.tags = tags.duplicate()
	theirs.abilities = abilities.duplicate()
	theirs.running_abilities = running_abilities.duplicate()
	theirs.stopped_abilities = stopped_abilities.duplicate()
	theirs.cues = cues.duplicate()
	theirs.removed_tags = removed_tags.duplicate()
	theirs.revoked_abilities = revoked_abilities.duplicate()
	theirs.ended_effects = ended_effects.duplicate()
	theirs.ended_cues = ended_cues.duplicate()
	for one: GameplayNetEffectState in effects:
		theirs.effects.append(one.copied())
	return theirs


static func merge_readings(before: GameplayNetState, change: GameplayNetState) -> GameplayNetState:
	if not change.is_delta():
		return change.copied()
	if before == null:
		return null
	var result: GameplayNetState = before.copied()
	result.attributes.merge(change.attributes, true)
	result.current_attributes.merge(change.current_attributes, true)
	result.tags.merge(change.tags, true)
	for tag: StringName in change.removed_tags:
		result.tags.erase(tag)
	_merge_ids(result.abilities, change.abilities, change.revoked_abilities)
	_merge_ids(result.running_abilities, change.running_abilities, change.stopped_abilities)
	for tag: StringName in change.ended_cues:
		result.cues.erase(tag)
	for tag: StringName in change.cues:
		if not result.cues.has(tag):
			result.cues.append(tag)
	for effect_id: int in change.ended_effects:
		var ended: GameplayNetEffectState = result.effect(effect_id)
		if ended != null:
			result.effects.erase(ended)
	for effect: GameplayNetEffectState in change.effects:
		var replaced: GameplayNetEffectState = result.effect(effect.id)
		if replaced != null:
			result.effects.erase(replaced)
		result.effects.append(effect.copied())
	return result


static func _merge_ids(into: Array[int], added: Array[int], removed: Array[int]) -> void:
	for value: int in removed:
		into.erase(value)
	for value: int in added:
		if not into.has(value):
			into.append(value)
