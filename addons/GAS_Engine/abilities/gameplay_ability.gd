## One granted ability: activation rules, cost/cooldown, and the logic a
## subclass overrides. Event payload is typed, unlike upstream's Variant.
##
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0

@icon("res://addons/GAS_Engine/icons/gas_engine_asc.svg")
class_name GameplayAbility extends GameplayAbilityExecutionApi

#region Helpers
## Play a cue on the owning entity.
func execute_cue(tag: StringName) -> void:
	if owner_asc == null:
		return
	var params: GameplayCueParams = GameplayCueParams.new()
	params.cue_tag = tag
	params.instigator = owner_asc.get_effect_target()
	params.target = owner_asc.get_effect_target()
	owner_asc.execute_cue(params)


## Start a cue that runs until this ability stops it, or until the ability
## ends.
##
## The difference from `execute_cue` is the whole of it: a one-shot cue is
## over when it is over, and this one is not - a channel's beam, an aura
## while a stance is held. Which means it can be left behind, and the reason
## an ability's persistent cues are its own ledger is that it must not be.
##
## The handle comes back, so an ability that wants to stop one early can.
## Ignoring it is the ordinary case: everything still running is stopped when
## the ability ends, however it ends.
func activate_persistent_cue(
	tag: StringName, params: GameplayCueParams = null
) -> GameplayCueHandle:
	if owner_asc == null or not is_active or _ending:
		return GameplayCueHandle.new()
	var told: GameplayCueParams = params if params != null else GameplayCueParams.new()
	told.cue_tag = tag
	if told.instigator == null:
		told.instigator = owner_asc.get_effect_target()
	if told.target == null:
		told.target = owner_asc.get_effect_target()
	return activation_scope().start_cue(owner_asc, told)


## Stop one persistent cue this ability started. False for a handle it did
## not start, which is the case a shared handle makes real: one activation
## must never end another's cue.
func deactivate_persistent_cue(handle: GameplayCueHandle) -> bool:
	return _scope != null and _scope.stop_cue(owner_asc, handle)


## Reads the frozen snapshot's target_required/blocked_query, immune to edits.
func accepts_target(target_asc: AbilitySystemComponent) -> bool:
	if target_asc == null or current_spec == null or current_spec.definition == null:
		return false
	var required: GameplayTagQuery = current_spec.definition.target_required_query
	if required != null and not required.is_empty() and not required.matches_runtime(target_asc.tags):
		return false
	var blocked: GameplayTagQuery = current_spec.definition.target_blocked_query
	if blocked != null and not blocked.is_empty() and blocked.matches_runtime(target_asc.tags):
		return false
	return true


## Each target gets its own spec copy - sharing one across an AoE let target
## A's evaluation change what target B received.
func apply_effect_to_targets(
	effect_res: GameplayEffect, target_data: GameplayAbilityTargetData
) -> GameplayTargetApplicationResult:
	var result: GameplayTargetApplicationResult = GameplayTargetApplicationResult.new()
	if effect_res == null or target_data == null or owner_asc == null:
		return result

	# Instigator/causer are the persistent avatar - `self` would dangle once
	# the ability ends.
	var avatar: Node = owner_asc.get_effect_target()
	var context: GameplayEffectContext = GameplayEffectContext.new(avatar, avatar)
	context.target_data = target_data
	context.ability_handle = get_ability_handle()
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect_res, context, get_ability_level())
	var started: int = activation_id
	var scoped: bool = is_active
	var reached: Array[int] = []
	var unreachable: Array[int] = []
	# Only what the aim actually holds. An aim that is a place with nobody
	# standing on it reaches nobody, and the engine does not go looking for
	# somebody nearby on its own: an implicit overlap here would be an area
	# effect nobody authored, with a radius nobody chose.
	for target: Node in target_data.get_target_nodes():
		if not is_instance_valid(owner_asc) or (scoped and not is_activation_current(started)):
			break
		if target == null:
			continue
		result.attempted_targets += 1

		var target_asc: AbilitySystemComponent = find_asc_on(target)
		if target_asc == null:
			if not unreachable.has(target.get_instance_id()):
				unreachable.append(target.get_instance_id())
				result.missing_asc_targets.append(target)
			continue

		# Two colliders on one actor are one target - twice would double an
		# AoE for anything with two hitboxes.
		if reached.has(target_asc.get_instance_id()):
			continue
		reached.append(target_asc.get_instance_id())

		# Sole enforcement route for target_required/blocked_query.
		if not accepts_target(target_asc):
			result.rejected_targets.append(target_asc)
			continue

		# What THIS target was hit by, and nothing about anybody else. Handing
		# every victim the whole aim tells each of them about the others - a "did
		# this hit my head" check answering yes because it hit somebody else's.
		var applied: GameplayEffectApplicationResult = (
			owner_asc.apply_effect_spec_to_target_result(
				spec, target_asc, target_data.copied(target)
			)
		)
		result.applications.append(applied)
		if not applied.is_ok():
			result.rejected_targets.append(target_asc)
			continue
		result.applied_targets.append(target_asc)
		result.applied_effects.append(applied.active_effect)
	if result.attempted_targets == 0:
		result.refusal = GameplayTargetApplicationResult.Refusal.NO_ACTOR_TARGETS
	return result


