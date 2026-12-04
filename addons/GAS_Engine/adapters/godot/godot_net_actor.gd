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


func execution_of(definition: Resource) -> GameplayAbility.NetExecutionPolicy:
	return GameplayNetAbilityPolicy.execution_of(definition, _owner)


func security_of(definition: Resource) -> GameplayAbility.NetSecurityPolicy:
	return GameplayNetAbilityPolicy.security_of(definition, _owner)


func replicates_input(definition: Resource) -> bool:
	return GameplayNetAbilityPolicy.replicates_input_directly(definition, _owner)


func input_slot(definition: Resource) -> int:
	if not is_instance_valid(_owner):
		return GameplayNetMessage.NO_INPUT
	var spec: GameplayAbilitySpec = _owner.ability_runtime.queries.spec_for_source(definition)
	return spec.input_id if spec != null else GameplayNetMessage.NO_INPUT


func grants() -> Array[GameplayAbilitySpec]:
	var result: Array[GameplayAbilitySpec] = []
	if is_instance_valid(_owner):
		result.assign(_owner.get_ability_specs())
	return result


func deliver_input(spec: GameplayAbilitySpec, pressed: bool) -> void:
	if is_instance_valid(_owner):
		_owner.ability_runtime.remote_input(spec, pressed)


func accept_aim(
	activation: GameplayNetActivationId, aim: GameplayAbilityTargetData, apply: bool
) -> StringName:
	if not is_instance_valid(_owner):
		return GameplayNetCommandPort.REASON_TARGET_UNREACHABLE
	var waiting: GameplayTargetProvider = _owner.ability_runtime.queries.provider_for_activation(activation)
	if waiting == null:
		var anybody_aiming: bool = not _owner.ability_runtime.queries.previewing_providers().is_empty()
		return GameplayNetCommandPort.REASON_ACTIVATION_UNKNOWN if anybody_aiming else GameplayNetCommandPort.REASON_TARGET_UNREACHABLE
	if not waiting.validate_authoritative(aim, _owner):
		return GameplayNetCommandPort.REASON_TARGET_INVALID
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
	event.magnitude = magnitude
	_owner.send_gameplay_event(event)
