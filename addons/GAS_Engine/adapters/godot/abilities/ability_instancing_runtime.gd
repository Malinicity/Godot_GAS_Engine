## How a spec's instancing policy turns into a running Node.
##
## PER_ACTOR reuses the one instance its grant created; PER_EXECUTION makes a
## fresh one per activation and tracks it until it ends, so two casts of the
## same ability in flight together never share a Node, a task, or a
## `current_context`. Split out of AbilityRuntime rather than folded into it,
## the way AbilityTaskRuntime already is: one focused sub-runtime instead of
## one file answering both "what was granted" and "how it gets instantiated".
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name AbilityInstancingRuntime extends GameplayAbilityInstancingPort

var owner_asc: AbilitySystemComponent = null

## Prepare either source without registering or parenting its probe.
func prepare_grant(
	source_definition: Resource, level: float, input_id: int, source: GameplayAbilitySource
) -> PreparedAbilityGrant:
	var prepared: PreparedAbilityGrant = PreparedAbilityGrant.new()
	prepared.level = level
	prepared.input_id = input_id
	prepared.source = source
	if source_definition == null:
		prepared.validation.status = AbilityGrantValidationResult.Status.SCENE_MISSING
		return prepared
	var scene: PackedScene = source_definition as PackedScene
	var script: GDScript = source_definition as GDScript
	if scene == null and script == null:
		prepared.validation.status = AbilityGrantValidationResult.Status.INVALID_DEFINITION
		return prepared
	var instance: Node = _instantiate_source(scene, script)
	if instance == null:
		prepared.validation.status = AbilityGrantValidationResult.Status.INSTANTIATION_FAILED
		return prepared
	var probe: GameplayAbility = instance as GameplayAbility
	if probe == null:
		instance.free()
		prepared.validation.status = AbilityGrantValidationResult.Status.ROOT_NOT_GAMEPLAY_ABILITY
		return prepared
	var definition: GameplayAbilityDefinitionSnapshot = GameplayAbilityDefinitionSnapshot.from_probe(scene, probe)
	if not _valid_policy(definition):
		probe.free()
		prepared.validation.status = AbilityGrantValidationResult.Status.INVALID_DEFINITION
		return prepared
	prepared.probe = probe
	prepared.definition = definition
	return prepared


static func _valid_policy(definition: GameplayAbilityDefinitionSnapshot) -> bool:
	if not GameplayGrantPolicy.accepts_instancing(
		definition.activation_policy == GameplayAbility.ActivationPolicy.PASSIVE,
		definition.instancing_policy == GameplayAbility.InstancingPolicy.PER_EXECUTION
	):
		return false
	var networked: bool = (
		definition.net_execution_policy != GameplayAbility.NetExecutionPolicy.LOCAL_ONLY
		or definition.replication_policy != GameplayAbility.ReplicationPolicy.REPLICATE_NO
		or definition.replicate_input_directly
	)
	return GameplayGrantPolicy.accepts_source(
		definition.ability_scene != null, networked,
		definition.ability_script != null and not definition.ability_script.resource_path.is_empty()
	)


static func _instantiate_source(scene: PackedScene, script: GDScript) -> Node:
	if scene != null:
		return scene.instantiate()
	if script == null or not script.can_instantiate():
		return null
	if not ClassDB.is_parent_class(script.get_instance_base_type(), &"Node"):
		return null
	if not _zero_argument_constructor(script):
		return null
	var built: Object = script.new()
	return built as Node


static func _zero_argument_constructor(script: GDScript) -> bool:
	var cursor: Script = script
	while cursor != null:
		for method: Dictionary in cursor.get_script_method_list():
			if method.get(&"name") != &"_init":
				continue
			var args: Array = method.get(&"args", [])
			var defaults: Array = method.get(&"default_args", [])
			return args.size() <= defaults.size()
		cursor = cursor.get_base_script()
	return true


## Instantiate a fresh execution from the original source, not a live template.
func instantiate_ability(spec: GameplayAbilitySpec) -> GameplayAbility:
	if spec == null or spec.definition == null:
		return null
	var node: Node = _instantiate_source(spec.definition.ability_scene, spec.definition.ability_script)
	var instance: GameplayAbility = node as GameplayAbility
	if instance == null:
		if node != null:
			node.free()
		return null
	instance.current_spec = spec
	instance.owner_asc = owner_asc
	if owner_asc != null:
		owner_asc.add_child(instance)
	return instance


