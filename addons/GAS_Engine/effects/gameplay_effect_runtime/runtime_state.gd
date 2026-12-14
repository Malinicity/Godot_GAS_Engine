## Single owner of effect collaborators, membership, generation, order and port-facing operations.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayEffectRuntimeState extends RefCounted

var attributes: GameplayAttributeRuntime = null
var tags: GameplayTagRuntime = null

## Collaborators below are all wired alongside everything else in
## GameplayEntityComposition._wire().
## Keeps a persistent contribution's LIVE-captured magnitude current.
var live_magnitudes: GameplayLiveMagnitudeRegistry = GameplayLiveMagnitudeRegistry.new()
## Orchestrates a spec's GameplayEffectComponent hooks: preflight, prepare,
## the applied/executed/removed notifications.
var components: GameplayEffectComponentRuntime = GameplayEffectComponentRuntime.new()
## Issues/resolves GameplayEffectHandle identities and answers
## GameplayEffectQuery lookups.
var handles: GameplayEffectHandleRegistry = GameplayEffectHandleRegistry.new()
## Owns inhibited/attached state and ongoing/removal tag-requirement
## reevaluation.
var inhibition: GameplayEffectInhibitionRuntime = GameplayEffectInhibitionRuntime.new()
## Owns stack identity, growth and the receipt swap a reapplication makes.
var stacking: GameplayEffectStackingRuntime = GameplayEffectStackingRuntime.new()
## Fires GameplayEffectAdditionalEffectsComponent's application/removal chains.
var chain: GameplayEffectChainRuntime = GameplayEffectChainRuntime.new()
## Assembles what a cue is told: its number, the range it is read against,
## the two levels behind it and the snapshots of both sides.
var cue_params: GameplayCueParamsRuntime = GameplayCueParamsRuntime.new()
## Bounded history of recent refusals, for the runtime debugger alone.
var refusal_log: GameplayEffectRefusalLog = GameplayEffectRefusalLog.new()

## Overflow_effects and Additional Effects are refused past this depth, so a
## cycle cannot recurse forever.
const MAX_EFFECT_CHAIN_DEPTH: int = 32

## One membership owner, with the old index API retained as a read view.
var membership: GameplayEffectActiveRegistry = GameplayEffectActiveRegistry.new()
var index: GameplayEffectActiveIndex:
	get:
		return membership.index

var operations: GameplayEffectOperationsPort = GameplayEffectOperationsPort.new()
var _next_application_order: int = 0
var _generation: int = 0
var _cleaning: bool = false
var _pending_purges: Array[GameplayEffectPurgeTransaction] = []


#region Queries
## Every active effect, as a copy - a caller looping while removing must not
## see the live array skip an effect.
func active_effects() -> Array[ActiveGameplayEffect]:
	return membership.snapshot()


## A typed native read view. Membership owns its ordered storage; callers
## cannot mutate it through this compatibility accessor.
func live_active_effects() -> Array[ActiveGameplayEffect]:
	return membership.live_view()


## Whether this exact application is still registered.
## Scheduler/callback code uses identity, never an index captured before a
## reentrant removal.
func contains_active(active: ActiveGameplayEffect) -> bool:
	return membership.contains(active)


func active_count() -> int:
	return membership.size()


## AbilitySystemComponent.emit_tag_change() calls this after its own public
## F2 signals, for one tag change, saying which tag it was.
##
## The scoped door: only effects whose requirements are about that tag - or
## about an ancestor of it - can have changed their answer, which on a character
## carrying a thousand effects is almost none of them. See
## GameplayEffectInhibitionRuntime.
func on_owner_tag_changed(tag: StringName) -> void:
	inhibition.on_owner_tag_changed(tag)


## The same reevaluation for a caller that cannot say which tag moved, or that
## changed several at once. Every active effect is asked.
func on_owner_tags_changed() -> void:
	inhibition.on_owner_tags_changed()


## Remove `active` without detaching/emitting/clearing anything - for
## GameplayEffectPurgeTransaction alone, reversible until the incoming
## effect's own outcome is known.
func extract_active(active: ActiveGameplayEffect) -> int:
	return membership.extract(active)


## Undo extract_active: reinsert at `at_index`, clamped so a stale index
## from a since-shrunk registry still lands somewhere.
func restore_active(active: ActiveGameplayEffect, at_index: int) -> void:
	membership.restore(active, at_index)


func tag_duration_remaining(tag: StringName) -> float:
	return GameplayEffectTimingQueries.tag_duration_remaining(tag, ActiveGameplayEffect.timing_views(membership.live_view()))


func tag_turns_remaining(tag: StringName) -> int:
	return GameplayEffectTimingQueries.tag_turns_remaining(tag, ActiveGameplayEffect.timing_views(membership.live_view()))
#endregion


#region Application state and evaluation
func generation() -> int:
	return _generation


func accepts_generation(epoch: int) -> bool:
	return not _cleaning and epoch == _generation and operations.can_admit()


