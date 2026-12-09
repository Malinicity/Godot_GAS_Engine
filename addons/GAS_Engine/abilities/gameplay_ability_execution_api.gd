## Activation identity, scope, execution ownership and terminal publication.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayAbilityExecutionApi extends GameplayAbilityCommitApi

#region Execution
## Legacy blocking activation. Never consume the result of a replacement run.
func try_activate(context: GameplayEffectContext = null) -> bool:
	if is_active or owner_asc == null or is_lifecycle_busy():
		return false
	if not owner_asc.can_activate_ability(self as GameplayAbility, true):
		return false
	var captured: GameplayEffectContext = context.copied_for_activation() if context != null else null
	if (context != null and captured == null) or not is_instance_valid(owner_asc) or not owner_asc.can_accept_gameplay() or is_active or is_lifecycle_busy():
		return false
	var ledger: GameplayIngressLedger = owner_asc.command_queue.ingress
	var span: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.ACTIVATE)
	var previous: int = activation_id
	_prepare_runtime_activation(captured, GameplayAbilityActivationContext.from_effect_context(captured))
	if activation_id == previous:
		ledger.finish(span, false)
		return false
	var scope: GameplayAbilityActivationScope = _scope
	var started: int = activation_id
	_execute_runtime_activation()
	ledger.finish(span, true, started)
	if scope == null:
		return false
	return await scope.completed()


func is_lifecycle_busy() -> bool:
	return _starting or _ending or _committing


func is_ending_activation() -> bool:
	return _ending


func is_activation_current(expected: int) -> bool:
	return is_active and not _ending and activation_id == expected and (_scope == null or _scope.is_open())


## Legacy manually-active instances get a local scope; granted activations
## are stamped by the canonical coordinator.
func activation_scope() -> GameplayAbilityActivationScope:
	if is_active and not _ending and (_scope == null or _scope.identity() != activation_id or not _scope.is_open()):
		_scope = GameplayAbilityActivationScope.new(self as GameplayAbility, activation_id, null)
	return _scope


## Stamp identity and context before any tag or activation callback.
func _prepare_runtime_activation(
	context: GameplayEffectContext, activation: GameplayAbilityActivationContext = null
) -> void:
	if is_active or is_lifecycle_busy() or owner_asc == null:
		return
	_starting = true
	var caster: AbilitySystemComponent = owner_asc
	var grant: GameplayAbilitySpec = current_spec
	var reading: GameplayEffectContext = context.copied_for_activation() if context != null else null
	if (context != null and reading == null) or not is_instance_valid(caster) or owner_asc != caster or not caster.can_accept_gameplay() or current_spec != grant or (grant != null and (grant.pending_remove or caster.get_ability_spec(grant.handle) != grant)):
		_starting = false
		return
	activation_id = caster.ability_runtime.lifecycle.next_activation_id()
	# Legacy mutable execution view is separate from the canonical snapshot.
	current_context = reading
	_scope = GameplayAbilityActivationScope.new(self as GameplayAbility, activation_id, activation)
	_cancelability_override = -1
	is_active = true
	if current_spec != null:
		current_spec.active_count += 1
		if current_spec.active_count == 1:
			_set_activation_owned_tags(true)
		if is_active and is_instance_valid(owner_asc):
			owner_asc.ability_runtime.request_passive_reevaluation()
	if is_active:
		_cancel_conflicting_abilities()
	_starting = false


func _execute_runtime_activation() -> void:
	if not is_active or _execution != null:
		return
	var execution: AbilityLifecycleRuntime.ActivationExecution = AbilityLifecycleRuntime.ActivationExecution.new()
	execution.configure(self as GameplayAbility, activation_id)
	_execution = execution
	add_child(execution, false, Node.INTERNAL_MODE_BACK)
	execution.execute()


