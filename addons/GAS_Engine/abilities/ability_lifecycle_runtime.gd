## The canonical activation entry point, by handle, and give_and_activate_once
## on top of it.
##
## Split out of AbilityRuntime the same way AbilityInstancingRuntime/
## AbilityTagSemanticsRuntime are - `AbilityRuntime.try_activate()`/
## `give_and_activate_once()` are thin wrappers there, the logic lives here.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name AbilityLifecycleRuntime extends RefCounted

var ingress: GameplayIngressLedger = null
var publication: GameplayActivationPublicationPort = null
var registry: GameplayAbilityGrantRegistry = null
var gate: AbilityActivationGate = null
var instancing: GameplayAbilityInstancingPort = null

## How many activations this runtime has started, ever.
##
## The number an activation is stamped with. Monotonic and never reset, because
## its whole job is to be different from the one before it: an id that came
## round again would let a task believe it still owns something a later
## activation took.
var _activations: int = 0


func next_activation_id() -> int:
	_activations += 1
	return _activations


## Godot adapter for one body invocation. Unlike the PER_ACTOR ability, this
## internal Node is never reused. The parent owns it even across suspension.
## Retirement revokes completion synchronously and releases the Node at the
## frame boundary. The authored body may still return, but cannot publish
## completion through a retired owner.
class ActivationExecution extends Node:
	var _ability: GameplayAbility = null
	var _identity: int = 0
	var _retired: bool = false
	var _started: bool = false


	func configure(ability: GameplayAbility, identity: int) -> void:
		if _started or _retired or _ability != null:
			return
		_ability = ability
		_identity = identity


	func execute() -> void:
		if _started or _retired or not is_instance_valid(_ability):
			return
		_started = true
		var outcome: Variant = await _ability._activate_ability()
		if not _retired and is_instance_valid(_ability):
			_ability._finish_runtime_activation(self, _identity, outcome)
		retire()


	func retire() -> void:
		if _retired:
			return
		_retired = true
		_ability = null
		queue_free()


#region Canonical activation
## Resolve, gate, instantiate and start - returns the moment activation
## begins, never waiting for `_activate_ability()` to finish. A channelled
## ability can run indefinitely; this call cannot.
## Activate by handle, carrying whatever it is being activated for.
##
## The compatibility door: an effect context alone is what a direct call means,
## and every caller that had one keeps working unchanged.
func try_activate(
	handle: GameplayAbilityHandle, context: GameplayEffectContext = null
) -> GameplayAbilityActivationResult:
	return try_activate_with(
		handle, GameplayAbilityActivationContext.from_effect_context(context)
	)


## Activate because this event happened.
##
## Separate from the effect-context door because the event is the thing that
## would otherwise be lost: which tag fired it, what magnitude it carried, who
## it was aimed at. An ability that had to rebuild any of that from the world
## would be guessing, because the world has moved on since.
func try_activate_from_event(
	handle: GameplayAbilityHandle, event: GameplayEventData
) -> GameplayAbilityActivationResult:
	return try_activate_with(
		handle, GameplayAbilityActivationContext.from_gameplay_event(event)
	)


## The one activation path. Everything else is a door into it.
func try_activate_with(
	handle: GameplayAbilityHandle, activation: GameplayAbilityActivationContext
) -> GameplayAbilityActivationResult:
	var ledger: GameplayIngressLedger = ingress
	var span: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.ACTIVATE, handle.id if handle != null else 0) if ledger != null else null
	var result: GameplayAbilityActivationResult = _try_activate_with(handle, activation)
	if ledger != null:
		ledger.finish(span, result.is_ok(), result.activation_id)
	return result