## Publication may invoke game callbacks. Do not continue an old admission
## after reset, removal or replacement of its admitted spec.
func owns_publication(epoch: int, active: ActiveGameplayEffect, spec: GameplayEffectSpec) -> bool:
	if not accepts_generation(epoch) or active == null or active.spec != spec:
		return false
	return active.duration_policy() == GameplayEffectTimingState.Policy.INSTANT or contains_active(active)


func _rollback_purge(purge: GameplayEffectPurgeTransaction) -> bool:
	_pending_purges.erase(purge)
	var outcome: GameplayEffectPurgeTransaction.Settlement = purge.rollback() if purge != null else GameplayEffectPurgeTransaction.Settlement.NO_WORK
	return outcome == GameplayEffectPurgeTransaction.Settlement.RESTORED or outcome == GameplayEffectPurgeTransaction.Settlement.NO_WORK


## True if any uninhibited active effect's GameplayEffectImmunityComponent
## query matches `spec` - an inhibited immunity's owner is not currently in
## force, so it does not block.
func _is_immune_to(spec: GameplayEffectSpec) -> bool:
	# The effects that grant immunity, rather than every effect there is. Almost
	# none of them do, and every application was asking all of them.
	for active: ActiveGameplayEffect in index.immunities():
		if active.inhibited:
			continue
		if active.lifetime_definition().immune_to(spec, tags):
			return true
	return false


## Public: also called by GameplayEffectStackingRuntime, which needs to
## re-evaluate a spec against a stack's own application_order.
## `effect_handle` is null for the initial apply() evaluation (no handle
## exists yet for any effect type); a periodic tick or a stack reapplication
## passes the already-active effect's own handle.
func evaluate_spec(
	spec: GameplayEffectSpec, order: int, effect_handle: GameplayEffectHandle = null
) -> GameplayEffectEvaluationResult:
	return operations.evaluate_spec(spec, order, effect_handle)


## INSTANT and periodic effects transform the durable value once; DURATION
## and INFINITE register contributions - never both, or a periodic
## contributor would compound itself on every tick.
static func _mode_for(spec: GameplayEffectSpec) -> GameplayEffectEvaluator.Mode:
	return GameplayEffectOperationsPort.mode_for(spec)


func report_refusal(evaluation: GameplayEffectEvaluationResult) -> void:
	operations.report_refusal(evaluation)


## Builds and logs one refusal result in the same place, so it can never
## drift from what the caller actually returns.
func _refuse(status: GameplayEffectApplicationResult.Status, spec: GameplayEffectSpec) -> GameplayEffectApplicationResult:
	var result: GameplayEffectApplicationResult = GameplayEffectApplicationResult.failure(status, spec)
	refusal_log.record(result)
	return result


## Reserve monotonically before user math runs.
func reserve_application_order() -> int:
	var order: int = _next_application_order
	_next_application_order += 1
	return order


func track_purge(purge: GameplayEffectPurgeTransaction) -> void:
	_pending_purges.append(purge)


func forget_purge(purge: GameplayEffectPurgeTransaction) -> void:
	_pending_purges.erase(purge)
#endregion


#region Publication
func recompose_and_emit(source_spec: GameplayEffectSpec) -> void:
	operations.recompose_and_emit(source_spec)


## Fires post_gameplay_effect_execute for every base mutation the evaluation
## staged with execute_data - after recompose_and_emit, so a post hook always
## sees every attribute already committed and recomposed. Public: also called
## by GameplayEffectStackingRuntime after a reapplication, so a stack growth
## or refresh's own base mutations get the identical post-commit treatment
## without a second copy of this loop.
func notify_execute_hooks(mutations: Array[AttributeBaseMutation]) -> void:
	operations.notify_execute_hooks(mutations)


## Public: also called by GameplayEffectStackingRuntime after a reapplication,
## and by GameplayEffectInhibitionRuntime for a PERSISTENT binding's params.
## `effect_handle` is null for INSTANT (no handle exists) or when there is no
## active effect behind this call yet.
func play_cues(
	bindings: Array[GameplayCueBinding], spec: GameplayEffectSpec,
	effect_handle: GameplayEffectHandle = null
) -> void:
	operations.play_cues(bindings, spec, effect_handle)


## The parameters one cue of this application receives.
##
## Delegated: what a cue is told is its own question, and it grew three
## decisions the moment a binding could name an attribute to read.
func cue_params_for(
	cue_tag: StringName, spec: GameplayEffectSpec,
	effect_handle: GameplayEffectHandle = null, binding: GameplayCueBinding = null
) -> GameplayCueParams:
	return operations.cue_params_for(cue_tag, spec, effect_handle, binding)


func dispatch_events(spec: GameplayEffectSpec) -> void:
	operations.dispatch_events(spec)


func notify_received(spec: GameplayEffectSpec) -> void:
	operations.notify_received(spec)
#endregion
