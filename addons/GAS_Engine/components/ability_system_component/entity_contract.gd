## Scene contract, exported configuration, stable runtime views and lifecycle.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name AbilitySystemEntityContract extends Node

#region Signals
## A tag's count went from zero to one.
signal tag_added(tag: StringName)

## A tag's count changed while staying above zero.
signal tag_count_changed(tag: StringName, new_count: int)

## A tag's count reached zero and it was dropped.
signal tag_removed(tag: StringName)

## A tag, or anything under it, changed count.
signal tag_or_child_count_changed(tag: StringName, new_count: int)

## A tag, or anything under it, appeared or went away.
signal tag_or_child_presence_changed(tag: StringName, present: bool)

## An attribute's effective value actually moved. Never emitted for a write that
## resolved to the same value.
signal attribute_changed(
	attribute_name: StringName, old_value: float, new_value: float, effect_spec: GameplayEffectSpec
)

## This ASC successfully applied an effect to someone else.
signal effect_applied_to_target(target_asc: AbilitySystemComponent, spec: GameplayEffectSpec)

## This ASC received an effect from someone.
signal effect_received(source_asc: AbilitySystemComponent, spec: GameplayEffectSpec)

## An application was refused, with the reason and attribute if any. Kept for
## evaluator failures - a component's own reason lives on the finished signal below.
signal effect_application_refused(
	status: AttributeEvaluationResult.Status, attribute_name: StringName
)

## Every apply_*_result() call emits this once, success or failure - every
## reason a legacy refusal signal could carry, plus every component reason.
signal gameplay_effect_application_finished(result: GameplayEffectApplicationResult)

## One periodic tick ran - the same "execution" GameplayEffectComponent.
## on_effect_executed() means, extended to the ASC as one typed signal.
signal gameplay_effect_executed(spec: GameplayEffectSpec, active_effect: ActiveGameplayEffect)

## A gameplay event reached this ASC.
signal gameplay_event_received(event: GameplayEventData)

signal active_effect_added(active_effect: ActiveGameplayEffect)
signal active_effect_removed(active_effect: ActiveGameplayEffect)

## A REFRESH_DURATION reapplication renewed an existing instance - never a
## remove/add pair, or a UI would rebuild an icon that was still there.
signal active_effect_refreshed(active_effect: ActiveGameplayEffect)

## An activation attempt was refused, with the closed reason why.
signal ability_activation_failed(ability: GameplayAbility, reason: AbilityRuntime.ActivationError)

## The same refusal, said in a vocabulary a UI can act on.
##
## The enum is what code switches on and it stays. A tag is what a game maps to
## a message, an icon or a sound, and mapping an enum value to those means every
## project writing the same switch. The existing signal is not removed: this is
## a second way to hear one thing.
signal ability_activation_failed_with_tag(
	handle: GameplayAbilityHandle,
	error: AbilityRuntime.ActivationError,
	failure_tag: StringName
)

## AbilityRuntime.try_activate() started this instance - accepted, not
## finished. See ability_runtime_ended for the outcome.
## An ability was granted. The moment a handle starts naming something.
signal ability_granted(handle: GameplayAbilityHandle)

## An ability tried to pay for itself: every attempt, `result.status` saying
## whether it paid and started its cooldowns or why it did not.
##
## The moment an activation becomes irreversible, and the one somebody debugging
## a cost asks about: it is where the resources went and where the cooldown
## began - or the reason neither happened - and a listener could see none of it
## before.
signal ability_committed(handle: GameplayAbilityHandle, result: AbilityCommitResult)

## A one-shot cue was played on this entity.
signal cue_executed(cue_tag: StringName)

## Somebody said yes, or no, without naming a slot. Announced as well as
## routed, so a UI can dismiss itself on the same press that confirmed a cast.
signal generic_confirmed
signal generic_cancelled

signal ability_activated(handle: GameplayAbilityHandle, instance: GameplayAbility)

## The body an ability happens to has been swapped for another one.
##
## Announced rather than discovered: an ability holding a reference to the
## old avatar has to be told, and polling for it would mean every ability
## checking every frame whether the world moved under it.
signal ability_actor_info_changed(old_avatar: Node, new_avatar: Node)

## The canonical, handle-addressed superset of the instance's own
## `ability_ended` - fires for every activation this ASC started.
signal ability_runtime_ended(
	handle: GameplayAbilityHandle,
	instance: GameplayAbility,
	was_cancelled: bool,
	reason: GameplayAbilityTask.CancelReason
)

## An indirect LIVE-magnitude cycle did not converge within the cap - the
## attribute named is where it was cut off, keeping its last resolved magnitude.
signal live_magnitude_cycle_aborted(attribute_name: StringName)

