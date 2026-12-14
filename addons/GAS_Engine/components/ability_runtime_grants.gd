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

@abstract
class_name AbilityRuntimeGrants extends RefCounted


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
	source_definition: Resource, level: float, input_id: int, source: GameplayAbilitySource
) -> PreparedAbilityGrant:
	return instancing.prepare_grant(source_definition, level, input_id, source)


## Registers a validated preparation. Refuses a null/consumed/invalid one, without freeing anything.
func commit_prepared_grant(prepared: PreparedAbilityGrant) -> GameplayAbilityHandle:
	if prepared == null or not prepared.can_commit():
		return GameplayAbilityHandle.new()

	var handle: GameplayAbilityHandle = grants.issue_handle()
	if not handle.is_valid():
		return handle

	var spec: GameplayAbilitySpec = GameplayAbilitySpec.new()
	spec.handle = handle
	# A scene's ready callback can observe this spec before registration.
	if not spec.claim_identity(grants.get_instance_id()):
		return GameplayAbilityHandle.new()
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
	policy: AbilityRuntimeGrants.AbilityRemovalPolicy = AbilityRemovalPolicy.CANCEL_IMMEDIATELY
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
