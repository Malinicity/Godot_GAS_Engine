## Authored ability contract, activation-owned state and extension hooks.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayAbilityContract extends Node



## PER_ACTOR: one instance for the grant's lifetime, second activation
## refused while running. PER_EXECUTION: one instance per activation.
##
## NON_INSTANCED declares that an activation keeps no state of its own: whatever
## it needs comes from the definition or from the context it is handed. Godot
## has no class default object to run it on, and sharing one mutable Node
## between concurrent activations would give them each other's state - which is
## the bug the policy exists to make impossible. So it runs on a fresh Node that
## is never adopted as the spec's instance and never outlives the activation,
## and what the policy buys is the contract: nothing may be read back off it
## afterwards, because there is nothing to read.
enum InstancingPolicy {
	PER_ACTOR,
	PER_EXECUTION,
	NON_INSTANCED,
}

## MANUAL: input/explicit call. ON_GRANTED: tries once, never auto-retries.
## ON_GAMEPLAY_EVENT: gameplay_event_triggers decide. PASSIVE: continuously
## reevaluated - see AbilityActivationPolicyRuntime.
enum ActivationPolicy {
	MANUAL,
	ON_GRANTED,
	ON_GAMEPLAY_EVENT,
	PASSIVE,
	## Runs while the input is held: the press starts it, the release ends
	## it. Distinct from MANUAL with a wait-for-release task inside,
	## because the ability declares the shape rather than implementing it,
	## and a runtime that knows the shape can end it when the input is lost
	## for reasons the ability never sees - a window losing focus, a
	## controller unplugged.
	WHILE_INPUT_ACTIVE,
}


## Where this ability is allowed to run, once a game has a network.
##
## LOCAL_ONLY: it runs here and is nobody else's business. The default, and
##     deliberately: it is what every ability written before this existed
##     already did, and a default that changed behaviour under an existing
##     project would be this field breaking games to describe them.
## LOCAL_PREDICTED: the owning client runs it at once and asks; the authority
##     answers, and a refusal is reversed rather than argued with.
## SERVER_INITIATED: the client asks and waits. Nothing happens on the asking
##     machine until the authority says it did.
## SERVER_ONLY: the authority runs it and nobody may ask - a scripted effect,
##     an environmental trigger, anything a client requesting would be a
##     client fabricating.
##
## Frozen at grant time like the policies above it: what a grant may do is
## decided when it is granted, not by editing the scene it came from while a
## match is running.
enum NetExecutionPolicy {
	LOCAL_ONLY = GameplayNetworkRules.Execution.LOCAL_ONLY,
	LOCAL_PREDICTED = GameplayNetworkRules.Execution.LOCAL_PREDICTED,
	SERVER_INITIATED = GameplayNetworkRules.Execution.SERVER_INITIATED,
	SERVER_ONLY = GameplayNetworkRules.Execution.SERVER_ONLY,
}

## What the authority accepts from somebody else about this ability.
##
## A different question from the one above, and never a translation of it.
## `NetExecutionPolicy` says where an ability runs; this says what a remote
## machine is allowed to ask for. An ability can be predicted locally and still
## refuse a remote request to end it, and one that only ever runs on the server
## can still be asked to start by the client whose character it is.
##
## CLIENT_OR_SERVER: either machine may ask for either thing.
## SERVER_ONLY_EXECUTION: only the authority starts it. A remote request to
##     start is refused; a remote request to end is not.
## SERVER_ONLY_TERMINATION: only the authority ends it. The other way round -
##     a client may start it and may not call it off.
## SERVER_ONLY: neither. Nothing a remote machine says about this ability is
##     acted on.
##
## Frozen at grant time like everything beside it.
enum NetSecurityPolicy {
	CLIENT_OR_SERVER = GameplayNetworkRules.Security.CLIENT_OR_SERVER,
	SERVER_ONLY_EXECUTION = GameplayNetworkRules.Security.SERVER_ONLY_EXECUTION,
	SERVER_ONLY_TERMINATION = GameplayNetworkRules.Security.SERVER_ONLY_TERMINATION,
	SERVER_ONLY = GameplayNetworkRules.Security.SERVER_ONLY,
}

## Whether this activation's own state reaches the peer that owns it.
##
## REPLICATE_NO is the default and is most abilities: what a melee swing is
## doing between starting and ending is nobody's business but the machine
## running it, and replicating it is bandwidth spent on something no other
## machine acts on.
##
## REPLICATE_YES is for the ones whose middle matters - a channel a UI draws a
## bar for, a stance another player has to be able to see. It never serialises
## the instance: a Node crossing a wire is a class name a receiver would have to
## construct, and what crosses is what this addon already knows how to say.
enum ReplicationPolicy {
	REPLICATE_NO,
	REPLICATE_YES,
}

signal ability_ended(was_cancelled: bool)

@export_category("Ability Rules")
@export var ability_name: String = ""

## Frozen at grant time, same as instancing_policy.
@export var activation_policy: GameplayAbilityContract.ActivationPolicy = ActivationPolicy.MANUAL

