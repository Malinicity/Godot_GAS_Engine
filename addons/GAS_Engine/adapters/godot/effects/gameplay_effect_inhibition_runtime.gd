## Owns whether an active effect's receipt (granted tags, contributed
## modifiers) is actually attached to the tag runtime/aggregator, and
## reevaluates every active effect's ongoing/removal tag requirements
## whenever the owner's tags change.
##
## `ActiveGameplayEffect.granted_tags`/`contributed_modifiers` are the
## logical receipt of what an effect grants, kept even while inhibited; this
## runtime is the one place that decides whether that receipt is currently
## applied. Composed into GameplayEffectRuntime, same pattern as
## GameplayEffectHandleRegistry/GameplayLiveMagnitudeRegistry.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectInhibitionRuntime extends RefCounted

## A cap on reevaluation passes, not on how many effects can be inhibited -
## an effect whose own granted tag falsifies its own ongoing_query would
## otherwise oscillate forever within one reevaluation.
const MAX_REQUIREMENT_REEVALUATION_PASSES: int = 64

var operations: GameplayEffectOperationsPort = GameplayEffectOperationsPort.new()
var membership: GameplayEffectActiveRegistry = null
var tags: GameplayTagRuntime = null
var attributes: GameplayAttributeRuntime = null
var live_magnitudes: GameplayLiveMagnitudeRegistry = null
var commands: GameplayEffectLifecyclePort = null

## >0 while application/removal/inhibit/uninhibit is mid-mutation - a tag
## change from inside one of those (e.g. granting a tag mid-commit) only
## marks requirements dirty instead of reevaluating against a registry that
## is not yet coherent.
var _mutation_depth: int = 0
var _reevaluating: bool = false
var _dirty: bool = false

## Which tags moved while a mutation was in flight.
##
## A deferred reevaluation used to walk every active effect, because nothing
## remembered what had moved - so every effect that granted a tag paid, on
## application, for asking each effect already on the character whether a tag
## it has nothing to do with changed its answer. Measured with fifty standing,
## that walk was 150 of the 650 microseconds one application took. The tags are
## remembered now, and the pass they defer is the scoped one a tag change
## outside a mutation already makes.
var _dirty_tags: Dictionary[StringName, bool] = {}

## Whether something that cannot say which tag moved asked during a mutation,
## which is the one case the deferred pass still walks everything for.
var _dirty_unscoped: bool = false


#region Mutation-depth guard
func begin_state_mutation() -> void:
	_mutation_depth += 1


func end_state_mutation() -> void:
	_mutation_depth = maxi(_mutation_depth - 1, 0)
	if _mutation_depth == 0 and _dirty:
		_reevaluate(_deferred_first_pass())


## What the reevaluation a mutation deferred walks first.
##
## Everything, when something asked without saying which tag moved. Otherwise
## the effects whose requirements are about a tag that moved - or an ancestor of
## one - in the order the full list holds them, so the transitions happen in the
## order walking everything would have made them in: an effect whose
## requirements name none of those tags cannot have changed its answer, and is
## the only thing left out.
func _deferred_first_pass() -> Array[ActiveGameplayEffect]:
	if _dirty_unscoped:
		return membership.snapshot()
	var wanted: Dictionary[ActiveGameplayEffect, bool] = {}
	for tag: StringName in _dirty_tags:
		for active: ActiveGameplayEffect in membership.index.requirement_dependents(tag):
			wanted[active] = true
	var first: Array[ActiveGameplayEffect] = []
	if wanted.is_empty():
		return first
	for active: ActiveGameplayEffect in membership.live_view():
		if wanted.has(active):
			first.append(active)
	return first
#endregion


#region Tag-driven reevaluation
## Called by AbilitySystemComponent.emit_tag_change(), after its own public
## F2 signals, for every tag change - not only ones caused by an effect.
func on_owner_tags_changed() -> void:
	if _mutation_depth > 0:
		_dirty = true
		_dirty_unscoped = true
		return
	_reevaluate(membership.snapshot())


## One tag moved, and only what is about it can have changed its answer.
##
## The first pass walks the effects whose ongoing or removal query names that
## tag or an ancestor of it. Any pass after the first walks everything: a
## transition grants and removes tags of its own, and what those changed is no
## longer only about the tag that started this.
##
## Deferred the same way as the unscoped call when a mutation is in flight, and
## remembered by tag, so the pass the mutation defers asks about the tags that
## moved while it ran - every one of them, since a mutation can move several.
func on_owner_tag_changed(tag: StringName) -> void:
	if _mutation_depth > 0:
		_dirty = true
		_dirty_tags[tag] = true
		return
	_reevaluate(membership.index.requirement_dependents(tag))


