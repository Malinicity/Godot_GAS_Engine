## Application-owned definition, magnitude cache, tags and prepared component state.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayEffectSpecState extends RefCounted


## Stable authored identity for queries, wire names and compatibility.
## Runtime math uses the captured definition, not subsequent edits.
var effect_def: GameplayEffect = null:
	set(next):
		if _lifetime_definition == null:
			effect_def = next

## Explicitly scoped to a reversible ability debit; never copied to child specs.
var cost_write_journal: GameplayAttributeWriteJournal = null
var _lifetime_definition: GameplayEffectLifetimeDefinition = null

## The runtime context. Never shared between applications - it is mutable.
var context: GameplayEffectContext = null

## Who caused this application. Runtime state, resolved once and carried into
## every application copy - never authoring, never serialized. A SOURCE
## capture reads whichever ASC this names, not whatever Node the evaluator
## happens to be standing on when it asks.
var source_asc: AbilitySystemComponent = null

## The ability or effect level authored magnitudes resolve at.
var level: float = 1.0

## When this application happened, in seconds.
var application_time: float = 0.0

## Tags injected at runtime by an execution calculation or an ability.
var dynamic_tags: Array[StringName] = []

## Tags whoever built this application handed it, for its executions to
## read.
##
## Not dynamic_tags: those are granted, queried and matched against by the
## whole runtime. These are an argument - the ability saying this one was a
## critical, the weapon saying which element it arrived as - and nothing but
## an execution ever looks at them.
var passed_in_tags: Array[StringName] = []

## The source's tags when source_asc was resolved, for
## GameplayEffectQuery.source_tags - "what did the caster have when cast"
## must not drift as the caster changes afterward.
var source_tags_snapshot: Array[StringName] = []

## Whether the snapshot above was already taken.
##
## Asked instead of `source_asc == null`, which answered a different
## question: an application with no source has no tags to snapshot and was
## therefore re-snapshotted on every later capture, while one whose source
## was resolved late never captured at all.
var _source_tags_captured: bool = false

## Runtime duration, mutable by an execution calculation before application.
var duration: float = 0.0

## Runtime turn count, mutable the same way.
var remaining_turns: int = 0

## Runtime period, mutable the same way.
var period: float = 0.0

## Synchronized with the ActiveGameplayEffect stack it joins, if any - always
## 1 outside GameplayEffectStackingRuntime, the only writer.
var stack_count: int = 1

## Overflow_effects hops that produced this application: 0 for a normal cast,
## parent+1 for an overflow child. Refused past
## GameplayEffectRuntime.MAX_EFFECT_CHAIN_DEPTH so a cycle cannot recurse forever.
var chain_depth: int = 0

## Runtime override per modifier index, set by an execution calculation
## during evaluation. Private and generic: the public contract is
## get_magnitude/set_magnitude, so the storage shape can change freely.
## Always wins over authored resolution (`_evaluation_magnitude_cache`
## below) - an override is the runtime overruling the authoring.
var _runtime_magnitude_overrides: Dictionary[int, float] = {}

## Every authored modifier magnitude resolved for the evaluation in progress,
## keyed by modifier index. Rebuilt each evaluation (`_begin_evaluation_cache`)
## so a LIVE magnitude never answers with a stale, previously-resolved value.
var _evaluation_magnitude_cache: Dictionary[int, float] = {}

## Whether an evaluation is currently resolving this spec. Gates reading
## `_evaluation_magnitude_cache`: outside evaluation, a value the last run
## resolved is exactly the staleness `get_magnitude()` must not hand back.
var _evaluation_active: bool = false

## Values the caster supplied at cast time for this spec's
## GameplaySetByCallerMagnitudes, keyed by data tag.
var _set_by_caller: Dictionary[StringName, float] = {}

## Set once evaluation has begun. `set_set_by_caller()` refuses after this -
## it is pre-application input, not something a running evaluation sees change.
var _sealed: bool = false

## Set when anything asked for a modifier index this effect does not have -
## the evaluator turns this into INVALID_MODIFIER_INDEX and fails the whole
## application, rather than letting a typo ship as a silently weaker ability.
var _invalid_magnitude_access: bool = false

## Every capture this spec's execution calculations declared, keyed by the
## definition Resource itself. Not exposed directly: the public contract is
## register/capture/resolve, so two definitions that happen to describe the
## same attribute stay two separate slots, never accidentally merged.
var _capture_ledger: GameplayCaptureLedger = GameplayCaptureLedger.new()

#region Runtime magnitudes
func modifier_count() -> int:
	return lifetime_definition().modifier_count() if effect_def != null else 0


func _is_valid_index(modifier_index: int) -> bool:
	return modifier_index >= 0 and modifier_index < modifier_count()


