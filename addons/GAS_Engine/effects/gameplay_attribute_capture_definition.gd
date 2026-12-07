## What attribute an execution calculation needs, from whom, when it is read,
## and whether it is frozen or re-read live.
##
## Authored on the execution calculation that needs it - a Resource, not a
## Dictionary, so a typo in an attribute name is still a real property with
## autocomplete rather than a string a consumer might misspell differently.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAttributeCaptureDefinition extends Resource

var _definition_frozen: bool = false

## Whose attribute this reads: the instigator of the effect, or whoever it is
## being applied to.
enum Actor {
	SOURCE,
	TARGET,
}

## Which of an attribute's two numbers this reads.
enum Value {
	BASE,
	CURRENT,
}

## When the value is fixed. SNAPSHOT freezes it once, at the time this
## definition's actor/value pair says to. LIVE never stores an authority of
## its own - every read resolves fresh from the ASC at the moment it is asked.
enum Policy {
	SNAPSHOT,
	LIVE,
}

@export var actor: GameplayAttributeCaptureDefinition.Actor = Actor.SOURCE:
	set(next):
		if not _definition_frozen:
			actor = next
## Which attribute is captured, said so it cannot mean two of them.
@export var attribute: GameplayAttributeRef = null:
	set(next):
		if not _definition_frozen:
			attribute = next

## The bare name, read only when `attribute` names nothing.
@export var attribute_name: StringName = &"":
	set(next):
		if not _definition_frozen:
			attribute_name = next
@export var value: GameplayAttributeCaptureDefinition.Value = Value.CURRENT:
	set(next):
		if not _definition_frozen:
			value = next
@export var policy: GameplayAttributeCaptureDefinition.Policy = Policy.SNAPSHOT:
	set(next):
		if not _definition_frozen:
			policy = next


## The attribute this reads, whichever way it was authored.
func resolved_attribute_name() -> StringName:
	return GameplayAttributeRef.name_of(attribute, attribute_name)


## The same, as a reference: the shape a read is answered by, so a capture that
## names its set reads that set's attribute and not the first one declaring it.
func attribute_ref() -> GameplayAttributeRef:
	return GameplayAttributeRef.resolved(attribute, attribute_name)

## Native extension subclasses preserve their identity and behaviour.
## Built-in readings detach scalar fields and their attribute reference.
func detached_reading() -> GameplayAttributeCaptureDefinition:
	var script: Script = get_script() as Script
	if _definition_frozen or script == null or script.get_global_name() != &"GameplayAttributeCaptureDefinition":
		return self
	var reading: GameplayAttributeCaptureDefinition = GameplayAttributeCaptureDefinition.new()
	reading.actor = actor
	reading.attribute_name = attribute_name
	reading.value = value
	reading.policy = policy
	if attribute != null:
		reading.attribute = attribute.duplicate(false) as GameplayAttributeRef
		reading.attribute.freeze_definition()
	reading._definition_frozen = true
	return reading
