## Effect application, owned charges, active-effect mutation and queries.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name AbilitySystemEffectApi extends AbilitySystemCueApi

#region Effects
## The one entry point every application reaches, self-application included.
## `self` is always the target, so an unresolved SOURCE gets one last chance
## - `context.instigator` - before a required capture refuses.
func apply_effect_spec_result(spec: GameplayEffectSpec) -> GameplayEffectApplicationResult:
	var epoch: int = effects.generation()
	var result: GameplayEffectApplicationResult
	if spec == null or not can_accept_gameplay():
		result = GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	elif not spec.prepare_captures(find_source_asc(spec)):
		result = GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.EVALUATION_FAILED, spec)
	elif not effects.accepts_generation(epoch):
		result = GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	else:
		result = effects.apply(spec)
	if spec != null:
		spec.cost_write_journal = null
	gameplay_effect_application_finished.emit(result)
	return result

## F2 wrapper: the active effect a successful application produced, or null.
func apply_effect_spec(spec: GameplayEffectSpec) -> ActiveGameplayEffect:
	return apply_effect_spec_result(spec).active_effect

## Apply an effect to another ASC, giving that target its own spec copy.
## Captures are prepared here, on the shared spec, before it is copied - taken
## later, inside the copy's own apply, a SOURCE+SNAPSHOT would be one target's
## read, not the shared one every target needs.
func apply_effect_spec_to_target_result(
	spec: GameplayEffectSpec,
	target_asc: AbilitySystemComponent,
	aimed_at: GameplayAbilityTargetData = null
) -> GameplayEffectApplicationResult:
	if not is_instance_valid(target_asc) or spec == null or not can_accept_gameplay() or not target_asc.can_accept_gameplay():
		return GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	var source_epoch: int = effects.generation()
	var target_epoch: int = target_asc.effects.generation()
	if not spec.prepare_captures(self as AbilitySystemComponent):
		return GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.EVALUATION_FAILED, spec)
	if not effects.accepts_generation(source_epoch) or not is_instance_valid(target_asc) or not target_asc.effects.accepts_generation(target_epoch):
		return GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	# `aimed_at` is this victim's share of the aim, and null for an effect that
	# was not aimed at anything - which is most of them.
	var copy: GameplayEffectSpec = spec.create_application_copy_for(aimed_at)
	if not effects.accepts_generation(source_epoch) or not is_instance_valid(target_asc) or not target_asc.effects.accepts_generation(target_epoch):
		return GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.INVALID_SPEC, spec)
	var result: GameplayEffectApplicationResult = target_asc.apply_effect_spec_result(copy)
	if result.is_ok() and is_instance_valid(target_asc):
		effect_applied_to_target.emit(target_asc, spec)
	return result

func apply_effect_spec_to_target(
	spec: GameplayEffectSpec, target_asc: AbilitySystemComponent
) -> ActiveGameplayEffect:
	return apply_effect_spec_to_target_result(spec, target_asc).active_effect

func apply_gameplay_effect_result(
	effect: GameplayEffect, source_asc: AbilitySystemComponent = null, effect_level: float = 1.0
) -> GameplayEffectApplicationResult:
	if effect == null:
		return GameplayEffectApplicationResult.failure(GameplayEffectApplicationResult.Status.INVALID_DEFINITION, null)
	var instigator: Node = source_asc.get_effect_target() if source_asc != null else get_effect_target()
	var context: GameplayEffectContext = GameplayEffectContext.new(instigator)
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect, context, effect_level)
	spec.source_asc = source_asc
	return apply_effect_spec_result(spec)

func apply_gameplay_effect(
	effect: GameplayEffect, source_asc: AbilitySystemComponent = null, effect_level: float = 1.0
) -> ActiveGameplayEffect:
	return apply_gameplay_effect_result(effect, source_asc, effect_level).active_effect


## Override this explicit policy hook to refuse an ability debit. Ordinary
## applications, even of the identical effect during this callback, cannot
## acquire the private journal of the caller.
func admits_owned_charge(_effect: GameplayEffect, _level: float) -> bool:
	return can_accept_gameplay()


func apply_owned_charge(
	effect: GameplayEffect, effect_level: float, journal: GameplayAttributeWriteJournal
) -> ActiveGameplayEffect:
	if _disposed or effect == null or journal == null or not journal.is_valid():
		return null
	var epoch: int = effects.generation()
	if not effects.accepts_generation(epoch) or not admits_owned_charge(effect, effect_level):
		return null
	if not effects.accepts_generation(epoch) or not journal.is_valid():
		return null
	var admission: GameplayOwnedCharge = GameplayOwnedCharge.new(effect, effect_level, journal)
	var spec: GameplayEffectSpec = admission.consume(self as AbilitySystemComponent)
	if spec == null:
		return null
	var result: GameplayEffectApplicationResult = apply_effect_spec_result(spec)
	if result == null or not result.is_ok() or result.spec != spec or not journal.owns_committed_writes(self as AbilitySystemComponent):
		return null
	var applied: ActiveGameplayEffect = result.active_effect
	return applied if applied != null and applied.spec == spec else null


