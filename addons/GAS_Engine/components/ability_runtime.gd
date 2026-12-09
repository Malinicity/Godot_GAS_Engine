## Granted abilities, the activation gate and input routing.
##
## The registry holds `GameplayAbilitySpec`s, each identified by a
## `GameplayAbilityHandle` rather than the Node underneath it - a handle from
## another ASC can never resolve here by coincidence of a reused id.
## Granting is a two-step transaction: `prepare_ability_grant` instantiates
## and validates once, `commit_prepared_grant`/`discard_prepared_grant`
## register or free it. `give_ability` does both; nothing else validates.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name AbilityRuntime extends AbilityRuntimeGrants

#region Activation gate
## Whether a spec may activate, and why not - a reason, not a bare bool.
func activation_error(spec: GameplayAbilitySpec) -> AbilityRuntime.ActivationError:
	return int(gate.activation_error(spec)) as AbilityRuntime.ActivationError


## What the component's relationship table says about this grant, if it has one.



## Public: AbilityActivationPolicyRuntime needs the same check.
static func query_matches_runtime(query: GameplayTagQuery, runtime: GameplayTagRuntime) -> bool:
	return GameplayTagQuery.matches_configured(query, runtime)


## Whether whoever caused this activation qualifies for the spec's source
## gates.
##
## Read from the event's own snapshot rather than from the world: the
## instigator's tags are what they were when the event was sent, and an
## activation that arrives three frames later is about that moment. An event
## with no tags on it does not invent any, so a non-empty required query
## refuses rather than passing by default.
##
## No new refusal reasons: a blocked source is BLOCKED_TAG and a missing one
## is MISSING_TAG, which is what they are.
func source_gate_error(
	spec: GameplayAbilitySpec, event: GameplayEventData
) -> AbilityRuntime.ActivationError:
	return int(gate.source_gate_error(spec, event)) as AbilityRuntime.ActivationError


func can_activate(spec: GameplayAbilitySpec) -> bool:
	return activation_error(spec) == ActivationError.NONE


## The same answer, with the refusal announced.
##
## `named` is the instance a refusal is reported against. Null means the spec's
## own, which is what an activation nobody is holding an instance for reports;
## a caller that handed one in gets that one back, because the instance it asked
## about is the instance it is waiting to hear about.
func can_activate_spec(
	spec: GameplayAbilitySpec,
	named: GameplayAbility = null,
	announce_refusal: bool = false
) -> bool:
	if spec == null:
		return false
	var reason: AbilityRuntime.ActivationError = activation_error(spec)
	if reason == ActivationError.NONE:
		return true
	if announce_refusal and lifecycle.publication != null:
		lifecycle.publication.publish_legacy_refusal(
			AbilityLifecycleRuntime.instance_identity(named if named != null else spec.per_actor_instance),
			int(reason) as GameplayAbilityActivationVerdict.Code
		)
	return false


## See AbilityActivationPolicyRuntime.request_reevaluation().
func request_passive_reevaluation() -> void:
	policies.request_reevaluation()


## See AbilityActivationPolicyRuntime.reevaluate().
func reevaluate_passives() -> void:
	policies.reevaluate()


## See AbilityActivationPolicyRuntime.active_requirements_error().
func active_requirements_error(spec: GameplayAbilitySpec) -> AbilityRuntime.ActivationError:
	return int(policies.active_requirements_error(spec)) as AbilityRuntime.ActivationError


## The canonical activation entry point - input, event routing and passives
## all call this by handle. See AbilityLifecycleRuntime.try_activate().
## Activate because this event happened, carrying the event with it.
func try_activate_from_event(
	handle: GameplayAbilityHandle, event: GameplayEventData
) -> GameplayAbilityActivationResult:
	return lifecycle.try_activate_from_event(handle, event)


func try_activate(
	handle: GameplayAbilityHandle, context: GameplayEffectContext = null
) -> GameplayAbilityActivationResult:
	return lifecycle.try_activate(handle, context)


