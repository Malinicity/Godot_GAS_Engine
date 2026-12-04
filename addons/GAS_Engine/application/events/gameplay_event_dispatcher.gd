## Dispatch of gameplay events to the abilities listening for them.
##
## Matching is hierarchical in one direction only. A listener on `Event.Damage`
## receives `Event.Damage`, `Event.Damage.Critical` and
## `Event.Damage.Critical.Fire`. It does not receive `Event.Damages` or
## `Event.Damageable`, because the separator is part of the rule. A listener on
## `Event.Damage.Critical.Fire` does not receive the broader
## `Event.Damage.Critical`: a listener asks for a subtree, not for an ancestor.
##
## The payload is a typed GameplayEventData. Upstream passed `Variant`, so every
## listener decided for itself what the payload was and a wrong guess read as
## null instead of failing.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEventDispatcher extends RefCounted


## Deliver one event to every eligible listener.
##
## The eligible listeners are snapshotted before the first callback runs. A
## listener that grants or removes an ability while handling the event changes
## what the NEXT event sees, never what this one delivers: without the snapshot,
## an ability removed mid-dispatch could make the loop skip its neighbour, and
## one granted mid-dispatch could receive an event it was not present for.
static func dispatch(
	event: GameplayEventData, specs: Array[GameplayAbilitySpec], port: GameplayEventDispatchPort
) -> void:
	if event == null or event.event_tag == &"" or port == null or not port.is_available():
		return

	port.capture_missing_tags(event)

	var listeners: Array[GameplayAbilitySpec] = eligible_listeners(event.event_tag, specs)

	port.publish(event)

	for spec: GameplayAbilitySpec in listeners:
		if not port.is_available():
			break
		if not port.accepts(spec, event):
			continue
		port.activate(spec.handle, event)


## Every ON_GAMEPLAY_EVENT spec with a trigger covering this event, as a
## stable snapshot. MANUAL/ON_GRANTED/PASSIVE specs never listen this way,
## even if a scene happened to leave gameplay_event_triggers populated.
static func eligible_listeners(
	event_tag: StringName, specs: Array[GameplayAbilitySpec]
) -> Array[GameplayAbilitySpec]:
	var listeners: Array[GameplayAbilitySpec] = []
	for spec: GameplayAbilitySpec in specs:
		if spec == null or spec.definition == null:
			continue
		if spec.definition.activation_policy != GameplayAbility.ActivationPolicy.ON_GAMEPLAY_EVENT:
			continue
		if _any_trigger_matches(spec.definition.gameplay_event_triggers, event_tag):
			listeners.append(spec)
	return listeners


## A trigger's event_query is matched against a single-element tag set
## holding the event's own tag - the same GameplayTagQuery hierarchy rule
## the domain hierarchy implements for a bare tag, reused rather than
## reimplemented for a query.
static func _any_trigger_matches(
	triggers: Array[GameplayAbilityEventTrigger], event_tag: StringName
) -> bool:
	for trigger: GameplayAbilityEventTrigger in triggers:
		if trigger == null or trigger.event_query == null:
			continue
		# A trigger declared against a tag transition is not an event listener,
		# even when the tag it names would match an event's own tag. The two
		# sources ask different questions of the same query.
		if trigger.source != GameplayAbilityEventTrigger.Source.GAMEPLAY_EVENT:
			continue
		if trigger.event_query.matches_tags([event_tag]):
			return true
	return false