func remove_active_effect(active_effect: ActiveGameplayEffect) -> void:
	effects.remove(active_effect)

func get_active_effect(handle: GameplayEffectHandle) -> ActiveGameplayEffect:
	return effects.handles.resolve(handle)

func find_active_effects(query: GameplayEffectQuery) -> Array[ActiveGameplayEffect]:
	return effects.handles.find(query, effects.live_active_effects())

func find_active_effect_handles(query: GameplayEffectQuery) -> Array[GameplayEffectHandle]:
	return effects.handles.find_handles(query, effects.live_active_effects())

func count_active_effects(query: GameplayEffectQuery) -> int:
	return effects.handles.count(query, effects.live_active_effects())

## Change what a running effect is worth, by handle.
##
## The five doors the phase names. What each of them means is
## `GameplayEffectMutations`: this is the surface, and a surface with the work
## in it is a component that grows every time anything new can be done.
func set_active_effect_level(
	handle: GameplayEffectHandle, level: float
) -> GameplayEffectMutationResult:
	# Announced: a level can move a duration authored as a magnitude of it.
	return _timed(handle, GameplayEffectMutations.set_level(effects, handle, level))


func set_active_effect_stack_count(
	handle: GameplayEffectHandle, count: int
) -> GameplayEffectMutationResult:
	# Announced: a stack can refresh the clock.
	return _timed(handle, GameplayEffectMutations.set_stack_count(effects, handle, count))


func remove_active_effect_stacks(
	handle: GameplayEffectHandle, count: int
) -> GameplayEffectMutationResult:
	return GameplayEffectMutations.remove_stacks(effects, handle, count)


func update_active_effect_set_by_caller(
	handle: GameplayEffectHandle, tag: StringName, value: float
) -> GameplayEffectMutationResult:
	return GameplayEffectMutations.update_set_by_caller(effects, handle, tag, value)


func set_active_effect_duration(
	handle: GameplayEffectHandle, seconds: float
) -> GameplayEffectMutationResult:
	return _timed(handle, GameplayEffectMutations.set_duration(effects, handle, seconds))


## Announce how long is left when a mutation actually changed it, and hand the
## result straight back so a door stays one line.
##
## Only on success, and reading what the effect now says rather than what the
## caller asked for: a duration that was clamped or refused would otherwise be
## announced as the number nobody got.
func _timed(
	handle: GameplayEffectHandle, done: GameplayEffectMutationResult
) -> GameplayEffectMutationResult:
	if done == null or not done.is_ok():
		return done
	var active: ActiveGameplayEffect = get_active_effect(handle)
	if active != null:
		active_effect_time_changed.emit(handle, active.time_remaining)
	return done


func remove_active_effects(query: GameplayEffectQuery) -> int:
	return effects.remove_matching(query)

func remove_active_effect_by_handle(handle: GameplayEffectHandle) -> bool:
	return effects.remove_by_handle(handle)

func get_effect_duration_remaining(handle: GameplayEffectHandle) -> float:
	return effects.handles.duration_remaining(handle)

func get_effect_turns_remaining(handle: GameplayEffectHandle) -> int:
	return effects.handles.turns_remaining(handle)

func remove_effects_with_tag(tag: StringName) -> void:
	effects.remove_effects_with_tag(tag)

func remove_effects_from_source(source_node: Node) -> void:
	effects.remove_effects_from_source(source_node)

func get_active_effects() -> Array[ActiveGameplayEffect]:
	return effects.active_effects()


## Whether every attribute this cost touches can pay it in full from its
## durable base. `GameplayEffectEvaluator.can_afford()` carries the why, and
## runs the very request a commit runs, so a preview cannot disagree with it.
func can_afford_cost(effect: GameplayEffect, effect_level: float = 1.0) -> bool:
	return GameplayEffectEvaluator.can_afford(effect, effect_level, self as AbilitySystemComponent)
#endregion


## Observe an active effect without exposing its mutable execution state.
func read_active_effect(handle: GameplayEffectHandle) -> ActiveGameplayEffect.Reading:
	var active: ActiveGameplayEffect = get_active_effect(handle)
	return active.reading() if active != null else null