## An ongoing tag requirement stopped/started being satisfied - never on the
## initial application, never paired with added/removed.
signal active_effect_inhibition_changed(handle: GameplayEffectHandle, inhibited: bool)

## An ongoing/removal reevaluation did not converge within the pass cap.
## Left inhibited as a fail-safe, never removed or left undetermined.
signal effect_requirement_cycle_aborted(handle: GameplayEffectHandle)

## A stack's count actually changed - never for a non-growing overflow, nor
## an expiration policy re-set at the same count.
## How long an active effect has left, when something changed it - a refresh,
## a stack, a caller setting it. Emitted where the value moves rather than
## polled, so a UI bar can follow it without asking every frame.
signal active_effect_time_changed(handle: GameplayEffectHandle, remaining: float)

## A grant's own state changed: its level, its input binding, its dynamic
## tags. What a list of abilities redraws on.
signal ability_spec_changed(handle: GameplayAbilityHandle)

signal active_effect_stack_changed(handle: GameplayEffectHandle, old_count: int, new_count: int)

## A stack was already at its limit when another application arrived.
signal active_effect_stack_overflowed(handle: GameplayEffectHandle)

## Every removal, typed - superset of `active_effect_removed` (still emitted
## too), which cannot tell expiration apart from remove/cleanse/teardown.
signal gameplay_effect_removal_finished(active_effect: ActiveGameplayEffect, reason: ActiveGameplayEffect.RemovalReason)
#endregion


#region Configuration
@export_category("State Management")
@export var attribute_sets: Array[AttributeSet] = []:
	set(value):
		attribute_sets = value
		if is_node_ready():
			_adopt_attribute_sets()

## When false - the default - this component works on its own deep copies
## rather than on the authored resources. See `set_attribute_sets()` for what
## sharing them actually costs.
@export var share_attributes: bool = false:
	set(value):
		share_attributes = value
		if is_node_ready():
			_adopt_attribute_sets()

@export_category("Tag relationships")
## One place that says which kinds of ability block, cancel and require which,
## instead of the same rule written on every ability it happens to be about.
##
## Optional, and additive only: nothing in it can make an ability activatable
## that its own declaration refused. A central table quietly overruling what an
## ability says about itself is a rule nobody reading the ability could account
## for.
@export var ability_tag_relationships: GameplayAbilityTagRelationships = null

@export_category("Suppression")
## Do not play cues on this component.
##
## Locally. It is not the same statement as "do not tell anybody a cue
## happened": a dedicated server plays nothing and still has to say what
## occurred, and a switch that meant both would make that impossible to
## express. F6.6 gives replication its own answer.
@export var suppress_cues: bool = false

## Refuse every ability grant on this component.
##
## For a component being torn down, or one a game has decided is a spectator.
## A refusal, in whatever shape the operation already refuses in - an invalid
## handle from a grant, false from a retirement - rather than a silent no,
## which would look exactly like a grant that worked.
@export var suppress_ability_grants: bool = false

@export_category("Input")
## The slots that mean yes and no when nothing more specific is bound.
##
## Two ids rather than a convention, because which key confirms is the game's
## decision and an engine that picked one would be picking it for every game.
## Left at -1, the generic doors are still callable directly - a touch UI has
## a confirm button and no key at all.
@export var generic_confirm_input_id: int = -1
@export var generic_cancel_input_id: int = -1

@export_category("Compatibility")
## Which set of contracts this component answers by.
##
## The default stays GODOT_NATIVE, and has to: a phase cannot change what an
## existing project already does by being installed. A component only follows
## the channel-folded contract where they differ once somebody asks for it
## here.
@export var compatibility_profile: GameplayCompatibilityProfile = GameplayCompatibilityProfile.new():
	set(value):
		compatibility_profile = value
		if _composition != null:
			_composition.attributes.compatibility_profile = value
#endregion


var _composition: GameplayEntityComposition = GameplayEntityComposition.new()

## Stable views of the entity's composed graph.
var attributes: GameplayAttributeRuntime:
	get:
		return _composition.attributes

var tags: GameplayTagRuntime:
	get:
		return _composition.tags

var effects: GameplayEffectRuntime:
	get:
		return _composition.effects

var scheduler: GameplayEffectScheduler:
	get:
		return _composition.scheduler

var ability_runtime: AbilityRuntime:
	get:
		return _composition.ability_runtime

var command_queue: GameplayAbilityCommandQueue:
	get:
		return _composition.command_queue

var events: GameplayEventRuntime:
	get:
		return _composition.events

var actor_info: GameplayAbilityActorInfo:
	get:
		return _composition.actor_info

