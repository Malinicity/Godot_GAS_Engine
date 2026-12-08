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
class_name AbilityRuntime extends RefCounted

## Why an activation was refused. Closed, so a switch cannot silently miss one.
enum ActivationError {
	NONE = GameplayAbilityActivationVerdict.Code.NONE,
	ALREADY_ACTIVE = GameplayAbilityActivationVerdict.Code.ALREADY_ACTIVE,
	ON_COOLDOWN = GameplayAbilityActivationVerdict.Code.ON_COOLDOWN,
	BLOCKED_TAG = GameplayAbilityActivationVerdict.Code.BLOCKED_TAG,
	MISSING_TAG = GameplayAbilityActivationVerdict.Code.MISSING_TAG,
	INSUFFICIENT_RESOURCES = GameplayAbilityActivationVerdict.Code.INSUFFICIENT_RESOURCES,
	INTERNAL_ERROR = GameplayAbilityActivationVerdict.Code.INTERNAL_ERROR,
	PENDING_REMOVAL = GameplayAbilityActivationVerdict.Code.PENDING_REMOVAL,
	BLOCKED_BY_ACTIVE_ABILITY = GameplayAbilityActivationVerdict.Code.BLOCKED_BY_ACTIVE_ABILITY,
	BLOCKED_EXTERNALLY = GameplayAbilityActivationVerdict.Code.BLOCKED_EXTERNALLY,
}

## remove_ability()'s timing: right away, or once nothing is still running.
enum AbilityRemovalPolicy {
	CANCEL_IMMEDIATELY,
	AFTER_ACTIVE_END,
}

var tags: GameplayTagRuntime = null
var active_effect_membership: GameplayEffectActiveRegistry = null
var tasks: AbilityTaskRuntime = AbilityTaskRuntime.new()

## How a spec's instancing policy turns into a running Node.
var instancing: GameplayAbilityInstancingPort = GameplayAbilityInstancingPort.new()

## Effective tags, cancel/block matching, activation-owned tag refcounting.
var tag_semantics: AbilityTagSemanticsRuntime = AbilityTagSemanticsRuntime.new()

## ON_GRANTED's one attempt, PASSIVE's continuous reevaluation.
var policies: AbilityActivationPolicyRuntime = AbilityActivationPolicyRuntime.new()

## The canonical try_activate()/give_and_activate_once() entry points.
var lifecycle: AbilityLifecycleRuntime = AbilityLifecycleRuntime.new()

var cooldowns: AbilityCooldownRuntime = AbilityCooldownRuntime.new()
var gate: AbilityActivationGate = AbilityActivationGate.new()

## Finding grants, and the blocks asked for from outside the ability system.
var queries: AbilityQueryRuntime = AbilityQueryRuntime.new()

var grants: GameplayAbilityGrantRegistry = GameplayAbilityGrantRegistry.new()
var _held_inputs: Array[int] = []
var _retiring: Array[GameplayAbilitySpec] = []
var ingress: GameplayIngressLedger = null
var _generation: int = 0


func generation() -> int:
	return _generation


#region Grant pipeline
## Scene authoring and code authoring share one preparation and grant path.
func prepare_ability_grant(
	scene: PackedScene, level: float, input_id: int, source: GameplayAbilitySource
) -> PreparedAbilityGrant:
	return instancing.prepare_grant(scene, level, input_id, source)


## Registers a validated preparation. Refuses a null/consumed/invalid one, without freeing anything.
func commit_prepared_grant(prepared: PreparedAbilityGrant) -> GameplayAbilityHandle:
	if prepared == null or not prepared.can_commit():
		return GameplayAbilityHandle.new()

	var handle: GameplayAbilityHandle = grants.issue_handle()
	if not handle.is_valid():
		return handle

	var spec: GameplayAbilitySpec = GameplayAbilitySpec.new()
	spec.handle = handle
	spec.definition = prepared.definition
	spec.level = prepared.level
	spec.input_id = prepared.input_id
	spec.input_action = prepared.input_action if prepared.input_action != &"" else prepared.definition.input_action
	spec.source = prepared.source

	var probe: GameplayAbility = prepared.probe
	if prepared.definition.instancing_policy == GameplayAbility.InstancingPolicy.PER_ACTOR:
		instancing.adopt_grant(spec, probe)
	else:
		# PER_EXECUTION keeps no persistent instance: never treed.
		probe.free()

	prepared.consumed = true
	if not grants.register(spec):
		# A scene's ready callback may have retired the entity before publication.
		if is_instance_valid(probe):
			instancing.retire_instance(probe)
		return GameplayAbilityHandle.new()
	# Told before the policies run, and only once the spec resolves by handle:
	# an ability that reacts to being granted may well activate itself, and it
	# has to be able to find itself when it does.
	if spec.per_actor_instance != null:
		spec.per_actor_instance.on_granted()
	# Only now: the spec must resolve by handle before ON_GRANTED/PASSIVE try.
	policies.on_spec_granted(spec)
	if lifecycle.publication != null:
		lifecycle.publication.publish_granted(handle)
	return handle


