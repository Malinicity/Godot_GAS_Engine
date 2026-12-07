## One application of a GameplayEffect: the immutable definition plus all the
## runtime state that belongs to this application and no other.
##
## Fixes an upstream defect: runtime magnitudes were keyed by attribute name,
## so `Attack ADD +10` and `Attack MULTIPLY 2` shared one slot and the second
## overwrote the first - the key is now the modifier's index inside
## the captured modifier layout, stable for the spec's life. `create_application_copy()`
## gives each AoE target its own spec, sharing only the immutable definition -
## see that method for what a copy shares and what it does not.
##
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0

@icon("res://addons/GAS_Engine/icons/gas_engine_asc.svg")
class_name GameplayEffectSpec extends RefCounted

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


#region Initialization
func _init(
	in_effect: GameplayEffect = null, in_context: GameplayEffectContext = null, in_level: float = 1.0
) -> void:
	effect_def = in_effect
	context = in_context
	level = in_level
	application_time = Time.get_ticks_msec() / 1000.0
	if in_effect == null:
		return

	duration = in_effect.duration
	period = in_effect.period
	remaining_turns = in_effect.duration_turns
	_lifetime_definition = GameplayEffectLifetimeDefinition.new(in_effect)
#endregion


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
			var context: GameplayMagnitudeContext = GameplayMagnitudeContext.of(self, null, null)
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


#region Application copy
## A spec for one more target, sharing only what is immutable.
##
## The contract: the definition is shared, the context is a separate
## runtime instance, dynamic tags and magnitudes are duplicated, and anything
## accumulated for the previous target starts clean. Nothing mutable is
## shared, so writing to this copy cannot be observed through the original.
## Null propagates from a context whose own copy failed (an uncopyable
## payload) - apply_effect_spec_result() already refuses a null spec.
## Capture the source's attributes now, whatever was captured before.
##
## For an outgoing spec that is built once and applied later, or repeatedly: the
## moment the numbers are taken is a decision the author makes, and before this
## it was whenever the engine happened to first need them.
func capture_source_now(source: AbilitySystemComponent) -> bool:
	if source == null:
		return false
	source_asc = source
	source_tags_snapshot = source.tags.active_tags()
	_source_tags_captured = true
	return capture_source_attributes(source)


## And the target's, the same way.
func capture_target_now(target: AbilitySystemComponent) -> bool:
	if target == null:
		return false
	return capture_target_attributes(target)


## Replace the tags this application grants, before it is applied.
##
## Refused once it has been: the tags an active effect grants are already on
## somebody, and swapping the list without taking those back would leave the
## target carrying tags no effect claims. Changing a running effect's tags is a
## removal and a reapplication, and this is not it.
func set_dynamic_granted_tags(tags: Array[StringName]) -> bool:
	if _source_tags_captured and source_asc != null and stack_count > 1:
		return false
	dynamic_tags = tags.duplicate()
	return true


## Change what a SetByCaller tag is worth on this spec.
##
## The named door, so a caller does not write the dictionary itself. A value
## that is not finite is refused rather than stored: it would resolve into a
## magnitude nothing downstream can use, and the refusal would then surface
## somewhere with no idea who set it.
func update_set_by_caller(tag: StringName, value: float) -> bool:
	if not is_finite(value):
		return false
	return set_set_by_caller(tag, value)


## The same copy, carrying the aim that belongs to one target.
##
## An area effect applies one spec to several victims and each of them is a
## separate application; this is the door that lets each one arrive knowing
## what hit it. Null data is the ordinary case - most effects are not aimed at
## anything - and comes out exactly as `create_application_copy()` does.
func create_application_copy_for(data: GameplayAbilityTargetData) -> GameplayEffectSpec:
	var copy: GameplayEffectSpec = create_application_copy()
	if copy == null or data == null or context == null:
		return copy
	copy.context = context.derive_for_target(data)
	return copy


