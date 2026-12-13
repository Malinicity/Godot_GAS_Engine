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
class_name GameplayEffectSpec extends GameplayEffectSpecState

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
	# The application already owns its copied payloads; never copy them twice.
	copy.context.target_data = data.copied()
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