## Frozen at grant time, same as activation_policy.
@export var net_execution_policy: GameplayAbilityContract.NetExecutionPolicy = (
	NetExecutionPolicy.LOCAL_ONLY
)

## The name of the field above, for the two readers that have to look it up
## rather than read it: the snapshot's drift watch, and the network runtime
## reading a policy off a packed scene it has no instance of.
const NET_EXECUTION_POLICY_FIELD: StringName = &"net_execution_policy"

## What the authority accepts from a remote machine about this ability.
##
## Never derived from the policy above it. An ability that runs only on the
## server is not thereby one a client may not ask to start, and one a client
## predicts is not thereby one a client may call off - mapping either onto the
## other is how an ability comes to refuse the request it was written for.
@export var net_security_policy: GameplayAbilityContract.NetSecurityPolicy = (
	NetSecurityPolicy.CLIENT_OR_SERVER
)

## Whether this activation's own state reaches the peer that owns it.
@export var replication_policy: GameplayAbilityContract.ReplicationPolicy = (
	ReplicationPolicy.REPLICATE_NO
)

## Whether the authority honours a remote request to call this off.
##
## False by default, and deliberately: a client that can end an ability on the
## authority can end it after the authority has already committed its cost, and
## the reference engine refuses that unless an ability says otherwise.
@export var server_respects_remote_cancellation: bool = false

## Whether the input crosses rather than the activation it would cause.
##
## For the abilities whose meaning is in the press and the release - a charge, a
## hold, anything where letting go is the interesting half. The authority
## resolves the input against the grant it made rather than against a handle the
## client invented, which is the whole reason the input crosses instead.
@export var replicate_input_directly: bool = false

## The names of the four fields above, for the readers that look them up rather
## than read them: the snapshot's drift watch, and the network runtime reading a
## policy off a packed scene it has no instance of.
const NET_SECURITY_POLICY_FIELD: StringName = &"net_security_policy"
const REPLICATION_POLICY_FIELD: StringName = &"replication_policy"
const REMOTE_CANCELLATION_FIELD: StringName = &"server_respects_remote_cancellation"
const REPLICATE_INPUT_FIELD: StringName = &"replicate_input_directly"

## Identity, not activation gating - effective tags are these plus dynamic_tags.
@export var ability_tags: Array[StringName] = []

## Read once at grant time into the frozen definition - editing after does nothing.
@export var instancing_policy: GameplayAbilityContract.InstancingPolicy = InstancingPolicy.PER_ACTOR

## Whether returning from `_activate_ability()` ends the ability.
##
## True is what this engine has always done and stays the default, because
## turning it off under an existing project would leave every ability running
## forever. An ability that means to outlive its own activation function - one
## that waits on a task, or on an event, and ends itself later - sets it false
## and calls `end_ability()` when it is actually done.
@export var auto_end_on_activate_return: bool = true

## Whether activating this again while it is already running is allowed.
##
## False refuses, which is what a cooldown-less ability wants: pressing twice
## does not stack. True ends the activation in flight and starts a new one, so
## the second press replaces the first rather than being ignored.
@export var retrigger_while_active: bool = false

@export var ability_level: float = 1.0

## Empty/null imposes no requirement.
@export var activation_required_query: GameplayTagQuery = null
@export var activation_blocked_query: GameplayTagQuery = null

## Granted once on active_count 0->1, retired once on 1->0 - never per PER_EXECUTION instance.
@export var activation_owned_tags: Array[StringName] = []

## On successful activation, other granted specs matching this are cancelled - not this one unless allow_self_cancel.
@export var cancel_abilities_query: GameplayTagQuery = null
@export var allow_self_cancel: bool = false

## While active_count > 0, blocks a matching new activation (BLOCKED_BY_ACTIVE_ABILITY, not BLOCKED_TAG).
@export var block_abilities_query: GameplayTagQuery = null

## Gates accepts_target() - see apply_effect_to_targets(), the sole enforcement route.
## Tag gates on whoever caused this activation, read from the event's
## instigator snapshot rather than from the world.
##
## Only consulted when an activation arrives carrying a GameplayEventData
## with tags on it. An event with no instigator does not invent one, so a
## non-empty required query refuses rather than passing by default.
@export var source_required_query: GameplayTagQuery = null
@export var source_blocked_query: GameplayTagQuery = null
@export var target_required_query: GameplayTagQuery = null
@export var target_blocked_query: GameplayTagQuery = null

@export_category("Ability Mechanics")
## Every priced entry this charges. Empty means free; resolved once at commit.
@export var costs: Array[GameplayAbilityCost] = []

## A cost authored as a gameplay effect, for a project that prices things
## that way already.
##
## Accepted only when the commit contract can prove it is an instant, silent,
## reversible charge - which is the same bar the resolver's own output has to
## clear. An effect with executions, cues or a duration is refused at grant
## rather than at the first press, because a commit that cannot be undone
## breaks the one promise this engine makes about paying for things.
@export var cost_effect: GameplayEffect = null

