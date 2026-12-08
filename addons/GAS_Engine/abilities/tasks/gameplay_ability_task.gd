## One awaitable step inside an ability: a wait, a listen, a request for targets.
##
## An ability used to suspend on whatever was convenient - a bare `await`, a
## Timer it created and forgot, a signal it never disconnected. Nothing owned
## those waits, so ending an ability early left them running and a cancelled
## cast could still resume minutes later into an ability that no longer existed.
##
## A task is that wait with an owner and an ending. It finishes exactly once,
## and it finishes on cancellation too: `await task.finished` that only fired on
## success would hang forever the moment anything went wrong, which is precisely
## when the caller most needs to be woken up.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityTask extends RefCounted


## Where the task is in its one-way trip. Nothing returns to CREATED or RUNNING.
enum State {
	CREATED,
	RUNNING,
	SUCCEEDED,
	CANCELLED,
}


## Why a task ended, when it did not end by succeeding.
##
## Closed and specific: a UI that greys out a cast bar wants to know whether the
## player interrupted it or the ASC was torn down, and a string would make that
## a parsing problem.
enum CancelReason {
	NONE,
	ABILITY_ENDED,
	ABILITY_ABORTED,
	ABILITY_REMOVED,
	ASC_CLEANUP,
	CANCEL_TAG,
	MANUAL,
}


## Emitted exactly once, on success and on cancellation alike.
signal finished(task: GameplayAbilityTask, succeeded: bool, reason: GameplayAbilityTask.CancelReason)

## The ability this task belongs to. Cancellation is addressed by ability, so a
## task without one cannot be reached and is refused at registration.
var _owner_ability: GameplayAbility = null
var _prepared_activation: int = 0
var _prepared_scoped: bool = false
var owner_ability: GameplayAbility:
	get:
		return _owner_ability
	set(value):
		if state != State.CREATED or _owner_ability != null:
			return
		_owner_ability = value
		# A manually marked active legacy ability has no issued execution identity.
		_prepared_scoped = is_instance_valid(value) and value.is_active and value.activation_id > 0
		_prepared_activation = value.activation_id if _prepared_scoped else 0

## What this task is called, when anything needs to name it later.
##
## Empty for most tasks, because most are held by the ability that made them and
## need no name. A name is for the ones something else has to reach - a state an
## animation ends, a wait a UI cancels - and it is not unique: ending a name ends
## every task carrying it, which is what "stop channelling" means when three
## tasks are the channel.
var instance_name: StringName = &""

var _task_state: GameplayAbilityTask.State = State.CREATED
var state: GameplayAbilityTask.State:
	get:
		return _task_state
	set(_value):
		pass
var _task_cancel_reason: GameplayAbilityTask.CancelReason = CancelReason.NONE
var cancel_reason: GameplayAbilityTask.CancelReason:
	get:
		return _task_cancel_reason
	set(_value):
		pass
var _terminal: TerminalResult = null
var _activation: int = 0
var _scoped: bool = false
var _group_owner: WeakRef = null


## Immutable observation of the task's one terminal transition. It never
## retains an ability Node or confuses result consumption with execution.
class TerminalResult extends RefCounted:
	var _state: GameplayAbilityTask.State
	var _reason: GameplayAbilityTask.CancelReason
	var _activation_id: int

	func _init(outcome: GameplayAbilityTask.State, reason: GameplayAbilityTask.CancelReason, identity: int) -> void:
		_state = outcome
		_reason = reason
		_activation_id = identity

	func status() -> GameplayAbilityTask.State:
		return _state

	func reason() -> GameplayAbilityTask.CancelReason:
		return _reason

	func activation_id() -> int:
		return _activation_id


func terminal_result() -> TerminalResult:
	return _terminal


func can_start_for_owner() -> bool:
	return is_instance_valid(owner_ability) and not owner_ability.is_ending_activation() and (
		not _prepared_scoped or owner_ability.is_activation_current(_prepared_activation)
	)


func belongs_to_current_activation() -> bool:
	return is_instance_valid(owner_ability) and (
		not _scoped or owner_ability.is_activation_current(_activation)
	)


## A running task may have only one group with cancellation authority.
func _has_group_owner() -> bool:
	return _group_owner != null and _group_owner.get_ref() != null


func _claim_group(group: GameplayAbilityTask) -> bool:
	if group == null or group == self or _has_group_owner():
		return false
	_group_owner = weakref(group)
	return true


func _release_group(group: GameplayAbilityTask) -> void:
	if _group_owner != null and _group_owner.get_ref() == group:
		_group_owner = null


