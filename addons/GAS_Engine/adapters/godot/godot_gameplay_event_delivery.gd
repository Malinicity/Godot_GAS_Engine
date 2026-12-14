## Godot adapter for event snapshot, publication and activation.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotGameplayEventDelivery extends RefCounted

var _owner: AbilitySystemComponent = null
## Non-owning subscriptions: the task's own runtime retains cancellation ownership.
var _external_tasks: Dictionary[int, WeakRef] = {}


func bind(owner: AbilitySystemComponent) -> void:
	if _owner != owner:
		_external_tasks.clear()
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner) and _owner.can_accept_gameplay()


func generation() -> int:
	return _owner.ability_runtime.generation() if is_available() else -1


## Freeze what the two parties had on them, at the one moment that answers it.
##
## Taken here rather than in each listener for the reason the fields exist:
## every listener recomputing them would be several answers to one question,
## each about whenever that listener happened to run. A sender that filled
## them in itself is left alone - it knew something this does not.
func capture_missing_tags(event: GameplayEventData) -> void:
	if not event.instigator_tags_captured:
		if event.instigator_tags.is_empty():
			var instigator: Node = event.instigator if is_instance_valid(event.instigator) else null
			event.instigator_tags = _tags_of(instigator)
		event.instigator_tags_captured = true
	if not event.target_tags_captured:
		if event.target_tags.is_empty():
			var target: Node = event.target if is_instance_valid(event.target) else null
			event.target_tags = _tags_of(target)
		event.target_tags_captured = true


## What a node's ability system currently holds, or nothing at all.
##
## Nothing at all stays empty: an absence is not a tag that matches nothing,
## and a query asked about the two gets different answers.
static func _tags_of(node: Node) -> Array[StringName]:
	var found: Array[StringName] = []
	if is_instance_valid(node):
		var asc: AbilitySystemComponent = AbilitySystemLocator.find_for_node(node)
		if is_instance_valid(asc) and not asc._disposed:
			found.assign(asc.tags.active_tags())
	return found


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


## Local tasks run before selecting the event-triggered grants, as before.
func deliver_waiting_tasks(event: GameplayEventData) -> Array[GameplayAbilitySpec]:
	if not is_available():
		return []
	var epoch: int = generation()
	_owner.ability_runtime.tasks.gameplay_event(event)
	if not is_available() or generation() != epoch:
		return []
	return _owner.ability_runtime.specs()


func register_external_task(task: GameplayAbilityTask) -> bool:
	if not is_available() or not is_instance_valid(task) or task.is_finished():
		return false
	if not is_instance_valid(task.owner_ability) or task.owner_ability.owner_asc == _owner:
		return false
	if not has_external_task(task):
		_external_tasks[task.get_instance_id()] = weakref(task)
	return true


func has_external_task(task: GameplayAbilityTask) -> bool:
	if not is_instance_valid(task):
		return false
	var entry: WeakRef = _external_tasks.get(task.get_instance_id())
	return entry != null and entry.get_ref() == task


func unregister_external_task(task: GameplayAbilityTask) -> void:
	if has_external_task(task):
		_external_tasks.erase(task.get_instance_id())


## Snapshot subscriptions and re-check membership after copying: another
## waiter or a custom payload may end a task during delivery.
func _publish_external_tasks(event: GameplayEventData) -> void:
	var subscriptions: Dictionary[int, WeakRef] = _external_tasks.duplicate()
	var epoch: int = generation()
	for identity: int in subscriptions:
		if not is_available() or generation() != epoch:
			break
		var entry: WeakRef = subscriptions[identity]
		if _external_tasks.get(identity) != entry:
			continue
		var reference: Object = entry.get_ref()
		var task: GameplayAbilityTask = reference as GameplayAbilityTask
		if task == null or task.is_finished() or not task.belongs_to_current_activation():
			_external_tasks.erase(identity)
			continue
		var reading: GameplayEventData = event.copied()
		if (
			reading != null and is_available() and generation() == epoch
			and _external_tasks.get(identity) == entry and not task.is_finished() and task.belongs_to_current_activation()
		):
			task.handle_gameplay_event(reading)


## The public Godot signal broadcasts once, with a separate mutable copy.
func publish(event: GameplayEventData) -> void:
	if not is_available():
		return
	var epoch: int = generation()
	_publish_external_tasks(event)
	if not is_available() or generation() != epoch:
		return
	var reading: GameplayEventData = event.copied()
	if reading != null and is_available() and generation() == epoch:
		_owner.gameplay_event_received.emit(reading)


func activate(handle: GameplayAbilityHandle, event: GameplayEventData) -> void:
	if is_available():
		_owner.ability_runtime.try_activate_from_event(handle, event)


## A session is never stored on the shared delivery adapter, so nested events
## cannot overwrite the first event's candidates or native payload.
class DispatchSession extends GameplayEventDispatchPort:
	var delivery: GodotGameplayEventDelivery = null
	var event: GameplayEventData = null
	var specs: Array[GameplayAbilitySpec] = []
	var include_owner_tasks: bool = false
	var _selected: Dictionary[GameplayAbilityHandle, GameplayAbilitySpec] = {}
	var _reading: GameplayEventData = null
	var generation: int = -1

	func is_available() -> bool:
		return delivery != null and delivery.is_available() and delivery.generation() == generation

	func event_tag() -> StringName:
		return event.event_tag if event != null else &""

	func admit() -> bool:
		delivery.capture_missing_tags(event)
		_reading = event.copied()
		return _reading != null and is_available()

	func deliver_waiting_tasks() -> void:
		if include_owner_tasks:
			specs = delivery.deliver_waiting_tasks(_reading)

	func listeners() -> Array[GameplayAbilityHandle]:
		var found: Array[GameplayAbilityHandle] = []
		_selected.clear()
		if _reading == null:
			return found
		for spec: GameplayAbilitySpec in GodotGameplayEventDelivery.eligible_listeners(_reading.event_tag, specs):
			if spec.handle == null:
				continue
			var handle: GameplayAbilityHandle = GameplayAbilityHandle.new()
			handle.owner_instance_id = spec.handle.owner_instance_id
			handle.id = spec.handle.id
			_selected[handle] = spec
			found.append(handle)
		return found

	func publish() -> void:
		delivery.publish(_reading)

	func accepts(handle: GameplayAbilityHandle) -> bool:
		var spec: GameplayAbilitySpec = _selected.get(handle)
		var candidate: GameplayEventData = _reading.copied() if _reading != null else null
		return spec != null and candidate != null and is_available() and delivery.accepts(spec, candidate)

	func activate(handle: GameplayAbilityHandle) -> void:
		delivery.activate(handle, _reading)


func open_dispatch(
	event: GameplayEventData, specs: Array[GameplayAbilitySpec], include_owner_tasks: bool = false
) -> GameplayEventDispatchPort:
	var session: DispatchSession = DispatchSession.new()
	session.delivery = self
	session.generation = generation()
	session.event = event
	session.specs.assign(specs)
	session.include_owner_tasks = include_owner_tasks
	return session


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