## Free what a preparation instantiated, if never committed. Idempotent.
func discard_prepared_grant(prepared: PreparedAbilityGrant) -> void:
	if prepared != null:
		prepared.discard()


## Prepare, then commit if that succeeded, else an invalid handle. No other
## route grants an ability.
func give_ability(
	scene: PackedScene,
	level: float = 1.0,
	input_id: int = -1,
	source: GameplayAbilitySource = null
) -> GameplayAbilityHandle:
	var options: GameplayAbilityGrantOptions = GameplayAbilityGrantOptions.new()
	options.level = level
	options.input_id = input_id
	options.source = source
	return give_ability_with_options(scene, options)


## Both source adapters use the same validation and commit pipeline.
func give_ability_with_options(
	scene: PackedScene, options: GameplayAbilityGrantOptions
) -> GameplayAbilityHandle:
	return _give_source(scene, options)


func give_ability_script(
	script: GDScript, options: GameplayAbilityGrantOptions = null
) -> GameplayAbilityHandle:
	return _give_source(script, options)


func _give_source(
	source_definition: Resource, options: GameplayAbilityGrantOptions
) -> GameplayAbilityHandle:
	if options == null:
		options = GameplayAbilityGrantOptions.new()
	var prepared: PreparedAbilityGrant = instancing.prepare_grant(
		source_definition, options.level, options.input_id, options.source
	)
	if not prepared.validation.is_ok():
		discard_prepared_grant(prepared)
		return GameplayAbilityHandle.new()
	# A grant's complete binding exists before on_granted or any observer.
	prepared.input_action = options.input_action
	var granted: GameplayAbilityHandle = commit_prepared_grant(prepared)
	if not granted.is_valid():
		discard_prepared_grant(prepared)
	return granted
#endregion


#region Registry
## The spec a handle names, or null - never resolving by id coincidence.
func get_spec(handle: GameplayAbilityHandle) -> GameplayAbilitySpec:
	return grants.resolve(handle) as GameplayAbilitySpec


## Every granted spec, as a copy, for the same reason the effects are.
func specs() -> Array[GameplayAbilitySpec]:
	return GameplayAbilitySpec.snapshot_from(grants)


## CANCEL_IMMEDIATELY aborts and drops the spec now. AFTER_ACTIVE_END defers
## via AbilityInstancingRuntime.mark_pending_removal() - T14's own mechanism.
func remove_ability(
	handle: GameplayAbilityHandle,
	policy: AbilityRuntime.AbilityRemovalPolicy = AbilityRemovalPolicy.CANCEL_IMMEDIATELY
) -> bool:
	var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.REMOVE, handle.id if handle != null else 0) if ingress != null else null
	var spec: GameplayAbilitySpec = get_spec(handle)
	if spec != null:
		if policy == AbilityRemovalPolicy.AFTER_ACTIVE_END:
			instancing.mark_pending_removal(spec)
		else:
			_retire(spec)
	if ingress != null:
		ingress.finish(span, spec != null)
	return spec != null


## Retire the snapshot of grants currently bound to a slot.
func clear_specs_with_input(input_id: int) -> int:
	var going: Array[GameplayAbilitySpec] = queries.specs_for_input(input_id)
	for spec: GameplayAbilitySpec in going:
		remove_ability(spec.handle)
	return going.size()


## Convenience for AFTER_ACTIVE_END.
func remove_ability_on_end(handle: GameplayAbilityHandle) -> bool:
	return remove_ability(handle, AbilityRemovalPolicy.AFTER_ACTIVE_END)


## Convenience for a caller holding the instance rather than its handle.
func remove(ability: GameplayAbility) -> void:
	if ability == null:
		return
	remove_ability(ability.get_ability_handle())


