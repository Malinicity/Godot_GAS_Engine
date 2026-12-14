## Every ability task currently running on one ASC, and the only thing that ends
## them.
##
## Tasks are owned here rather than by the abilities that create them. An
## ability that kept its own list would still be holding it while being freed,
## and the tasks would outlive the owner they report to. One registry means
## there is a single answer to "what is still running", which is also what makes
## `active_count() == 0` a checkable claim after teardown.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name AbilityTaskRuntime extends RefCounted

var ownership: GameplayAbilityInstancingPort = null
var ingress: GameplayIngressLedger = null
var _generation: int = 0
var _advancing: bool = false

## Ordered primary membership and per-owner buckets share the registration
## identity. Capture the instance id before callbacks; cleanup can still
## remove a finished task even if the owner Node was already freed.
var _tasks: Dictionary[GameplayAbilityTask, int] = {}
var _by_owner: Dictionary[int, Dictionary] = {}
var _cancelling_all: bool = false
var _cancelling_abilities: Array[GameplayAbility] = []


#region Registry
## Take ownership of a task and start it. Returns the task, or null if refused.
##
## The order matters: the task is listed and connected *before* it is started,
## so a task that finishes immediately is still removed by its own callback. The
## reverse order would leave it in the list forever, because the finish would
## have happened before anyone was listening.
func register(task: GameplayAbilityTask) -> GameplayAbilityTask:
	if task == null or task.state != GameplayAbilityTask.State.CREATED or _tasks.has(task):
		return null
	if not is_instance_valid(task.owner_ability):
		push_error("GAS_Engine: an ability task must name the ability that owns it.")
		return null
	if ownership == null or not ownership.owns_instance(task.owner_ability):
		push_error("GAS_Engine: an ability task cannot run on an ASC that does not own its ability.")
		return null

	if _cancelling_all or _cancelling_abilities.has(task.owner_ability) or not task.can_start_for_owner():
		return null
	var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.TASK, task.owner_ability.activation_id) if ingress != null else null
	var owner_id: int = task.owner_ability.get_instance_id()
	_tasks[task] = owner_id
	var bucket: Dictionary = _by_owner.get(owner_id, {})
	bucket[task] = true
	_by_owner[owner_id] = bucket
	task.finished.connect(_on_task_finished)
	task.start()
	if ingress != null:
		ingress.finish(span, true)
	return task


func active_count() -> int:
	return _tasks.size()


## Every task currently running, as a copy - for the runtime debugger, the
## same reason active_effects()/specs() are copies elsewhere.
func active_tasks() -> Array[GameplayAbilityTask]:
	var result: Array[GameplayAbilityTask] = []
	result.assign(_tasks.keys())
	return result


func _tasks_for(ability: GameplayAbility) -> Array[GameplayAbilityTask]:
	var result: Array[GameplayAbilityTask] = []
	if is_instance_valid(ability):
		var bucket: Dictionary = _by_owner.get(ability.get_instance_id(), {})
		result.assign(bucket.keys())
	return result


## Drop a finished task once, and stop listening to it.
func _on_task_finished(
	task: GameplayAbilityTask, _succeeded: bool, _reason: GameplayAbilityTask.CancelReason
) -> void:
	if _tasks.has(task):
		var owner_id: int = _tasks[task]
		_tasks.erase(task)
		var bucket: Dictionary = _by_owner[owner_id]
		bucket.erase(task)
		if bucket.is_empty():
			_by_owner.erase(owner_id)
	if task.finished.is_connected(_on_task_finished):
		task.finished.disconnect(_on_task_finished)
#endregion


#region Dispatch
## Hand one message to every task that can still receive it.
##
## Every delivery goes through here so the two rules that make dispatch safe are
## stated once. A snapshot, because a task that finishes mid-dispatch mutates
## `_tasks` and iterating the live array would skip its neighbour. A re-checked
## `is_finished`, because a task ended by an earlier neighbour in this same
## dispatch must not also be delivered to.
func _dispatch(deliver: Callable, only_for: GameplayAbility = null) -> void:
	var generation: int = _generation
	var candidates: Array[GameplayAbilityTask] = active_tasks() if only_for == null else _tasks_for(only_for)
	for task: GameplayAbilityTask in candidates:
		if generation != _generation:
			break
		if task.is_finished():
			continue
		if only_for != null and task.owner_ability != only_for:
			continue
		if not task.belongs_to_current_activation():
			task.cancel(GameplayAbilityTask.CancelReason.ABILITY_ENDED)
			continue
		deliver.call(task)