func create_application_copy() -> GameplayEffectSpec:
	var context_copy: GameplayEffectContext = context.create_application_copy() if context != null else null
	if context != null and context_copy == null:
		return null

	var copy: GameplayEffectSpec = GameplayEffectSpec.new()
	copy.effect_def = effect_def
	copy._lifetime_definition = lifetime_definition()
	copy.level = level
	copy.application_time = application_time
	copy.duration = duration
	copy.remaining_turns = remaining_turns
	copy.period = period
	# How many of this the input carried. An AoE built at three stacks applies
	# three stacks to everything it touches, and a copy that reset to one would
	# have every target take a third of what was aimed at them.
	copy.stack_count = stack_count
	copy.chain_depth = chain_depth
	copy.context = context_copy
	copy.dynamic_tags = dynamic_tags.duplicate()
	# Duplicated rather than shared: an AoE hands every target the same
	# arguments, and an execution appending to one target's list must not be
	# appending to what the next target is about to be told.
	copy.passed_in_tags = passed_in_tags.duplicate()
	copy.source_tags_snapshot = source_tags_snapshot.duplicate()
	copy._source_tags_captured = _source_tags_captured
	copy._runtime_magnitude_overrides = _runtime_magnitude_overrides.duplicate()
	# SetByCaller is pre-application input an AoE shares, duplicated so a
	# later set_set_by_caller() on one copy is never observed through
	# another. copy._sealed starts false: each copy seals on its own
	# evaluation, not the moment this one was taken.
	copy._set_by_caller = _set_by_caller.duplicate()
	# Stable per target: a SOURCE snapshot travels with it so an AoE capture
	# reads identically everywhere; a TARGET snapshot does not exist yet and
	# each target takes its own before its own evaluation.
	copy.source_asc = source_asc
	copy._capture_ledger = _capture_ledger.copied()
	# Deliberately NOT copied: the invalid-access flag belongs to the evaluation
	# that raised it, not to a fresh application of the same effect.
	return copy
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


#region Attribute captures
## Declare that this spec should track `definition`. Idempotent - asking
## twice for the same Resource is one slot, not two - so every execution
## calculation on an effect can register its own captures without needing to
## know what the others already asked for.
func register_capture(definition: GameplayAttributeCaptureDefinition) -> bool:
	var reading: GameplayEffectLifetimeDefinition = lifetime_definition()
	return _capture_ledger.register(reading.capture_for(definition) if reading != null else definition)


## Register every capture this spec's execution calculations AND modifier
## magnitudes declare, and take every SOURCE+SNAPSHOT one now. Idempotent
## throughout: safe to call once on a shared spec before it is copied for a
## target, and again - harmlessly - on each copy that already carries an
## earlier snapshot.
func prepare_captures(resolved_source_asc: AbilitySystemComponent) -> bool:
	if source_asc == null:
		source_asc = resolved_source_asc
	return prepare_captures_from(GodotEvaluationRead.new(source_asc))


func prepare_captures_from(reader: GameplayEvaluationReadPort) -> bool:
	_resolve_timing_from(reader)

	if not _source_tags_captured:
		# The empty case is spelled as a typed local, not as `[]`. A bare literal
		# is an untyped Array, and assigning one to Array[StringName] is a
		# runtime error - reached by any application whose instigator has no
		# component of its own, which is every trap, hazard and script that
		# applies an effect without being an entity.
		var captured_tags: Array[StringName] = []
		if reader != null:
			captured_tags.assign(reader.held_tags())
		source_tags_snapshot = captured_tags
		_source_tags_captured = true
	if effect_def != null:
		for execution: GameplayExecutionCalculation in lifetime_definition().execution_slots():
			if execution == null:
				continue
			for definition: GameplayAttributeCaptureDefinition in execution.required_captures():
				register_capture(definition)
		for index: int in modifier_count():
			var modifier: GameplayEffectModifier = lifetime_definition().modifier_at(index)
			if modifier == null or modifier.magnitude == null:
				continue
			for definition: GameplayAttributeCaptureDefinition in modifier.magnitude.required_captures():
				register_capture(definition)
	return capture_source_from(reader)


## Snapshot every registered SOURCE+SNAPSHOT capture from `source_asc`. Called
## once, before this spec is copied for any target - a capture already
## snapshotted is left alone, so a later call on an application copy that
## inherited it cannot overwrite a value the whole AoE is meant to share.
func capture_source_attributes(from_asc: AbilitySystemComponent) -> bool:
	return capture_source_from(GodotEvaluationRead.new(from_asc))


## Snapshot every registered TARGET+SNAPSHOT capture from `target_asc`. Called
## on this application copy alone, immediately before evaluating it - never
## shared with another target the same spec was also copied for.
func capture_target_attributes(target_asc: AbilitySystemComponent) -> bool:
	return capture_target_from(GodotEvaluationRead.new(target_asc))


func capture_source_from(reader: GameplayEvaluationReadPort) -> bool:
	return _capture_ledger.snapshot(GameplayAttributeCaptureDefinition.Actor.SOURCE, reader)


