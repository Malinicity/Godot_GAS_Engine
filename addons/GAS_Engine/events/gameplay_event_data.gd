## The typed payload every gameplay event carries.
##
## Upstream passed a `Dictionary` here, which meant each listener decided for
## itself what keys existed and what they held. A listener that guessed wrong
## failed silently, because a missing key reads as null rather than as an error.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEventData extends RefCounted

## The hierarchical tag this event was broadcast under, e.g. Event.Damage.Taken.
var event_tag: StringName = &""

## Who caused the event. May be null for an event with no actor.
var instigator: Node = null

## Who the event is about.
var target: Node = null

## The single scalar an event carries. Events that need more than one number
## carry a context instead; this field is not a place to pack two meanings.
var magnitude: float = 0.0

## The originating effect context, when the event came from an effect.
var context: GameplayEffectContext = null

## Two slots for whatever an ability needs to hand its listeners that is not
## one of the fields above - a weapon, a card, a definition.
##
## Objects rather than a typed field because the engine cannot know what a
## game means by them, and two rather than one because the reference has two
## and a game porting from it should not have to pack a pair into a context.
## Neither crosses a network: GameplayEventWire carries what the registry can
## name and omits the rest.
var optional_object: Object = null
var optional_object2: Object = null

## What the instigator and the target had on them when this was dispatched.
##
## Snapshots, not views. A listener woken three frames later is about the
## moment the event happened, and reading the world at that point would answer
## a different question - one the sender never asked. An absence stays an
## empty array rather than becoming a tag that matches nothing, because those
## are different answers to a query.
var instigator_tags: Array[StringName] = []
var target_tags: Array[StringName] = []

## Empty is a valid captured reading. Legacy nonempty authored arrays are
## also explicit; set these flags for authored empty snapshots.
var instigator_tags_captured: bool = false
var target_tags_captured: bool = false

## What the event was aimed at, when it came from something aimed.
var target_data: GameplayAbilityTargetData = null


## Snapshot at dispatch/activation, keeping explicitly opaque objects by
## identity. An uncopyable custom context refuses the snapshot.
func copied() -> GameplayEventData:
	var result: GameplayEventData = GameplayEventData.new()
	result.event_tag = event_tag
	result.instigator = instigator if is_instance_valid(instigator) else null
	result.target = target if is_instance_valid(target) else null
	result.magnitude = magnitude
	result.optional_object = optional_object if is_instance_valid(optional_object) else null
	result.optional_object2 = optional_object2 if is_instance_valid(optional_object2) else null
	result.instigator_tags = instigator_tags.duplicate()
	result.target_tags = target_tags.duplicate()
	result.instigator_tags_captured = instigator_tags_captured
	result.target_tags_captured = target_tags_captured
	if context != null:
		result.context = context.copied_for_activation()
		if result.context == null:
			return null
	if target_data != null:
		if context != null and target_data == context.target_data:
			result.target_data = result.context.target_data
		else:
			result.target_data = target_data.copied()
	return result