## 1. reentrant call while already reevaluating -> mark dirty, return.
## 2. snapshot active handles, evaluate, apply transitions.
## 3. repeat while dirty, until stable or the pass cap is hit.
func _reevaluate(first_pass: Array[ActiveGameplayEffect]) -> void:
	if _reevaluating:
		_dirty = true
		_dirty_unscoped = true
		return
	_reevaluating = true
	begin_state_mutation()

	var passes: int = 0
	var converged: bool = false
	var last_pass_changed: Array[ActiveGameplayEffect] = []
	var over: Array[ActiveGameplayEffect] = first_pass
	while passes < MAX_REQUIREMENT_REEVALUATION_PASSES:
		_forget_what_moved()
		passes += 1
		last_pass_changed = _reevaluate_one_pass(over)
		if last_pass_changed.is_empty() and not _dirty:
			converged = true
			break
		# Everything, from here on. The first pass could be narrowed to what the
		# tag was about; a pass after something transitioned cannot.
		over = membership.snapshot()

	if not converged:
		_freeze_as_inhibited_and_diagnose(last_pass_changed)
		# Stop for this call no matter what triggered dirty during the last
		# pass - unwinding end_state_mutation() below must not immediately
		# restart a reevaluation that just proved it cannot converge.
		_forget_what_moved()

	operations.recompose_and_emit(null)
	_reevaluating = false
	end_state_mutation()


## A pass is about to walk what moved, so what moved has been heard.
func _forget_what_moved() -> void:
	_dirty = false
	_dirty_unscoped = false
	_dirty_tags.clear()


## One pass over a snapshot of active effects. Returns every effect that
## transitioned, so the caller knows whether another pass could be needed -
## and, if the cycle never stabilizes, exactly which ones were oscillating.
func _reevaluate_one_pass(over: Array[ActiveGameplayEffect]) -> Array[ActiveGameplayEffect]:
	var changed: Array[ActiveGameplayEffect] = []
	for active: ActiveGameplayEffect in over:
		# The list was taken before any of this ran, and a transition can remove
		# an effect further down it.
		if not membership.contains(active):
			continue
		if _apply_removal_if_due(active):
			changed.append(active)
			continue
		if _apply_ongoing_transition(active):
			changed.append(active)
	return changed


func _apply_removal_if_due(active: ActiveGameplayEffect) -> bool:
	var query: GameplayTagQuery = active.lifetime_definition().removal_query()
	if query == null or query.is_empty():
		return false
	if not operations.is_available() or not query.matches_runtime(tags):
		return false
	commands.remove_effect(active.handle)
	return true


func _apply_ongoing_transition(active: ActiveGameplayEffect) -> bool:
	var satisfied: bool = _ongoing_satisfied(active)
	if not membership.contains(active) or active.inhibited == not satisfied:
		return false
	set_inhibited(active, not satisfied)
	return true


func _ongoing_satisfied(active: ActiveGameplayEffect) -> bool:
	var query: GameplayTagQuery = active.lifetime_definition().ongoing_query()
	if query == null or query.is_empty():
		return true
	return operations.is_available() and query.matches_runtime(tags)


## A cycle that never stabilizes forces every still-oscillating effect
## inhibited, regardless of which state the final pass happened to leave it
## in - flip-flopping ends on whichever phase the pass cap lands on, and
## that parity is not a fact about the effect. Never removed, never toggled
## again this call. Inhibited is the fail-safe: an effect that cannot be
## proven ongoing does not act as if it were.
func _freeze_as_inhibited_and_diagnose(implicated: Array[ActiveGameplayEffect]) -> void:
	push_warning(
		"GAS_Engine: ongoing-requirement reevaluation did not converge within "
		+ str(MAX_REQUIREMENT_REEVALUATION_PASSES) + " passes; leaving affected effects inhibited."
	)
	var still_active: Array[ActiveGameplayEffect] = membership.snapshot()
	for active: ActiveGameplayEffect in implicated:
		if not still_active.has(active):
			continue
		set_inhibited(active, true)
		operations.publish_requirement_cycle(active.handle)
#endregion


#region Inhibit/uninhibit
func set_inhibited(active: ActiveGameplayEffect, new_inhibited: bool) -> void:
	if active.inhibited == new_inhibited:
		return
	active.inhibited = new_inhibited
	set_attached(active, not new_inhibited)
	if membership.contains(active) and active.inhibited == new_inhibited:
		operations.publish_inhibition(active.handle, new_inhibited)
#endregion


#region Attach/detach - the single owner of ActiveGameplayEffect.state_attached
## Called once, right after `active` is registered, to decide its starting
## inhibited/attached state from the target's current tags.
func initialize(active: ActiveGameplayEffect) -> void:
	begin_state_mutation()
	var receipts: Array[GameplayTagState.ChangeReceipt] = stage_initial_attachment(active)
	if membership.contains(active) and attributes != null:
		var mutations: Array[AttributeMutationResult] = attributes.recompose_all()
		prepare_attachment_publication(active)
		publish_tag_changes(active, active.state_attached, receipts)
		operations.publish_attribute_changes(mutations, active.spec)
		finish_attachment(active, active.state_attached)
	end_state_mutation()