func capture_target_from(reader: GameplayEvaluationReadPort) -> bool:
	return _capture_ledger.snapshot(GameplayAttributeCaptureDefinition.Actor.TARGET, reader)


## Resolve one capture's current value: the frozen SNAPSHOT taken earlier if
## there is one, or a fresh read otherwise - which a LIVE capture always
## needs, and a SNAPSHOT one that was never successfully taken falls back to
## too, so the precise reason (SOURCE_MISSING, ATTRIBUTE_NOT_FOUND, ...) is
## still the one `_capture_all` would have found, not a generic catch-all.
## The asc read for a fresh capture is chosen by the definition's own actor,
## not by which of the two the caller happens to have at hand - a SOURCE
## capture always reads `source_asc`, even from a call that only otherwise
## deals with the target.
func resolve_capture(
	definition: GameplayAttributeCaptureDefinition,
	from_source_asc: AbilitySystemComponent,
	from_target_asc: AbilitySystemComponent
) -> AttributeCaptureResult:
	return resolve_capture_from(
		definition, GodotEvaluationRead.new(from_source_asc), GodotEvaluationRead.new(from_target_asc)
	)


func resolve_capture_from(
	definition: GameplayAttributeCaptureDefinition,
	source: GameplayEvaluationReadPort, target: GameplayEvaluationReadPort
) -> AttributeCaptureResult:
	var captured: GameplayEffectLifetimeDefinition = lifetime_definition()
	var key: GameplayAttributeCaptureDefinition = captured.capture_for(definition) if captured != null else definition
	var reading: GameplayAttributeCaptureDefinition = _capture_ledger.reading_for(key)
	var reader: GameplayEvaluationReadPort = source
	if reading != null and reading.actor == GameplayAttributeCaptureDefinition.Actor.TARGET:
		reader = target
	return _capture_ledger.resolve(key, reader)
#endregion


## Work out how long this lasts and how often it ticks, when either is authored
## as a magnitude rather than as a number.
##
## Done here because here is the moment the application knows who it came from:
## a duration that reads the caster's intellect has nothing to read before that.
## An effect that authored neither keeps the plain numbers it was built with,
## which is every effect written before there were magnitudes to author.
##
## A magnitude that cannot be resolved leaves the number alone rather than
## writing a wrong one. `is_applicable()` still refuses a non-finite result, so
## a broken magnitude cannot quietly become a permanent effect.
func resolve_authored_timing() -> void:
	_resolve_timing_from(GodotEvaluationRead.new(source_asc))


func _resolve_timing_from(reader: GameplayEvaluationReadPort) -> void:
	if effect_def == null:
		return

	# No target: timing is resolved before this application knows who it is
	# landing on, which is the whole reason a duration cannot capture from one.
	var context: GameplayMagnitudeContext = GameplayMagnitudeContext.of(self, source_asc, null)
	context.source_reader = reader

	duration = _resolved_or(lifetime_definition().duration_magnitude(), context, duration)
	period = _resolved_or(lifetime_definition().period_magnitude(), context, period)


static func _resolved_or(
	magnitude: GameplayMagnitude, context: GameplayMagnitudeContext, authored: float
) -> float:
	if magnitude == null:
		return authored
	var resolved: GameplayMagnitudeResult = magnitude.resolve(context)
	return resolved.value if resolved.is_ok() else authored


#region Applicability
## Whether this spec can be applied at all: it names an effect, and the clocks
## the engine will run it by are numbers it can count with.
##
## `duration` and `period` are public so a game can scale them per application,
## which is also how a non-finite one arrives: `base / stat` with the stat at
## zero is INF. That changes what the effect IS rather than how long it runs -
## an INF duration never counts down, so a DURATION effect silently becomes a
## permanent one, and an INF period is periodic and never ticks. Refused, not
## clamped: an invalid configuration is never a no-op.
func is_applicable() -> bool:
	return effect_def != null and is_finite(duration) and is_finite(period)
#endregion


## Local stack discrimination only; this value is never a wire identity.
func source_identity() -> int:
	return source_asc.get_instance_id() if is_instance_valid(source_asc) else 0


## The native definition and source identities are projected once per lookup.
func stack_identity() -> String:
	if effect_def == null:
		return ""
	return GameplayEffectIndexedRow.stack_key(
		effect_def.get_instance_id(), int(lifetime_definition().stack_type()),
		lifetime_definition().stack_type() == GameplayEffect.StackingType.AGGREGATE_BY_SOURCE,
		source_identity()
	)
