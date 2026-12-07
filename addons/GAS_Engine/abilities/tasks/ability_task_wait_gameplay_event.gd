## Wait for a gameplay event, matched the way every other listener matches.
##
## Tags are hierarchical in one direction: a task waiting on `Event.Damage` is
## woken by `Event.Damage.Critical`, and one waiting on the critical is not woken
## by the general case.
##
## That rule is asked of `GameplayEventRuntime`, never re-implemented here. A
## second copy would eventually disagree with the first, and the disagreement
## would surface as an ability that woke for the wrong event - or worse, one that
## quietly never woke at all.
##
## Three things it can be told, each of which was a loop somebody wrote by hand
## before: keep listening rather than end on the first match, match only the
## exact tag, and listen to somebody else's component. The last one uses
## a non-owning delivery subscription rather than the mutable public signal;
## the task's own runtime still owns its lifetime and local event delivery.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name AbilityTaskWaitGameplayEvent extends GameplayAbilityTask

## Emitted for every match. On a one-shot this fires once, immediately before
## the task succeeds.
signal event_received(event: GameplayEventData)

var event_tag: StringName = &""

## The event that ended the wait, kept so the ability can read what it carried
## rather than having to catch it separately. On a continuous task this is the
## most recent one; `event_received` carries each.
var matched_event: GameplayEventData = null

## Whether the first match ends the wait.
##
## False makes this a listener rather than a wait: it emits `event_received` for
## every match and stays until the ability ends or somebody cancels it. An
## ability that wants "every time I am hit, while I channel" had to wrap a
## one-shot in a loop before, and a loop is a thing that can be left running.
var only_trigger_once: bool = true

## Whether a child tag counts.
##
## The hierarchy is the default because it is what a listener usually means. An
## ability that must not hear `Event.Damage.Critical` while waiting on
## `Event.Damage` says so, and then the comparison is equality.
var only_match_exact: bool = false

## Whose events this listens to. Null means the ability's own component, which
## is the ordinary case and needs no connection at all.
var from_asc: AbilitySystemComponent = null
var _subscribed_events: GameplayEventRuntime = null
var _delivering_once: bool = false


static func create(
	ability: GameplayAbility,
	tag: StringName,
	only_trigger_once: bool = true,
	only_match_exact: bool = false,
	from_asc: AbilitySystemComponent = null
) -> AbilityTaskWaitGameplayEvent:
	var task: AbilityTaskWaitGameplayEvent = AbilityTaskWaitGameplayEvent.new()
	task.owner_ability = ability
	task.event_tag = tag
	task.only_trigger_once = only_trigger_once
	task.only_match_exact = only_match_exact
	task.from_asc = from_asc
	return task


## Subscribe only to a different component. Local tasks are routed by ownership.
func _on_start() -> void:
	if not _listens_elsewhere():
		return
	var source_events: GameplayEventRuntime = from_asc.events
	if source_events.register_external_task(self):
		_subscribed_events = source_events


## Release the actual subscription, even if from_asc changed or was freed.
func _on_finish() -> void:
	if _subscribed_events != null:
		_subscribed_events.unregister_external_task(self)
		_subscribed_events = null


func handle_gameplay_event(event: GameplayEventData) -> void:
	if event == null or is_finished() or _delivering_once:
		return
	if not _matches(event.event_tag):
		return
	var finishes: bool = only_trigger_once
	_delivering_once = finishes
	matched_event = event
	event_received.emit(event)
	if finishes:
		succeed()


func _matches(dispatched: StringName) -> bool:
	if only_match_exact:
		return dispatched == event_tag
	return GameplayEventRuntime.matches(dispatched, event_tag)


## Whether this task is listening to a component other than its own ability's.
func _listens_elsewhere() -> bool:
	if not is_instance_valid(from_asc):
		return false
	return not is_instance_valid(owner_ability) or from_asc != owner_ability.owner_asc
