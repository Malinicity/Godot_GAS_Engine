## Godot adapter for the application command output port.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotAbilityCommandTarget extends GameplayCommandExecutionPort

var _owner: AbilitySystemComponent = null


func bind(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner) and _owner.can_accept_gameplay()


func entity_identity() -> int:
	return _owner.get_instance_id() if is_available() else 0


func activate(handle: GameplayAbilityHandle) -> GameplayAbilityActivationReceipt:
	if not is_available():
		return null
	var result: GameplayAbilityActivationResult = _owner.try_activate_ability_handle(handle)
	return result.receipt()


func retire(handle: GameplayAbilityHandle, policy: GameplayCommandExecutionPort.Retirement) -> bool:
	if not is_available():
		return false
	var removal: AbilityRuntime.AbilityRemovalPolicy = (
		AbilityRuntime.AbilityRemovalPolicy.AFTER_ACTIVE_END
		if policy == GameplayCommandExecutionPort.Retirement.AFTER_ACTIVE_END
		else AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY
	)
	return _owner.remove_ability_handle(handle, removal)


func send_self_event(tag: StringName, magnitude: float) -> bool:
	if not is_available():
		return false
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = tag
	event.magnitude = magnitude
	event.instigator = _owner.get_effect_target()
	event.target = event.instigator
	return _owner.try_send_gameplay_event(event)