func cancel_for_ability(
	ability: GameplayAbility, reason: GameplayAbilityTask.CancelReason
) -> void:
	if ability == null or _cancelling_abilities.has(ability):
		return
	_cancelling_abilities.append(ability)
	for task: GameplayAbilityTask in _tasks_for(ability):
		if task.owner_ability == ability and not task.is_finished():
			task.cancel(reason)
	_cancelling_abilities.erase(ability)


func cancel_all(reason: GameplayAbilityTask.CancelReason) -> void:
	if _cancelling_all:
		return
	_cancelling_all = true
	_generation += 1
	for task: GameplayAbilityTask in active_tasks():
		if not task.is_finished():
			task.cancel(reason)
	_cancelling_all = false


func advance_time(delta: float) -> void:
	if _advancing or not is_finite(delta) or delta < 0.0:
		return
	_advancing = true
	_dispatch(func(task: GameplayAbilityTask) -> void: task.advance_time(delta))
	_advancing = false


func input_pressed(input_id: int) -> void:
	_dispatch(func(task: GameplayAbilityTask) -> void: task.handle_input_pressed(input_id))


func input_released(input_id: int) -> void:
	_dispatch(func(task: GameplayAbilityTask) -> void: task.handle_input_released(input_id))


## Remote input reaches tasks owned by the authorized grant only.
func input_for_spec(spec: GameplayAbilitySpec, pressed: bool) -> void:
	if spec == null:
		return
	_dispatch(func(task: GameplayAbilityTask) -> void:
		if not is_instance_valid(task.owner_ability):
			return
		if task.owner_ability.current_spec != spec:
			return
		if pressed:
			task.handle_input_pressed(spec.input_id)
		else:
			task.handle_input_released(spec.input_id)
	)


func input_action_pressed(action: StringName) -> void:
	_dispatch(func(task: GameplayAbilityTask) -> void: task.handle_input_action_pressed(action))


func input_action_released(action: StringName) -> void:
	_dispatch(func(task: GameplayAbilityTask) -> void: task.handle_input_action_released(action))


## Somebody said yes, without naming a slot.
##
## Its own door rather than an input id, because the generic confirm is not a
## key: it is whatever the game decided means yes, and a task waiting for it
## should not have to know which key that was today.
func input_confirm() -> void:
	_dispatch(func(task: GameplayAbilityTask) -> void: task.handle_confirm())


## And somebody said no.
##
## `deaf` is the instances that do not hear this one - empty for a local no,
## and for one that arrived over a wire the abilities whose grant reserves
## termination to the authority. A list rather than a flag, because deciding
## that is reading a network policy and this runtime has no business doing
## it: it is told who, not asked why.
func input_cancel(deaf: Array[GameplayAbility] = []) -> void:
	_dispatch(func(task: GameplayAbilityTask) -> void:
		if deaf.has(task.owner_ability):
			return
		task.handle_cancel()
	)


func gameplay_event(event: GameplayEventData) -> void:
	if event == null:
		return
	_dispatch(func(task: GameplayAbilityTask) -> void:
		var reading: GameplayEventData = event.copied()
		if reading != null and not task.is_finished() and task.belongs_to_current_activation():
			task.handle_gameplay_event(reading)
	)


## Target data is addressed to one ability: a second ability waiting for targets
## must not be answered by a request it never made.
func target_data(ability: GameplayAbility, data: GameplayAbilityTargetData) -> void:
	if data == null or not is_instance_valid(ability):
		return
	# Legacy pre-activation synchronous handover retains its object contract.
	# Real executions take independent readings from one captured baseline.
	var identity: int = ability.activation_id
	var scoped: bool = identity > 0 and ability.is_active
	var baseline: GameplayAbilityTargetData = data.copied() if scoped else data
	if baseline == null:
		return
	_dispatch(func(task: GameplayAbilityTask) -> void:
		if scoped and (not is_instance_valid(ability) or not ability.is_activation_current(identity)):
			return
		var captured: GameplayAbilityTargetData = baseline.copied() if scoped else baseline
		if captured != null and not task.is_finished() and task.belongs_to_current_activation():
			if not scoped or (is_instance_valid(ability) and ability.is_activation_current(identity)):
				task.handle_target_data(captured)
	, ability)
#endregion