## The ability system a node belongs to - no algorithm of its own, one search.
static func find_asc_on(node: Node) -> AbilitySystemComponent:
	return AbilitySystemLocator.find_for_node(node)


## Convenience wrapper - the implementation lives on AbilityRuntime, keyed by spec.
func get_cooldown_tags() -> Array[StringName]:
	return AbilityRuntime.get_cooldown_tags(current_spec)


## Everything a UI needs, read fresh. Live-instance wrapper; AbilityRuntime answers by handle.
func get_cooldown_state() -> AbilityCooldownState:
	if owner_asc == null or current_spec == null:
		return AbilityCooldownState.new()
	return owner_asc.get_ability_cooldown_state(current_spec.handle)
#endregion


#region Input Routing
## The bound input was pressed.
func _input_pressed(asc: AbilitySystemComponent) -> void:
	if is_active:
		_active_input_pressed(asc)
		return
	if owner_asc != null:
		owner_asc.ability_runtime.try_activate(get_ability_handle())


## The bound input was released.
func _input_released(asc: AbilitySystemComponent) -> void:
	if not is_active:
		return
	# The policy decides first, because WHILE_INPUT_ACTIVE means the release
	# is what ends the ability - and an ability that also wrote a hook for it
	# would then be asked to handle an ability that is already over.
	if (
		current_spec != null
		and current_spec.definition != null
		and current_spec.definition.activation_policy
			== GameplayAbility.ActivationPolicy.WHILE_INPUT_ACTIVE
	):
		end_ability(false)
		return
	_active_input_released(asc)


## Pressed while running. Override for "press again to cancel/detonate".
func _active_input_pressed(_asc: AbilitySystemComponent) -> void:
	pass


## Released while running. Override for "hold to charge, release to fire".
func _active_input_released(_asc: AbilitySystemComponent) -> void:
	pass
#endregion


#region Task factories
## Null when there is no ASC - a task nobody owns could never be cancelled.
func _own(task: GameplayAbilityTask) -> GameplayAbilityTask:
	if task == null or owner_asc == null:
		return null
	return owner_asc.register_ability_task(task)


func wait_delay(seconds: float) -> AbilityTaskWaitDelay:
	return _own(AbilityTaskWaitDelay.create(self, seconds)) as AbilityTaskWaitDelay


## `-1` means this ability's own bound input: its slot, and its action when the
## grant has one. Resolved in the body, not a default parameter value: that
## would freeze `input_id` at parse time.
func wait_input_pressed(input_slot: int = -1) -> AbilityTaskWaitInput:
	return _wait_input(input_slot, AbilityTaskWaitInput.Transition.PRESSED)


func wait_input_released(input_slot: int = -1) -> AbilityTaskWaitInput:
	return _wait_input(input_slot, AbilityTaskWaitInput.Transition.RELEASED)


## A grant bound by action has no slot, so "my own input" waiting on the slot
## alone waited on -1, which nothing presses, and never woke.
func _wait_input(
	input_slot: int, transition: AbilityTaskWaitInput.Transition
) -> AbilityTaskWaitInput:
	var own: bool = input_slot == -1
	var task: AbilityTaskWaitInput = AbilityTaskWaitInput.create(
		self, get_input_id() if own else input_slot, transition
	)
	if own:
		task.input_action = current_spec.input_action if current_spec != null else input_action
	return _own(task) as AbilityTaskWaitInput


func wait_gameplay_event(tag: StringName) -> AbilityTaskWaitGameplayEvent:
	var task: GameplayAbilityTask = _own(AbilityTaskWaitGameplayEvent.create(self, tag))
	return task as AbilityTaskWaitGameplayEvent


