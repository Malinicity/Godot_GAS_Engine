## What was granted: a handle, the frozen definition it was granted from, and
## the runtime instance state that belongs to the grant rather than to any one
## activation.
##
## This is the registry entry `AbilityRuntime` actually keeps. A
## `GameplayAbility` Node is one running instance of it, not the grant itself
## - which is the separation this task exists to make.
##
## Phase 3 still resolves every spec to exactly one `per_actor_instance`;
## `active_instances` and the counters below exist now so Task 5's
## PER_EXECUTION policy has somewhere to land without another spec-shaped
## type appearing later.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilitySpec extends GameplayAbilityGrantState

var definition: GameplayAbilityDefinitionSnapshot = null:
	set(value):
		if definition == value:
			return
		definition = value
		policy_membership_changed.emit()

var source: GameplayAbilitySource = null


## Phase 3's one instance. Always this ability's PER_ACTOR Node, parented
## under the owning ASC.
var per_actor_instance: GameplayAbility = null

## Empty in Phase 3. Reserved for PER_EXECUTION.
var active_instances: Array[GameplayAbility] = []

## The outcome of this spec's own most recent try_activate() call, retained
## for the runtime debugger alone - "why didn't Fireball activate" answered
## by reading this rather than requiring a listener already connected to
## AbilitySystemComponent.ability_activation_failed at the moment it fired.
## Never gameplay authority: nothing reads this to decide anything.
var last_activation_result: GameplayAbilityActivationReceipt = null


## Native callers request a typed projection of the semantic registry.
static func snapshot_from(registry: GameplayAbilityGrantRegistry) -> Array[GameplayAbilitySpec]:
	var found: Array[GameplayAbilitySpec] = []
	if registry == null:
		return found
	for row: GameplayAbilityGrantState in registry.snapshot():
		var spec: GameplayAbilitySpec = row as GameplayAbilitySpec
		if spec != null:
			found.append(spec)
	return found

## Only sealed snapshots are safe to classify once. Unsealed spec definitions
## may be edited without replacing the Resource reference.
func policy_membership_flags() -> int:
	if definition == null or not definition.is_sealed():
		return PolicyMembership.UNCLASSIFIED
	var flags: int = 0
	if definition.activation_policy == GameplayAbility.ActivationPolicy.PASSIVE:
		flags |= PolicyMembership.PASSIVE
	for trigger: GameplayAbilityEventTrigger in definition.gameplay_event_triggers:
		if trigger == null or trigger.event_query == null:
			continue
		match trigger.source:
			GameplayAbilityEventTrigger.Source.OWNED_TAG_ADDED:
				flags |= PolicyMembership.OWNED_TAG_ADDED
			GameplayAbilityEventTrigger.Source.OWNED_TAG_PRESENT:
				flags |= PolicyMembership.OWNED_TAG_PRESENT
	return flags


## Consumer value reading, deliberately without a Node or definition reference.
class Reading extends RefCounted:
	var handle: GameplayAbilityHandle = null
	var level: float = 1.0
	var input_id: int = -1
	var input_action: StringName = &""
	var dynamic_tags: Array[StringName] = []
	var active_count: int = 0
	var pending_remove: bool = false


func reading() -> Reading:
	var value: Reading = Reading.new()
	if handle != null:
		value.handle = GameplayAbilityHandle.new()
		value.handle.owner_instance_id = handle.owner_instance_id
		value.handle.id = handle.id
		value.handle.seal_identity()
	value.level = level
	value.input_id = input_id
	value.input_action = input_action
	value.dynamic_tags = dynamic_tags.duplicate()
	value.active_count = active_count
	value.pending_remove = pending_remove
	return value