func _try_activate_with(
	handle: GameplayAbilityHandle, activation: GameplayAbilityActivationContext
) -> GameplayAbilityActivationResult:
	var result: GameplayAbilityActivationResult = GameplayAbilityActivationResult.new()
	result.handle = handle
	var spec: GameplayAbilitySpec = registry.resolve(handle) as GameplayAbilitySpec if registry != null else null
	if spec == null:
		result.status = GameplayAbilityActivationResult.Status.SPEC_NOT_FOUND
		result.capture_receipt()
		return result

	var captured: GameplayAbilityActivationContext = activation.copied() if activation != null else null
	if activation != null and captured == null:
		result.status = GameplayAbilityActivationResult.Status.ACTIVATION_FAILED
		spec.last_activation_result = result.receipt()
		return result
	if registry == null or gate == null or instancing == null or registry.resolve(handle) != spec:
		result.status = GameplayAbilityActivationResult.Status.SPEC_NOT_FOUND
		result.capture_receipt()
		return result
	var context: GameplayEffectContext = captured.effect_context if captured != null else null
	var event: GameplayEventData = captured.gameplay_event.copied() if captured != null and captured.gameplay_event != null else null
	if captured != null and captured.gameplay_event != null and event == null:
		result.status = GameplayAbilityActivationResult.Status.ACTIVATION_FAILED
		result.capture_receipt()
		return result
	if registry == null or registry.resolve(handle) != spec:
		result.status = GameplayAbilityActivationResult.Status.SPEC_NOT_FOUND
		result.capture_receipt()
		return result
	var error: GameplayAbilityActivationVerdict.Code = gate.activation_error(spec)
	if error == GameplayAbilityActivationVerdict.Code.NONE and captured != null:
		# Only an activation carrying an event can answer the source gates, and
		# only after the ordinary gates have had their say - a spec that is on
		# cooldown is on cooldown whoever asked.
		error = gate.source_gate_error(spec, event)
	if registry == null or registry.resolve(handle) != spec or instancing == null:
		result.status = GameplayAbilityActivationResult.Status.SPEC_NOT_FOUND
		result.capture_receipt()
		return result
	if error == GameplayAbilityActivationVerdict.Code.NONE and spec.pending_remove:
		error = GameplayAbilityActivationVerdict.Code.PENDING_REMOVAL
	if error != GameplayAbilityActivationVerdict.Code.NONE:
		result.status = _translate(error)
		spec.last_activation_result = result.receipt()
		if publication != null:
			publication.publish_refused(instance_identity(spec.per_actor_instance), handle, error)
		return result

	# Retriggering replaces rather than stacks: the activation in flight is
	# ended first, so the ability is announced as starting once for each time
	# somebody actually started it. Ended rather than cancelled, because the
	# player asked for this - it is not an interruption.
	var running: GameplayAbility = spec.per_actor_instance
	if (
		running != null
		and running.is_active
		and spec.definition.retrigger_while_active
	):
		running.end_ability(false)
		# End listeners may revoke the grant or start a different run.
		if registry == null or registry.resolve(handle) != spec or spec.pending_remove:
			result.status = GameplayAbilityActivationResult.Status.SPEC_NOT_FOUND
			result.capture_receipt()
			return result
		if not is_instance_valid(running) or running.is_active or running.is_lifecycle_busy():
			result.status = GameplayAbilityActivationResult.Status.ALREADY_ACTIVE
			result.capture_receipt()
			return result

	var instance: GameplayAbility = instancing.instance_for_activation(spec)
	if not is_instance_valid(instance) or registry == null or registry.resolve(handle) != spec or instance.current_spec != spec or instance.is_lifecycle_busy() or instance.is_active:
		result.status = GameplayAbilityActivationResult.Status.ACTIVATION_FAILED
		spec.last_activation_result = result.receipt()
		return result

	result.instance = instance
	var previous: int = instance.activation_id
	instance._prepare_runtime_activation(context, captured)
	var started: int = instance.activation_id if is_instance_valid(instance) else 0
	if started <= previous:
		if is_instance_valid(instance) and instance != spec.per_actor_instance and spec.active_instances.has(instance) and not instance.is_active and instancing != null:
			spec.active_instances.erase(instance)
			instancing.retire_instance(instance)
		result.instance = null
		result.status = GameplayAbilityActivationResult.Status.ACTIVATION_FAILED
		result.capture_receipt()
		return result
	result.activation_id = started
	# Pin the scope before any start observer or authored body can end it.
	var scope: GameplayAbilityActivationScope = instance.activation_scope()
	if scope != null and scope.identity() == started:
		result._completion_scope = scope

	result.status = GameplayAbilityActivationResult.Status.SUCCESS
	spec.last_activation_result = result.receipt()

	if publication != null:
		publication.publish_started(handle, instance_identity(instance), started)

	# The activation callback may have cancelled or removed the instance.
	if is_instance_valid(instance) and instance.is_activation_current(started):
		instance._execute_runtime_activation()

	result.capture_receipt()
	return result


static func _translate(error: GameplayAbilityActivationVerdict.Code) -> GameplayAbilityActivationResult.Status:
	match error:
		GameplayAbilityActivationVerdict.Code.ALREADY_ACTIVE:
			return GameplayAbilityActivationResult.Status.ALREADY_ACTIVE
		GameplayAbilityActivationVerdict.Code.ON_COOLDOWN:
			return GameplayAbilityActivationResult.Status.ON_COOLDOWN
		GameplayAbilityActivationVerdict.Code.BLOCKED_TAG:
			return GameplayAbilityActivationResult.Status.BLOCKED_BY_TAGS
		GameplayAbilityActivationVerdict.Code.MISSING_TAG:
			return GameplayAbilityActivationResult.Status.MISSING_REQUIRED_TAGS
		GameplayAbilityActivationVerdict.Code.BLOCKED_BY_ACTIVE_ABILITY:
			return GameplayAbilityActivationResult.Status.BLOCKED_BY_ACTIVE_ABILITY
		GameplayAbilityActivationVerdict.Code.BLOCKED_EXTERNALLY:
			return GameplayAbilityActivationResult.Status.BLOCKED_EXTERNALLY
		GameplayAbilityActivationVerdict.Code.INSUFFICIENT_RESOURCES:
			return GameplayAbilityActivationResult.Status.INSUFFICIENT_RESOURCES
		GameplayAbilityActivationVerdict.Code.PENDING_REMOVAL:
			return GameplayAbilityActivationResult.Status.PENDING_REMOVAL
		_:
			return GameplayAbilityActivationResult.Status.INVALID_DEFINITION
#endregion


static func instance_identity(instance: GameplayAbility) -> int:
	return instance.get_instance_id() if is_instance_valid(instance) else 0