## The one way this component talks to another machine, or null.
##
## Exactly one, and it is a reference rather than something looked up: two
## would be a component two authorities disagree about, and a lookup would be
## a component whose network can be changed without it knowing. Null is the
## ordinary case and always will be - a single-player game has no authority
## to ask, and nothing in this component behaves differently for the absence.
##
## Set by GameplayNetworkRuntime.attach() rather than by hand: a component
## pointing at a runtime that has not registered it is one whose messages
## name an entity nobody can resolve.
var network: GameplayNetworkRuntime = null

## Set once, by dispose(). A second teardown must not run: the first one
## already severed the references the second would walk.
var _disposed: bool:
	get:
		return _composition.is_disposed()

#region Lifecycle
## Says what happens here to whoever is debugging, and nothing at all when
## nobody is. See GasDebugChannel: it listens to this component's own signals
## rather than being reported to from inside the runtimes, so there is one
## description of what happened rather than two that can disagree.
var debug_channel: GasDebugChannel:
	get:
		return _composition.debug_channel
	set(value):
		_composition.debug_channel = value


func _ready() -> void:
	_composition.start(self as AbilitySystemComponent)


## Whether this component answers by the channel-folded contracts where they differ.
##
## Asked by the runtimes rather than decided by them: two runtimes reading the
## same profile agree, and two runtimes each deciding what "compatible" means
## do not.
func uses_channel_folded_contracts() -> bool:
	return compatibility_profile != null and compatibility_profile.is_channel_folded()


## The single handover: both exports above route here, so the sets and the
## policy that copies them can never be applied one without the other.
## Adopt one more attribute set, and hand back the receipt that retires it.
##
## Incremental on purpose: a loadout going on must not re-initialise the
## attributes already here, because initialising re-seeds current from base
## and a kit should not heal anybody.
func register_attribute_set(authored: AttributeSet) -> RegisteredAttributeSetHandle:
	if _disposed:
		return null
	var taken: AttributeSet = attributes.adopt_attribute_set(authored, not share_attributes)
	if taken == null:
		return null
	return RegisteredAttributeSetHandle.of(taken, self as AbilitySystemComponent)


## Let go of a set this component adopted. False for a receipt from somebody
## else's component, which is the case a shared loadout Resource makes real.
func unregister_attribute_set(handle: RegisteredAttributeSetHandle) -> bool:
	if _disposed or handle == null or not handle.is_valid() or handle.owner_asc != self:
		return false
	return attributes.release_attribute_set(handle.adopted)


func _adopt_attribute_sets() -> void:
	attributes.set_attribute_sets(attribute_sets, not share_attributes)


func _process(delta: float) -> void:
	# Disabled automatic processing denotes a caller-driven simulation step.
	# Such a step has the explicit local cap, not a shared render-frame quota.
	var frame: int = Engine.get_process_frames() if is_processing() else -1
	_composition.advance_time(delta, frame)
	if network != null:
		network.poll_network()


## Advance turn-based effects. Called by an external turn manager; the frame
## loop never consumes turns.
func advance_turn(turns: int = 1) -> void:
	_composition.advance_turn(turns)


## Used by scene-facing admission adapters, not by teardown publication.
func can_accept_gameplay() -> bool:
	return _composition.accepts_gameplay()


## Stop everything and return to a clean state.
##
## Idempotent because each of its four steps is: `effects.cleanup()` returns at
## once on an empty registry, `abort_all` walks no specs and asks for no
## reevaluation under ASC_CLEANUP, and the three `clear()`s announce nothing.
## It used to be told so instead, by a flag lowered only when an effect was
## applied - so an ASC cleaned up once and then given an ability had a flag
## saying clean and no effects to contradict it, and the second cleanup returned
## before aborting anything. Cleanup owns four things; the shortcut asked one.
func cleanup() -> void:
	_composition.cleanup(self as AbilitySystemComponent)


## Terminal teardown. cleanup() remains a reusable reset for a live ASC.
func dispose() -> void:
	_composition.dispose(self as AbilitySystemComponent)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		dispose()
#endregion


#region Suppression diagnostics
## What the two suppressions are called in the ledger below. Constants because
## a bare string here collides with unrelated words elsewhere in the addon, and
## because a key spelled at two call sites is a key that drifts.
const CUE_SUPPRESSION: StringName = &"suppression.cues"
const GRANT_SUPPRESSION: StringName = &"suppression.grants"

## Which suppressions have already been mentioned, so a switch that is on for
## a whole match is diagnosed once rather than sixty times a second.
var _suppressions_said: Dictionary[StringName, bool] = {}


## Whether this is suppressed, saying so the first time it comes up.
func _suppressed(what: StringName, switched_off: bool, why: String) -> bool:
	if not switched_off:
		return false
	if not _suppressions_said.has(what):
		_suppressions_said[what] = true
		push_warning(why)
	return true
#endregion