## The same wait, kept open.
##
## Every match is announced through `event_received` and the task stays until
## the ability ends or somebody cancels it - which is what "while I channel,
## every time I am hit" needs, and what a loop around the one-shot above was
## standing in for.
func wait_gameplay_events(
	tag: StringName,
	only_match_exact: bool = false,
	from_asc: AbilitySystemComponent = null
) -> AbilityTaskWaitGameplayEvent:
	return _own(
		AbilityTaskWaitGameplayEvent.create(self, tag, false, only_match_exact, from_asc)
	) as AbilityTaskWaitGameplayEvent


func wait_target_data() -> AbilityTaskWaitTargetData:
	return _own(AbilityTaskWaitTargetData.create(self)) as AbilityTaskWaitTargetData


func submit_target_data(data: GameplayAbilityTargetData) -> void:
	if owner_asc != null:
		owner_asc.submit_ability_target_data(self, data)


## Aim with `provider`, and hand over whatever it confirms.
##
## The join between a provider's life and an ability's. What a provider confirms
## is submitted the same way any other target data is, so a task already waiting
## on `wait_target_data()` hears it without knowing a provider was involved -
## and a game that aims some other way keeps working unchanged.
##
## The ability holds the provider until it ends, and then cancels it. A provider
## that outlived the ability that started it is the shape of bug this whole
## lifecycle is for: a preview left on screen, and something waiting on a
## confirm that is never coming.
func aim_with(provider: GameplayTargetProvider) -> void:
	if provider == null or not is_active:
		return
	activation_scope().aim(self, provider)


## Call off every provider this ability started that is still going.
## Wait for something to enter an area the game already put in the world.
##
## The area is handed in because an engine that built one would be choosing a
## game's collision layers, shape and placement - three decisions it cannot
## make and should not guess at.
func wait_overlap(
	area: Node, filter: GameplayTargetFilter = null
) -> AbilityTaskWaitOverlap:
	return _own(AbilityTaskWaitOverlap.create(self, area, filter)) as AbilityTaskWaitOverlap


## Wait until the avatar is moving the way it was told to.
##
## A zero direction means any direction and the speed alone decides; a real
## one asks for movement along it, which is how a dash waits for the dash
## rather than for any motion at all.
func wait_velocity_change(
	direction: Vector3 = Vector3.ZERO, min_magnitude: float = 0.0
) -> AbilityTaskWaitVelocityChange:
	return _own(
		AbilityTaskWaitVelocityChange.create(self, direction, min_magnitude)
	) as AbilityTaskWaitVelocityChange


## Wait until this ability lands an effect on somebody else.
func wait_effect_applied_to_target(
	query: GameplayEffectQuery = null
) -> AbilityTaskWaitEffectAppliedToTarget:
	return _own(
		AbilityTaskWaitEffectAppliedToTarget.create(self, query)
	) as AbilityTaskWaitEffectAppliedToTarget


## Declare that the ability is in a named stretch of itself.
##
## Ended by name from outside, which is the point: an animation, a listener or
## another ability can end a wind-up without holding the task that is the
## wind-up. Two states with different names run at once.
func start_ability_state(state_name: StringName) -> AbilityTaskAbilityState:
	return _own(
		AbilityTaskAbilityState.create(self, state_name)
	) as AbilityTaskAbilityState


## End every state of this name. Answers how many there were.
func end_ability_state(state_name: StringName) -> int:
	return end_task(state_name)


## Call off every state of this name. Answers how many there were.
func cancel_ability_state(state_name: StringName) -> int:
	return cancel_task(state_name)


## Finish every task this ability owns by that name, successfully.
##
## Every one, not the first: three tasks called "channel" are the channel, and
## ending one of them would leave the ability half in a state it declared it
## had left.
func end_task(instance_name: StringName) -> int:
	return _finish_named(instance_name, true)


## Call off every task this ability owns by that name.
func cancel_task(instance_name: StringName) -> int:
	return _finish_named(instance_name, false)


func _finish_named(instance_name: StringName, successfully: bool) -> int:
	if instance_name == &"" or owner_asc == null:
		return 0
	var affected: int = 0
	for task: GameplayAbilityTask in owner_asc.ability_runtime.tasks.active_tasks():
		if task.owner_ability != self or task.instance_name != instance_name:
			continue
		affected += 1
		if successfully:
			task.succeed()
		else:
			task.cancel(GameplayAbilityTask.CancelReason.ABILITY_ABORTED)
	return affected


## The providers this ability is currently choosing with.
##
## A copy: the component walks these to route a generic confirm, and
## confirming one can end the ability, which clears the list it is walking.
func aiming_providers() -> Array[GameplayTargetProvider]:
	return _scope.providers() if _scope != null else []
#endregion