func _retire(spec: GameplayAbilitySpec, request_reevaluation: bool = true) -> void:
	if _retiring.has(spec):
		return
	_retiring.append(spec)
	# First: a reevaluation reentered from an abort below must see
	# PENDING_REMOVAL and never restart what this is tearing down.
	spec.pending_remove = true
	var instance: GameplayAbility = spec.per_actor_instance
	if instance != null and is_instance_valid(instance):
		# Told before anything is severed, so it can still reach what it owns.
		instance.on_removed()
		# Must not outlive its activation - else ability_ended never fires.
		if instance.is_active:
			instance.abort_ability(GameplayAbilityTask.CancelReason.ABILITY_REMOVED)
		tasks.cancel_for_ability(instance, GameplayAbilityTask.CancelReason.ABILITY_REMOVED)
		instancing.retire_instance(instance)
	# Snapshot: aborting a PER_EXECUTION instance erases it from this array.
	for execution: GameplayAbility in spec.active_instances.duplicate():
		if is_instance_valid(execution) and execution.is_active:
			execution.abort_ability(GameplayAbilityTask.CancelReason.ABILITY_REMOVED)
		tasks.cancel_for_ability(execution, GameplayAbilityTask.CancelReason.ABILITY_REMOVED)
	spec.active_instances.clear()
	grants.forget(spec)
	_retiring.erase(spec)
	if request_reevaluation:
		policies.request_reevaluation()


## Abort every running ability, for cleanup - PER_ACTOR stays idle after,
## PER_EXECUTION has no idle state so aborting frees it too, same as an end.
func abort_all(
	reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ABORTED
) -> void:
	# A passive aborted below must not restart mid-loop - see begin_suspension().
	policies.begin_suspension()
	for spec: GameplayAbilitySpec in GameplayAbilitySpec.snapshot_from(grants):
		var instance: GameplayAbility = spec.per_actor_instance
		if instance != null and is_instance_valid(instance) and instance.is_active:
			instance.abort_ability(reason)
		for execution: GameplayAbility in spec.active_instances.duplicate():
			if is_instance_valid(execution) and execution.is_active:
				execution.abort_ability(reason)
	tasks.cancel_all(reason)
	policies.end_suspension()
	# ASC_CLEANUP: everything is about to be cleared, never reevaluated.
	if reason != GameplayAbilityTask.CancelReason.ASC_CLEANUP:
		policies.request_reevaluation()


func clear() -> void:
	_generation += 1
	policies.begin_suspension()
	for spec: GameplayAbilitySpec in GameplayAbilitySpec.snapshot_from(grants):
		_retire(spec, false)
	tasks.cancel_all(GameplayAbilityTask.CancelReason.ASC_CLEANUP)
	grants.clear()
	_held_inputs.clear()
	policies.end_suspension()


## Terminal teardown. Unlike clear(), this object is not reusable afterwards.
func dispose() -> void:
	clear()


	instancing.dispose()
	tag_semantics.rules = null
	tag_semantics.effects = null

	policies.unbind()
	policies.lifecycle = null
	policies.gate = null
	policies.tags = null
	policies.tag_semantics = null
	policies.registry = null
	lifecycle.publication = null
	lifecycle.registry = null
	lifecycle.gate = null
	lifecycle.instancing = null
	gate.rules = null
	gate.tags = null
	gate.queries = null
	gate.tag_semantics = null
	grants.close()

	tags = null
	active_effect_membership = null
#endregion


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
	if action == &"":
		return
	var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.INPUT) if ingress != null else null
	var epoch: int = _generation
	var snapshot: Array[GameplayAbilitySpec] = GameplayAbilitySpec.snapshot_from(grants)
	# Formal tasks hear the transition first, as they do for a slot.
	if pressed:
		tasks.input_action_pressed(action)
	else:
		tasks.input_action_released(action)
	for spec: GameplayAbilitySpec in snapshot:
		if epoch != _generation:
			break
		if not grants.contains(spec) or spec.input_action != action:
			continue
		if pressed:
			_press(spec)
		else:
			_release_input(spec)
	if ingress != null:
		ingress.finish(span, true)


func input_pressed(input_id: int) -> void:
	var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.INPUT, input_id) if ingress != null else null
	var epoch: int = _generation
	var snapshot: Array[GameplayAbilitySpec] = GameplayAbilitySpec.snapshot_from(grants)
	if not _held_inputs.has(input_id):
		_held_inputs.append(input_id)
	tasks.input_pressed(input_id)
	for spec: GameplayAbilitySpec in snapshot:
		if epoch != _generation:
			break
		if grants.contains(spec) and spec.input_id == input_id:
			_press(spec)
	if ingress != null:
		ingress.finish(span, true)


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
	var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.INPUT, input_id) if ingress != null else null
	var epoch: int = _generation
	var snapshot: Array[GameplayAbilitySpec] = GameplayAbilitySpec.snapshot_from(grants)
	_held_inputs.erase(input_id)
	tasks.input_released(input_id)
	for spec: GameplayAbilitySpec in snapshot:
		if epoch != _generation:
			break
		if grants.contains(spec) and spec.input_id == input_id:
			_release_input(spec)
	if ingress != null:
		ingress.finish(span, true)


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