## The instance a fresh activation actually runs on, per the spec's policy.
##
## Only `active_instances` - which instances exist - is kept here.
## `active_count` - how many are actually running - is `try_activate()` and
## `end_ability()`'s alone: they already run for every instance regardless of
## policy, and counting the same activation in two places double-counted it.
func instance_for_activation(spec: GameplayAbilitySpec) -> GameplayAbility:
	if spec == null or spec.definition == null:
		return null
	if spec.definition.instancing_policy == GameplayAbility.InstancingPolicy.PER_ACTOR:
		return spec.per_actor_instance

	# PER_EXECUTION and NON_INSTANCED both get a Node of their own, and neither
	# is ever adopted as the spec's instance. That is what stops two concurrent
	# activations of a NON_INSTANCED ability from seeing each other's state:
	# there is no shared Node for them to see it on.
	var instance: GameplayAbility = instantiate_ability(spec)
	if not is_instance_valid(instance):
		return null
	if not is_instance_valid(owner_asc) or not owner_asc.can_accept_gameplay() or owner_asc.get_ability_spec(spec.handle) != spec or spec.pending_remove:
		retire_instance(instance)
		return null
	spec.active_instances.append(instance)
	instance.ability_ended.connect(
		func(_was_cancelled: bool) -> void: release_execution_instance(spec, instance)
	)
	return instance


## Retire one PER_EXECUTION instance once it has actually finished - connected
## to `ability_ended`, so this always runs after `end_ability()` has already
## cancelled its tasks, forgotten its commit, and decremented `active_count`.
func release_execution_instance(spec: GameplayAbilitySpec, ability: GameplayAbility) -> void:
	# No validity guard. The only caller is this ability's own `ability_ended`,
	# which cannot be emitted by a freed object, and a freed one could not be
	# bound to a typed parameter to be asked about here either - the call would
	# fail before the body ran. A guard no test can turn red is a guard that is
	# not there, and one that reads as if some path needs it.
	spec.active_instances.erase(ability)
	retire_instance(ability)


#region Pending removal (REMOVE_ON_ACTIVE_END)
## `spec` retires once every activation currently in flight ends, or
## immediately if none is - the Task 14 ability-grant removal policy that
## lets a running cast finish instead of being cut off.
func mark_pending_removal(spec: GameplayAbilitySpec) -> void:
	if not begin_retirement(spec):
		return
	var callback: Callable = _on_pending_removal_instance_ended.bind(spec)
	for instance: GameplayAbility in _running_instances(spec):
		if not instance.ability_ended.is_connected(callback):
			instance.ability_ended.connect(callback)


func _running_instances(spec: GameplayAbilitySpec) -> Array[GameplayAbility]:
	var instances: Array[GameplayAbility] = spec.active_instances.duplicate()
	if spec.per_actor_instance != null and is_instance_valid(spec.per_actor_instance):
		instances.append(spec.per_actor_instance)
	return instances


func _on_pending_removal_instance_ended(_was_cancelled: bool, spec: GameplayAbilitySpec) -> void:
	notify_if_retired(spec)
#endregion


func adopt_grant(spec: GameplayAbilitySpec, instance: GameplayAbility) -> void:
	instance.current_spec = spec
	instance.owner_asc = owner_asc
	spec.per_actor_instance = instance
	if is_instance_valid(owner_asc):
		owner_asc.add_child(instance)


func retire_instance(instance: GameplayAbility) -> void:
	if not is_instance_valid(instance):
		return
	instance.owner_asc = null
	instance.current_spec = null
	instance.queue_free()


func deliver_input(instance: GameplayAbility, pressed: bool, execution: bool) -> void:
	if not is_instance_valid(instance):
		return
	if pressed:
		if execution:
			instance._active_input_pressed(owner_asc)
		else:
			instance._input_pressed(owner_asc)
	elif execution:
		instance._active_input_released(owner_asc)
	else:
		instance._input_released(owner_asc)


func dispose() -> void:
	if is_instance_valid(owner_asc) and retirement_ready.is_connected(owner_asc.remove_ability_handle):
		retirement_ready.disconnect(owner_asc.remove_ability_handle)
	owner_asc = null
	super.dispose()


func owns_instance(instance: GameplayAbility) -> bool:
	return is_instance_valid(owner_asc) and is_instance_valid(instance) and instance.owner_asc == owner_asc
