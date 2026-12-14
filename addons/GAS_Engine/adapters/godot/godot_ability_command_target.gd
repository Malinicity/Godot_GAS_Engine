## Godot adapter for the application command output port.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotAbilityCommandTarget extends GameplayCommandExecutionPort

class NativeActivation extends GameplayCommandExecutionPort.ActivationPayload:
	var context: GameplayAbilityActivationContext = null

class NativeEvent extends GameplayCommandExecutionPort.EventPayload:
	var event: GameplayEventData = null

class NativeTarget extends GameplayCommandExecutionPort.TargetPayload:
	var data: GameplayAbilityTargetData = null


var _owner: AbilitySystemComponent = null


static func capture_activation(context: GameplayAbilityActivationContext) -> NativeActivation:
	if context == null:
		return null
	var payload: NativeActivation = NativeActivation.new()
	payload.context = context.copied()
	return payload if payload.context != null else null


static func capture_event(event: GameplayEventData) -> NativeEvent:
	if event == null:
		return null
	var payload: NativeEvent = NativeEvent.new()
	payload.event = event.copied()
	return payload if payload.event != null else null


static func capture_target(data: GameplayAbilityTargetData) -> NativeTarget:
	if data == null:
		return null
	var payload: NativeTarget = NativeTarget.new()
	payload.data = data.copied()
	return payload if payload.data != null else null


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


func activate_captured(handle: GameplayAbilityHandle, payload: GameplayCommandExecutionPort.ActivationPayload) -> GameplayAbilityActivationReceipt:
	var native: NativeActivation = payload as NativeActivation
	if not is_available() or native == null:
		return null
	return _owner.ability_runtime.try_activate_with(handle, native.context).receipt()


func send_event_captured(payload: GameplayCommandExecutionPort.EventPayload) -> bool:
	var native: NativeEvent = payload as NativeEvent
	return is_available() and native != null and _owner.try_send_gameplay_event(native.event)


func _current_instance(handle: GameplayAbilityHandle, identity: int) -> GameplayAbility:
	if not is_available() or identity <= 0:
		return null
	var spec: GameplayAbilitySpec = _owner.get_ability_spec(handle)
	if spec == null:
		return null
	if is_instance_valid(spec.per_actor_instance) and spec.per_actor_instance.is_activation_current(identity):
		return spec.per_actor_instance
	for instance: GameplayAbility in spec.active_instances:
		if is_instance_valid(instance) and instance.is_activation_current(identity):
			return instance
	return null


func cancel_activation(handle: GameplayAbilityHandle, identity: int) -> bool:
	var instance: GameplayAbility = _current_instance(handle, identity)
	if instance == null or not instance.is_cancellable() or _current_instance(handle, identity) != instance:
		return false
	instance.abort_ability(GameplayAbilityTask.CancelReason.MANUAL)
	return _current_instance(handle, identity) == null


func submit_target_captured(handle: GameplayAbilityHandle, identity: int, payload: GameplayCommandExecutionPort.TargetPayload) -> bool:
	var native: NativeTarget = payload as NativeTarget
	var instance: GameplayAbility = _current_instance(handle, identity)
	if native == null or instance == null:
		return false
	instance.submit_target_data(native.data)
	return true