## Stage only native state. The caller owns the publication boundary.
func stage_initial_attachment(active: ActiveGameplayEffect) -> Array[GameplayTagState.ChangeReceipt]:
	active.state_attached = false
	var satisfied: bool = _ongoing_satisfied(active)
	active.inhibited = not satisfied
	if satisfied and membership.contains(active) and attributes != null:
		return stage_attachment(active, true)
	var none: Array[GameplayTagState.ChangeReceipt] = []
	return none


## Finish runtime-only receipts of an effect already provisionally extracted by
## GameplayEffectPurgeTransaction. Tags/contributions were removed there and
## must not be removed a second time here.
func finalize_purged(active: ActiveGameplayEffect) -> void:
	if active == null:
		return
	active.state_attached = false
	live_magnitudes.disconnect_bindings_for(active)
	_deactivate_persistent_cues(active)


## attached -> false drops the receipt from the aggregator/tag runtime
## without clearing it; false -> true re-adds the same receipt unchanged.
## Idempotent either direction.
func set_attached(active: ActiveGameplayEffect, attached: bool) -> void:
	if active.state_attached == attached:
		return
	begin_state_mutation()
	var receipts: Array[GameplayTagState.ChangeReceipt] = stage_attachment(active, attached)
	var mutations: Array[AttributeMutationResult] = attributes.recompose_all()
	if attached:
		prepare_attachment_publication(active)
	publish_tag_changes(active, attached, receipts)
	operations.publish_attribute_changes(mutations, active.spec)
	finish_attachment(active, attached)
	end_state_mutation()


## All references, contributions and attachment identity are installed before
## the first signal, live binding callback, tick or cue can observe them.
func stage_attachment(active: ActiveGameplayEffect, attached: bool) -> Array[GameplayTagState.ChangeReceipt]:
	var receipts: Array[GameplayTagState.ChangeReceipt] = []
	if active.state_attached == attached:
		return receipts
	for tag: StringName in active.granted_tags:
		receipts.append(tags.change_one(tag, attached))
	if attached:
		attributes.add_contributions(active.contributed_modifiers)
	else:
		live_magnitudes.disconnect_bindings_for(active)
		attributes.remove_contributions_of(active.application_order)
	active.state_attached = attached
	return receipts


func publish_tag_changes(
	active: ActiveGameplayEffect, attached: bool, receipts: Array[GameplayTagState.ChangeReceipt]
) -> void:
	for receipt: GameplayTagState.ChangeReceipt in receipts:
		if active.state_attached != attached or (attached and not membership.contains(active)):
			return
		operations.publish_tag_receipt(receipt)


## Subscribe after native state is installed, before a tag or attribute
## observer can move a capture. Cues and ticks remain postpublication.
func prepare_attachment_publication(active: ActiveGameplayEffect) -> void:
	if not active.state_attached or not membership.contains(active) or live_magnitudes == null:
		return
	if GameplayEffectOperationsPort.mode_for(active.spec) == GameplayEffectEvaluator.Mode.CONTRIBUTION:
		live_magnitudes.create_bindings_for(active)


func finish_attachment(active: ActiveGameplayEffect, attached: bool) -> void:
	if active.state_attached != attached:
		return
	if not attached:
		_deactivate_persistent_cues(active)
		return
	if not membership.contains(active):
		return
	_resume_periodic_clock(active)
	if membership.contains(active) and active.state_attached:
		_activate_persistent_cues(active)


## "Entra uninhibited" - a fresh lifecycle activation every time this runs,
## never reusing a handle from a previous attach: uninhibiting always
## appends new ones onto an array `_deactivate_persistent_cues` already
## emptied.
func _activate_persistent_cues(active: ActiveGameplayEffect) -> void:
	operations.attach_cues(active)


func _deactivate_persistent_cues(active: ActiveGameplayEffect) -> void:
	operations.detach_cues(active)


func _resume_periodic_clock(active: ActiveGameplayEffect) -> void:
	if not active.is_periodic():
		return
	match active.clock_rules().inhibition_policy():
		GameplayEffectClockRules.Inhibition.EXECUTE_IMMEDIATELY_ON_UNINHIBIT:
			# Unconditionally, which is what the name says and what the
			# reference does. It used to fire only when a whole period had
			# gone by under inhibition, so an effect inhibited for a fifth of
			# its period executed there and did nothing here - a difference
			# neither reading looked wrong for.
			commands.tick(active.handle)
			active.restart_period_clock()
		GameplayEffectClockRules.Inhibition.RESET_PERIOD_ON_UNINHIBIT:
			active.restart_period_clock()
		GameplayEffectClockRules.Inhibition.SKIP_MISSED_TICKS:
			pass
#endregion
