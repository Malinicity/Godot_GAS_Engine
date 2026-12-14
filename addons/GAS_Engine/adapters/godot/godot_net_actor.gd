## Native entity capability adapter. Policy is read from the existing grant snapshot.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotNetActor extends GameplayNetActorPort

var _owner: AbilitySystemComponent = null
var _identity: GameplayNetEntityId = null


func _init(owner: AbilitySystemComponent, id: GameplayNetEntityId) -> void:
	_owner = owner
	_identity = id


func identity() -> GameplayNetEntityId:
	return _identity


func execution_of(definition: Resource) -> GameplayNetworkRules.Execution:
	return int(GameplayNetAbilityPolicy.execution_of(definition, _owner)) as GameplayNetworkRules.Execution


func security_of(definition: Resource) -> GameplayNetworkRules.Security:
	return int(GameplayNetAbilityPolicy.security_of(definition, _owner)) as GameplayNetworkRules.Security


func replicates_input(definition: Resource) -> bool:
	return GameplayNetAbilityPolicy.replicates_input_directly(definition, _owner)


func input_slot(definition: Resource) -> int:
	if not is_instance_valid(_owner):
		return GameplayNetMessage.NO_INPUT
	var spec: GameplayAbilitySpec = _owner.ability_runtime.queries.spec_for_source(definition)
	return spec.input_id if spec != null else GameplayNetMessage.NO_INPUT


func _effective_grant(definition: Resource) -> GameplayAbilitySpec:
	if not is_instance_valid(_owner) or not _owner.can_accept_gameplay():
		return null
	var selected: GameplayAbilitySpec = null
	for spec: GameplayAbilitySpec in _owner.get_ability_specs():
		if spec.definition == null or spec.pending_remove or spec.definition.source_resource() != definition:
			continue
		if selected != null:
			return null
		selected = spec
	return selected


func effective_start_allowed(definition: Resource) -> bool:
	var spec: GameplayAbilitySpec = _effective_grant(definition)
	return spec != null and GameplayNetworkRules.honours_request(true, int(spec.definition.net_execution_policy) as GameplayNetworkRules.Execution) and GameplayNetworkRules.accepts_remote_start(int(spec.definition.net_security_policy) as GameplayNetworkRules.Security)


func start_effective(definition: Resource, assigned: GameplayNetActivationId, outcome: GameplayNetActorPort.RunOutcome = null) -> bool:
	var spec: GameplayAbilitySpec = _effective_grant(definition)
	if spec == null or not effective_start_allowed(definition):
		return false
	var result: GameplayAbilityActivationResult = _owner.try_activate_ability_handle(spec.handle)
	var receipt: GameplayAbilityActivationReceipt = result.receipt()
	if not receipt.is_ok():
		return false
	var scope: GameplayAbilityActivationScope = result.completion_scope()
	if scope != null and scope.identity() == receipt.activation_id:
		scope.bind_network_run(assigned)
		if outcome != null:
			if scope.is_settled():
				outcome.finish(scope.succeeded())
			else:
				scope.terminal.connect(outcome.finish, CONNECT_ONE_SHOT)
	return true


func input_grants(definition: Resource) -> Array[GameplayRemoteInputGrant]:
	var result: Array[GameplayRemoteInputGrant] = []
	if not is_instance_valid(_owner):
		return result
	for spec: GameplayAbilitySpec in _owner.get_ability_specs():
		if spec.definition == null or spec.pending_remove or spec.definition.source_resource() != definition:
			continue
		var frozen: GameplayAbilityDefinitionSnapshot = spec.definition
		result.append(GameplayRemoteInputGrant.new(
			spec.handle, spec.input_id, int(frozen.net_security_policy) as GameplayNetworkRules.Security,
			frozen.replicate_input_directly, frozen.server_respects_remote_cancellation
		))
	return result


func deliver_input(handle: GameplayAbilityHandle, pressed: bool) -> void:
	if not is_instance_valid(_owner) or not _owner.can_accept_gameplay():
		return
	var spec: GameplayAbilitySpec = _owner.get_ability_spec(handle)
	if spec != null and not spec.pending_remove:
		_owner.ability_runtime.remote_input(spec, pressed)


func accept_aim(
	activation: GameplayNetActivationId, aim: GameplayAbilityTargetData, apply: bool
) -> StringName:
	if not is_instance_valid(_owner) or not _owner.can_accept_gameplay():
		return GameplayNetCommandPort.REASON_TARGET_UNREACHABLE
	var epoch: int = _owner.ability_runtime.generation()
	var waiting: GameplayTargetProvider = _owner.ability_runtime.queries.provider_for_activation(activation)
	if waiting == null:
		var anybody_aiming: bool = not _owner.ability_runtime.queries.previewing_providers().is_empty()
		return GameplayNetCommandPort.REASON_ACTIVATION_UNKNOWN if anybody_aiming else GameplayNetCommandPort.REASON_TARGET_UNREACHABLE
	if not waiting.validate_authoritative(aim, _owner):
		return GameplayNetCommandPort.REASON_TARGET_INVALID
	if not is_instance_valid(_owner) or not _owner.can_accept_gameplay() or epoch != _owner.ability_runtime.generation() or not is_instance_valid(waiting) or _owner.ability_runtime.queries.provider_for_activation(activation) != waiting:
		return GameplayNetCommandPort.REASON_ACTIVATION_UNKNOWN
	if apply:
		waiting.confirmed.emit(aim)
	return &""


func deliver_self_event(tag: StringName, magnitude: float) -> void:
	if not is_instance_valid(_owner):
		return
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = tag
	event.instigator = _owner.get_effect_target()
	event.target = event.instigator
	event.instigator_tags = _owner.tags.active_tags()
	event.target_tags = event.instigator_tags.duplicate()
	event.instigator_tags_captured = true
	event.target_tags_captured = true
	event.magnitude = magnitude
	_owner.send_gameplay_event(event)