## The one activation path. See AbilityLifecycleRuntime.try_activate_with().
func try_activate_with(
	handle: GameplayAbilityHandle, activation: GameplayAbilityActivationContext
) -> GameplayAbilityActivationResult:
	return lifecycle.try_activate_with(handle, activation)


## See AbilityLifecycleRuntime.give_and_activate_once().
func give_and_activate_once(
	scene: PackedScene,
	level: float = 1.0,
	source: GameplayAbilitySource = null,
	context: GameplayEffectContext = null
) -> GameplayAbilityActivationResult:
	var handle: GameplayAbilityHandle = give_ability(scene, level, -1, source)
	if not handle.is_valid():
		var refused: GameplayAbilityActivationResult = GameplayAbilityActivationResult.new()
		refused.status = GameplayAbilityActivationResult.Status.INVALID_DEFINITION
		refused.capture_receipt()
		return refused

	var result: GameplayAbilityActivationResult = try_activate(handle, context)
	if result.is_ok():
		remove_ability(handle, AbilityRuntime.AbilityRemovalPolicy.AFTER_ACTIVE_END)
	else:
		remove_ability(handle)
	return result


## See AbilityTagSemanticsRuntime.effective_ability_tags().
static func effective_ability_tags(spec: GameplayAbilitySpec) -> Array[StringName]:
	return AbilityTagSemanticsRuntime.effective_ability_tags(spec)


## See AbilityTagSemanticsRuntime.cancel_matching_query().
func cancel_matching_query(query: GameplayTagQuery, excluding: GameplayAbilitySpec = null) -> void:
	tag_semantics.cancel_matching_query(query, excluding)


## See AbilityTagSemanticsRuntime.cancel_with_tags().
func cancel_with_tags(cancel_tags: Array[StringName]) -> void:
	tag_semantics.cancel_with_tags(cancel_tags)
#endregion


#region Cooldowns
## See AbilityCooldownRuntime.get_cooldown_tags().
static func get_cooldown_tags(spec: GameplayAbilitySpec) -> Array[StringName]:
	return AbilityCooldownRuntime.get_cooldown_tags(spec)


## See AbilityCooldownRuntime.get_ability_cooldown_state().
func get_ability_cooldown_state(handle: GameplayAbilityHandle) -> AbilityCooldownState:
	if active_effect_membership == null:
		return AbilityCooldownState.new()
	return cooldowns.get_ability_cooldown_state(get_spec(handle), tags, active_effect_membership.live_view())
#endregion


#region Input routing
## `unbind_others` releases any other spec holding the slot already.
## Route an input slot to a granted spec, which is what a binding is about:
## the grant answers the press, whether or not anything is running right now.
func bind_spec_to_input(
	bound: GameplayAbilitySpec, input_id: int, unbind_others: bool = true
) -> bool:
	if bound == null or not grants.contains(bound):
		push_error("GAS_Engine: cannot bind an ability that was never granted to this ASC.")
		return false

	if unbind_others:
		for spec: GameplayAbilitySpec in GameplayAbilitySpec.snapshot_from(grants):
			if spec != bound and spec.input_id == input_id:
				spec.input_id = -1

	bound.input_id = input_id
	return true


## Convenience for a caller holding the instance rather than its handle.
func bind_to_input(ability: GameplayAbility, input_id: int, unbind_others: bool = true) -> bool:
	var bound: GameplayAbilitySpec = ability.current_spec if ability != null else null
	return bind_spec_to_input(bound, input_id, unbind_others)


## As a copy: a caller clearing this must not leave the runtime believing nothing is pressed.
func held_inputs() -> Array[int]:
	return _held_inputs.duplicate()


## An action was pressed, by name.
##
func input_action_pressed(action: StringName) -> void:
	_route_action(action, true)


func input_action_released(action: StringName) -> void:
	_route_action(action, false)


func _route_action(action: StringName, pressed: bool) -> void:
	if action != &"":
		_route_local_input(pressed, 0, action)


func input_pressed(input_id: int) -> void:
	_route_local_input(true, input_id)


