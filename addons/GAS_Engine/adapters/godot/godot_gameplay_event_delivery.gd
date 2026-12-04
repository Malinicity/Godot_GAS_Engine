## Godot adapter for event snapshot, publication and activation.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotGameplayEventDelivery extends GameplayEventDispatchPort

var _owner: AbilitySystemComponent = null


func bind(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner)


## Freeze what the two parties had on them, at the one moment that answers it.
##
## Taken here rather than in each listener for the reason the fields exist:
## every listener recomputing them would be several answers to one question,
## each about whenever that listener happened to run. A sender that filled
## them in itself is left alone - it knew something this does not.
func capture_missing_tags(event: GameplayEventData) -> void:
	if event.instigator_tags.is_empty():
		event.instigator_tags = _tags_of(event.instigator)
	if event.target_tags.is_empty():
		event.target_tags = _tags_of(event.target)


## What a node's ability system currently holds, or nothing at all.
##
## Nothing at all stays empty: an absence is not a tag that matches nothing,
## and a query asked about the two gets different answers.
static func _tags_of(node: Node) -> Array[StringName]:
	if node == null or not is_instance_valid(node):
		return [] as Array[StringName]
	var asc: AbilitySystemComponent = AbilitySystemLocator.find_for_node(node)
	if asc == null:
		return [] as Array[StringName]
	return asc.tags.active_tags()


## Whether the ability behind this spec wants the event right now.
##
## Asked of the running instance when there is one and of nothing otherwise:
## a spec with no instance yet has no state to answer from, and instantiating
## one to ask would be starting the ability to find out whether to start it.
func accepts(spec: GameplayAbilitySpec, event: GameplayEventData) -> bool:
	var instance: GameplayAbility = spec.per_actor_instance
	if instance == null or not is_instance_valid(instance):
		return true
	return instance.should_respond_to_event(event)


func publish(event: GameplayEventData) -> void:
	if is_available():
		_owner.gameplay_event_received.emit(event)


func activate(handle: GameplayAbilityHandle, event: GameplayEventData) -> void:
	if is_available():
		_owner.ability_runtime.try_activate_from_event(handle, event)