## The runtime magnitude of one modifier:
##
##   1. a runtime override, if an execution calculation set one;
##   2. this evaluation's already-resolved authored value, if one is
##      currently being prepared;
##   3. for a GameplayScalableMagnitude, resolved fresh from just the
##      level - it needs no capture or ASC, so asking outside evaluation
##      still answers honestly;
##   4. anything else asked outside evaluation - a capture or SetByCaller
##      magnitude with no evaluation in progress to resolve it against -
##      flags the access and answers 0.0, the same way an out-of-range
##      index always has, rather than inventing a number.
##
## An out-of-range index flags the spec rather than returning a quiet zero, and
## the evaluator refuses the whole application. The policy lives here, not at
## each call site.
func get_magnitude(modifier_index: int) -> float:
	if not _is_valid_index(modifier_index):
		_invalid_magnitude_access = true
		return 0.0
	if _runtime_magnitude_overrides.has(modifier_index):
		return _runtime_magnitude_overrides[modifier_index]
	if _evaluation_active and _evaluation_magnitude_cache.has(modifier_index):
		return _evaluation_magnitude_cache[modifier_index]

	var modifier: GameplayEffectModifier = lifetime_definition().modifier_at(modifier_index)
	if modifier != null:
		var scalable: GameplayScalableMagnitude = modifier.magnitude as GameplayScalableMagnitude
		if scalable != null:
			var context: GameplayMagnitudeContext = GameplayMagnitudeContext.of(self as GameplayEffectSpec, null, null)
			var resolved: GameplayMagnitudeResult = scalable.resolve(context)
			if resolved.is_ok():
				return resolved.value

	_invalid_magnitude_access = true
	return 0.0


func set_magnitude(modifier_index: int, value: float) -> void:
	if not _is_valid_index(modifier_index):
		_invalid_magnitude_access = true
		push_error(
			"GAS_Engine: modifier index " + str(modifier_index)
			+ " is out of range for this effect; the application will be refused."
		)
		return
	_runtime_magnitude_overrides[modifier_index] = value


func had_invalid_magnitude_access() -> bool:
	return _invalid_magnitude_access
#endregion


#region Evaluation cache
## Begin one evaluation. The authored-magnitude cache starts empty, rebuilt
## fresh so a LIVE magnitude never reads an earlier evaluation, and this
## spec seals against further `set_set_by_caller()` calls.
func _begin_evaluation_cache() -> void:
	_evaluation_magnitude_cache.clear()
	_evaluation_active = true
	_sealed = true


func _end_evaluation_cache() -> void:
	_evaluation_active = false


func _cache_evaluation_magnitude(modifier_index: int, value: float) -> void:
	_evaluation_magnitude_cache[modifier_index] = value
#endregion


#region SetByCaller
## Supply a caster value for a GameplaySetByCallerMagnitude tagged `tag`.
## Refused once evaluation has begun, for a bad tag, or a non-finite value.
func set_set_by_caller(tag: StringName, value: float) -> bool:
	if _sealed or tag == &"" or not is_finite(value):
		return false
	_set_by_caller[tag] = value
	return true


func has_set_by_caller(tag: StringName) -> bool:
	return _set_by_caller.has(tag)


func get_set_by_caller(tag: StringName) -> GameplayMagnitudeResult:
	if not _set_by_caller.has(tag):
		return GameplayMagnitudeResult.failure(GameplayMagnitudeResult.Status.MISSING_SET_BY_CALLER)
	return GameplayMagnitudeResult.ok(_set_by_caller[tag])
#endregion

#region Context Helpers
func get_target_nodes() -> Array[Node]:
	if context == null:
		return []
	return context.get_target_nodes()


## Whether the spec carries a tag: granted, static asset, or dynamic asset.
## New code should ask the specific getter instead - get_granted_tags() or
## get_asset_tags() - this is an ambiguous union kept for old F2 call sites.
func has_tag(tag: StringName) -> bool:
	return get_granted_tags().has(tag) or get_asset_tags().has(tag)


## Inject a tag, for an execution calculation marking a hit as Critical, Dodged
## and so on. Documented as a dynamic ASSET tag: it describes this
## application, the same as a static GameplayEffectAssetTagsComponent entry,
## so SetByCaller/event injections do not create a third, ownerless category.
func inject_tag(tag: StringName) -> void:
	if not dynamic_tags.has(tag):
		dynamic_tags.append(tag)


## Every asset tag this application carries: the effect's own static asset
## tags plus whatever was injected at runtime.
func lifetime_definition() -> GameplayEffectLifetimeDefinition:
	if _lifetime_definition == null and effect_def != null:
		_lifetime_definition = GameplayEffectLifetimeDefinition.new(effect_def)
	return _lifetime_definition


func get_asset_tags() -> Array[StringName]:
	var tags: Array[StringName] = []
	if effect_def != null:
		tags = _lifetime_definition.asset_tags() if _lifetime_definition != null else effect_def.get_asset_tags()
	tags.append_array(dynamic_tags)
	return tags


## Every tag this application grants to its target.
func get_granted_tags() -> Array[StringName]:
	if _lifetime_definition != null:
		return _lifetime_definition.granted_tags()
	return effect_def.get_granted_tags() if effect_def != null else []
#endregion


#region Component states
## Prepared component state for the application currently in flight, indexed
## the same as captured component slots. Temporary: GameplayEffectRuntime clears
## it once the application commits (states moved to the ActiveGameplayEffect)
## or is refused (each component already told to discard_prepared()).
var _prepared_component_states: Array[GameplayEffectComponentState] = []

func set_prepared_component_states(states: Array[GameplayEffectComponentState]) -> void:
	_prepared_component_states = states

func prepared_component_states() -> Array[GameplayEffectComponentState]:
	return _prepared_component_states
#endregion