## What this task is actually waiting for - a tag, an attribute, a handle -
## for the runtime debugger alone. The default, empty, costs nothing and
## every task written before this existed still works; override it in a
## subclass that has something worth naming.
func debug_description() -> String:
	return ""


#region Lifecycle
## Begin waiting. Only a CREATED task starts, and starting only moves it to
## RUNNING - it never reports a result.
func start() -> void:
	if state != State.CREATED:
		return
	if _prepared_scoped and not can_start_for_owner():
		cancel(CancelReason.ABILITY_ENDED)
		return
	_scoped = is_instance_valid(owner_ability) and owner_ability.is_active and owner_ability.activation_id > 0
	_activation = owner_ability.activation_id if _scoped else 0
	_task_state = State.RUNNING
	_on_start()


## End successfully. Only a RUNNING task can succeed: a cancelled task that
## later got what it was waiting for must not report success anyway.
func succeed() -> void:
	if state != State.RUNNING or _terminal != null:
		return
	if _scoped and not belongs_to_current_activation():
		cancel(CancelReason.ABILITY_ENDED)
		return
	_task_state = State.SUCCEEDED
	_terminal = TerminalResult.new(state, CancelReason.NONE, _activation)
	_on_finish()
	finished.emit(self, true, CancelReason.NONE)


## End without success. Legal from CREATED as well as RUNNING, because an ASC
## torn down between registration and start still has to release the task.
func cancel(reason: GameplayAbilityTask.CancelReason) -> void:
	if _terminal != null or (state != State.CREATED and state != State.RUNNING):
		return
	_task_state = State.CANCELLED
	_task_cancel_reason = reason if reason != CancelReason.NONE else CancelReason.MANUAL
	_terminal = TerminalResult.new(state, cancel_reason, _activation if _scoped else _prepared_activation)
	_on_finish()
	finished.emit(self, false, _terminal.reason())


func is_finished() -> bool:
	return _terminal != null or state == State.SUCCEEDED or state == State.CANCELLED


## Wait for this task to end, whether or not it already has.
##
## `await task.finished` is the obvious spelling and it has a trap. A task can
## end inside `start()` - a threshold already crossed, an animation the player
## does not have - and `AbilityTaskRuntime.register()` starts it before the
## caller is handed the reference back. Awaiting a signal that has already
## fired waits for the next one, and a task fires exactly once, so the ability
## stops there and never resumes.
##
## This is the same wait without the trap, and it keeps the promise this class
## opens with: a caller is woken up however the task ended, including when it
## ended before the caller could ask.
func completed() -> bool:
	if not is_finished():
		await finished
	return succeeded_for_activation()


## Also reject a successful result whose activation ended before consumption.
func succeeded_for_activation() -> bool:
	return _terminal != null and _terminal.status() == State.SUCCEEDED and (not _scoped or belongs_to_current_activation())
#endregion


#region Subclass hooks
## Override to begin whatever this task waits on.
##
## Finishing from here is allowed but is the awkward case: the runtime registers
## and connects before it starts a task, so the ending is not lost - but the
## caller does not hold the task yet, so `await task.finished` would wait for an
## emission that has already happened. Four tasks in this library can end
## during `start()` - a threshold already crossed, a tag query already at the
## result it was told to wait for, an animation the player does not have, a
## repeat interval that can never come round - which is why `completed()`
## exists and why callers should use it.
func _on_start() -> void:
	pass


## Override to release whatever `_on_start` acquired: a connected signal, a
## timer, a listener.
##
## Runs exactly once, on success and on cancellation alike. Putting the release
## here rather than in each ending is what stops a cancelled task from leaving a
## connection behind that fires into an ability that has already closed.
func _on_finish() -> void:
	pass
#endregion


#region Delivery
## The base handlers do nothing. A task hears only what it overrides, so a delay
## is not woken by an unrelated keypress.
func advance_time(_delta: float) -> void:
	pass


func handle_input_pressed(_input_id: int) -> void:
	pass


func handle_input_released(_input_id: int) -> void:
	pass


## The same two moments, for an input named by its InputMap action.
func handle_input_action_pressed(_action: StringName) -> void:
	pass


func handle_input_action_released(_action: StringName) -> void:
	pass


func handle_gameplay_event(_event: GameplayEventData) -> void:
	pass


## The generic confirm, which is not a key. A task that waits on a slot hears
## it through handle_input_pressed instead; both doors exist because the two
## are different questions and an ability may care about either.
func handle_confirm() -> void:
	pass


## And the generic cancel.
func handle_cancel() -> void:
	pass


func handle_target_data(_data: GameplayAbilityTargetData) -> void:
	pass
#endregion