## Costs this engine cannot price: ammunition, an item, a stack on a tag.
##
## Each hands back an object that knows both what it took and how to put it
## back, so they are part of the same all-or-nothing commit as everything
## else rather than something a game does around it and hopes.
@export var custom_costs: Array[GameplayAbilityCustomCost] = []
@export var cooldown_effect: GameplayEffect
@export var shared_cooldown_effects: Array[GameplayEffect] = []
@export var shared_cooldown_tags: Array[StringName] = []

@export_category("Ability Triggers")
## Only consulted for ON_GAMEPLAY_EVENT - any one matching trigger wakes this.
@export var gameplay_event_triggers: Array[GameplayAbilityEventTrigger] = []

@export_category("Input Routing")
## The input slot this ability answers, or -1 when unbound.
@export var input_id: int = -1

## The InputMap action this ability answers, for a project that routes input
## by name. Empty means it does not answer one.
@export var input_action: StringName = &""

## The context of the activation currently running. Null when idle.
var current_context: GameplayEffectContext = null

var owner_asc: AbilitySystemComponent = null

## Null until granted; once set, read level/input through the accessors below.
var current_spec: GameplayAbilitySpec = null

var is_active: bool = false

## Identity of the most recent activation. PER_ACTOR reuses this Node,
## not its completion authority; each body receives its own execution owner.
var activation_id: int = 0
var _execution: AbilityLifecycleRuntime.ActivationExecution = null

## Whether this activation has already paid. One activation charges once.
var _committed: bool = false
var _committing: bool = false
var _starting: bool = false
var _ending: bool = false

var _reported_drift: bool = false

## Why the last activation happened. Replaced at the next start, including a
## direct activation with no event, so callers can inspect a completed run.
var _scope: GameplayAbilityActivationScope = null


#region What an ability is told
## The event that activated this, or null when a call did.
##
## Handed over rather than rebuilt: everything the event knew - the tag that
## fired it, the magnitude it carried, who it was aimed at - is on it, and an
## ability that reconstructed any of that from the world would be reading a
## world that has moved on since.
func get_activation_event() -> GameplayEventData:
	var activation: GameplayAbilityActivationContext = _scope.context() if _scope != null else null
	return activation.gameplay_event if activation != null else null


## What this activation was aimed at, or null when it was aimed at nothing.
##
## The other half of `get_activation_event()`. Whoever starts an ability can
## hand it its targets in the activation's effect context - a game's own input
## code, an AI, a console command, a replay - and an ability had no way to read
## them: the doors in were a task that waits and a provider that confirms, both
## of which are for an aim with a middle. A hit that lands on the frame it was
## pressed has no middle, and was reduced to finding its own target in a world
## the caller had already decided about.
func get_activation_target_data() -> GameplayAbilityTargetData:
	var activation: GameplayAbilityActivationContext = _scope.context() if _scope != null else null
	return activation.effect_context.target_data if activation != null and activation.effect_context != null else null



## Called once, after this ability has been granted and wired to its owner.
##
## Empty here: it is a hook, and an ability that needs nothing does nothing.
func on_granted() -> void:
	pass


## Called once, as the grant is being taken away, before anything is severed.
func on_removed() -> void:
	pass


## Called when the body this ability happens to has been exchanged.
##
## Announced rather than polled, so an ability holding a reference to the old
## avatar is told rather than finding out by acting on a corpse.
func on_avatar_changed(_old_avatar: Node, _new_avatar: Node) -> void:
	pass


## Whether this ability may be cancelled from outside right now.
##
## True by default, because refusing to be cancelled is the exception and an
## ability that never says otherwise should behave the way every ability
## behaved before there was a way to say it. An uninterruptible finisher
## overrides it; a teardown ignores it, because a component going away is not a
## request.
## Whether this ability wants the event that matched one of its triggers.
##
## The trigger says the event is for this ability; this says whether it wants
## it right now. Answering false is a refusal without a reason, so anything
## the caller should be told about belongs in a tag gate instead.
func should_respond_to_event(_event: GameplayEventData) -> bool:
	return true


## An answer set at runtime, when something set one. -1 means nobody did and
## the virtual below decides.
##
## An override rather than a field replacing the virtual: an ability that
## computes whether it may be interrupted - not while the blade is down, not
## during the last half second - is answering a question a boolean cannot,
## and replacing it with one would silently break every ability that did.
var _cancelability_override: int = -1


## Say whether this may be cancelled, overruling what the ability computes.
func set_can_be_cancelled(value: bool) -> void:
	_cancelability_override = 1 if value else 0


## What everything asks. The override when there is one, the ability's own
## answer when there is not.
func is_cancellable() -> bool:
	if _cancelability_override >= 0:
		return _cancelability_override == 1
	return can_be_cancelled()


func can_be_cancelled() -> bool:
	return true
#endregion


#region Spec accessors
## current_spec once granted; the exported default for an uncommitted probe.
func get_ability_level() -> float:
	return current_spec.level if current_spec != null else ability_level


func get_input_id() -> int:
	return current_spec.input_id if current_spec != null else input_id


## Null when this instance was never granted through the grant pipeline.
func get_ability_handle() -> GameplayAbilityHandle:
	return current_spec.handle if current_spec != null else null
#endregion