## Both slot and action input share the same admission, generation and delivery.
## An empty action identifies a numeric slot, including legacy negative slots.
func _route_local_input(pressed: bool, input_id: int, action: StringName = &"") -> void:
	var ledger: GameplayIngressLedger = ingress
	var span: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.INPUT, input_id) if ledger != null else null
	var epoch: int = _generation
	var snapshot: Array[GameplayAbilitySpec] = GameplayAbilitySpec.snapshot_from(grants)
	var by_action: bool = action != &""
	if by_action:
		if pressed:
			tasks.input_action_pressed(action)
		else:
			tasks.input_action_released(action)
	elif pressed:
		if not _held_inputs.has(input_id):
			_held_inputs.append(input_id)
		tasks.input_pressed(input_id)
	else:
		_held_inputs.erase(input_id)
		tasks.input_released(input_id)
	for spec: GameplayAbilitySpec in snapshot:
		if epoch != _generation:
			break
		if not grants.contains(spec):
			continue
		var matches: bool = spec.input_action == action if by_action else spec.input_id == input_id
		if not matches:
			continue
		if pressed:
			_press(spec)
		else:
			_release_input(spec)
	if ledger != null:
		ledger.finish(span, true)


## One press reaching one grant.
func _press(spec: GameplayAbilitySpec) -> void:
	_deliver_input(
		spec,
		func(a: GameplayAbility) -> void: instancing.deliver_input(a, true, false),
		func(a: GameplayAbility) -> void: instancing.deliver_input(a, true, true)
	)
	# PER_EXECUTION has no instance to ask above, so a press still means
	# "start one more" even while an earlier one keeps running.
	if (
		spec.definition != null
		and spec.definition.instancing_policy == GameplayAbility.InstancingPolicy.PER_EXECUTION
	):
		try_activate(spec.handle)


func input_released(input_id: int) -> void:
	_route_local_input(false, input_id)


func _release_input(spec: GameplayAbilitySpec) -> void:
	_deliver_input(
		spec,
		func(a: GameplayAbility) -> void: instancing.deliver_input(a, false, false),
		func(a: GameplayAbility) -> void: instancing.deliver_input(a, false, true)
	)


## A remote logical input belongs to one grant, not the local held-slot set.
func remote_input(spec: GameplayAbilitySpec, pressed: bool) -> void:
	var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.REMOTE_INPUT) if ingress != null else null
	var epoch: int = _generation
	var accepted: bool = grants.contains(spec)
	if accepted:
		tasks.input_for_spec(spec, pressed)
		if epoch == _generation and grants.contains(spec):
			if pressed:
				_press(spec)
			else:
				_release_input(spec)
	if ingress != null:
		ingress.finish(span, accepted)


func _deliver_input(
	spec: GameplayAbilitySpec, per_actor: Callable, per_execution: Callable
) -> void:
	if spec.definition == null:
		return
	if spec.definition.instancing_policy == GameplayAbility.InstancingPolicy.PER_ACTOR:
		var instance: GameplayAbility = spec.per_actor_instance
		if instance != null and is_instance_valid(instance):
			per_actor.call(instance)
		return
	for execution: GameplayAbility in spec.active_instances.duplicate():
		if is_instance_valid(execution) and execution.is_active:
			per_execution.call(execution)
#endregion


#region Ability tasks
## Small pass-throughs - the task runtime owns the tasks, this only forwards.
func register_task(task: GameplayAbilityTask) -> GameplayAbilityTask:
	return tasks.register(task)


func cancel_tasks_for_ability(ability: GameplayAbility, reason: GameplayAbilityTask.CancelReason) -> void:
	tasks.cancel_for_ability(ability, reason)


func submit_target_data(ability: GameplayAbility, data: GameplayAbilityTargetData) -> void:
	var accepted: bool = is_instance_valid(ability) and data != null and instancing.owns_instance(ability)
	var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.TARGET, ability.activation_id if accepted else 0) if ingress != null else null
	if accepted:
		tasks.target_data(ability, data)
	if ingress != null:
		ingress.finish(span, accepted)


func advance_time(delta: float) -> void:
	tasks.advance_time(delta)
#endregion