func _begin_runtime_activation(context: GameplayEffectContext) -> void:
	if is_active or is_lifecycle_busy() or owner_asc == null:
		return
	var captured: GameplayEffectContext = context.copied_for_activation() if context != null else null
	if context != null and captured == null:
		return
	var previous: int = activation_id
	_prepare_runtime_activation(captured, GameplayAbilityActivationContext.from_effect_context(captured))
	if activation_id != previous:
		_execute_runtime_activation()


## Whether returning from `_activate_ability()` ends this ability.
##
## Read off the frozen definition once granted, and off the export before that.
## The grant is what every other decision is made from, and an ability whose own
## field said one thing while its definition said another would end at a
## different moment depending on which one was asked.
func _ends_when_activation_returns() -> bool:
	if current_spec != null and current_spec.definition != null:
		return current_spec.definition.auto_end_on_activate_return
	return auto_end_on_activate_return


## Only the current execution owner may publish completion.
func _finish_runtime_activation(execution: AbilityLifecycleRuntime.ActivationExecution, started: int, outcome: Variant) -> void:
	if _execution != execution or not is_activation_current(started):
		return
	_execution = null
	var success: bool = outcome is bool and outcome
	if _ends_when_activation_returns():
		end_ability(not success)

## Override this. The default succeeds immediately.
func _activate_ability() -> bool:
	return true


## Interrupt mid-cast.
func abort_ability(
	reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ABORTED
) -> void:
	if is_active:
		end_ability(true, reason)


## Stays granted: ending is not un-granting. `is_active` clears first, since
## cancelling a task can resume a coroutine that would otherwise double-emit.
## Wait until this ability is done, and return at once if it already is.
##
## `try_activate()` returns when activation BEGINS, so an ability that refuses -
## or has nothing to do - has already ended by the time a caller sees the
## result, and awaiting `ability_ended` then waits for what will not fire
## again. The counterpart of `GameplayAbilityTask.completed()`.
func completed() -> void:
	var scope: GameplayAbilityActivationScope = activation_scope()
	if is_active and scope != null:
		await scope.completed()


func end_ability(
	was_cancelled: bool = false,
	reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ENDED
) -> void:
	if not is_active or _ending:
		return
	var scope: GameplayAbilityActivationScope = activation_scope()
	var ledger: GameplayIngressLedger = owner_asc.command_queue.ingress if is_instance_valid(owner_asc) else null
	var span: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.END, activation_id, scope.cause_id() if scope != null else 0) if ledger != null else null
	_ending = true
	is_active = false
	if is_instance_valid(_execution):
		_execution.retire()
	_execution = null
	_committed = false
	if scope != null:
		scope.retire(owner_asc)
	if current_spec != null:
		current_spec.active_count = maxi(current_spec.active_count - 1, 0)
		if current_spec.active_count == 0:
			_set_activation_owned_tags(false)
	if owner_asc != null:
		owner_asc.cancel_ability_tasks(self as GameplayAbility, reason)
		if current_spec != null and is_instance_valid(owner_asc):
			GodotAbilityActivationPublication.ended(owner_asc, current_spec.handle, self as GameplayAbility, was_cancelled, reason)
	current_context = null
	ability_ended.emit(was_cancelled)
	if scope != null:
		scope.finish(not was_cancelled, reason)
	_ending = false
	if is_instance_valid(owner_asc):
		owner_asc.ability_runtime.request_passive_reevaluation()
	if ledger != null:
		ledger.finish(span, true)


## See AbilityTagSemanticsRuntime.set_activation_owned_tags.
func _set_activation_owned_tags(grant: bool) -> void:
	if owner_asc == null:
		return
	owner_asc.ability_runtime.tag_semantics.set_activation_owned_tags(current_spec, grant)


## See AbilityTagSemanticsRuntime.cancel_conflicting_abilities.
func _cancel_conflicting_abilities() -> void:
	if owner_asc == null:
		return
	owner_asc.ability_runtime.tag_semantics.cancel_conflicting_abilities(current_spec)
#endregion
