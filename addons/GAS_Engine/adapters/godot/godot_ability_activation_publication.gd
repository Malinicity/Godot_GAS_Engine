## Synchronous Godot publication boundary for grant and activation lifecycle.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotAbilityActivationPublication extends GameplayActivationPublicationPort

var _owner: AbilitySystemComponent = null


func bind(owner: AbilitySystemComponent) -> void:
	_owner = owner


func publish_refused(
	instance_identity: int, handle: GameplayAbilityHandle, error: GameplayAbilityActivationVerdict.Code
) -> void:
	_refuse_instance(_owner, _resolve_instance(instance_identity), handle, error)


func publish_started(handle: GameplayAbilityHandle, instance_identity: int, identity: int) -> void:
	started(_owner, handle, _resolve_instance(instance_identity), identity)


static func refused(
	owner: AbilitySystemComponent, spec: GameplayAbilitySpec,
	handle: GameplayAbilityHandle, error: GameplayAbilityActivationVerdict.Code
) -> void:
	_refuse_instance(owner, spec.per_actor_instance if spec != null else null, handle, error)


static func _refuse_instance(
	owner: AbilitySystemComponent, instance: GameplayAbility,
	handle: GameplayAbilityHandle, error: GameplayAbilityActivationVerdict.Code
) -> void:
	if not is_instance_valid(owner):
		return
	var legacy: AbilityRuntime.ActivationError = int(error) as AbilityRuntime.ActivationError
	refused_legacy(owner, instance, legacy)
	if is_instance_valid(owner):
		owner.ability_activation_failed_with_tag.emit(handle, legacy, AbilityFailureTags.of(legacy))


static func refused_legacy(
	owner: AbilitySystemComponent, instance: GameplayAbility, error: AbilityRuntime.ActivationError
) -> void:
	if is_instance_valid(owner):
		owner.ability_activation_failed.emit(instance if is_instance_valid(instance) else null, error)


static func granted(owner: AbilitySystemComponent, handle: GameplayAbilityHandle) -> void:
	if is_instance_valid(owner):
		owner.ability_granted.emit(handle)


## Keep this synchronous: observers may cancel the activation before its body.
static func started(
	owner: AbilitySystemComponent, handle: GameplayAbilityHandle,
	instance: GameplayAbility, identity: int
) -> void:
	if is_instance_valid(owner) and is_instance_valid(instance) and instance.is_activation_current(identity):
		owner.ability_activated.emit(handle, instance)


static func committed(
	owner: AbilitySystemComponent, handle: GameplayAbilityHandle, result: AbilityCommitResult
) -> void:
	if is_instance_valid(owner):
		owner.ability_committed.emit(handle, result)


static func ended(
	owner: AbilitySystemComponent, handle: GameplayAbilityHandle, instance: GameplayAbility,
	cancelled: bool, reason: GameplayAbilityTask.CancelReason
) -> void:
	if is_instance_valid(owner):
		owner.ability_runtime_ended.emit(handle, instance, cancelled, reason)


func publish_granted(handle: GameplayAbilityHandle) -> void:
	granted(_owner, handle)


func publish_legacy_refusal(instance_identity: int, error: GameplayAbilityActivationVerdict.Code) -> void:
	refused_legacy(_owner, _resolve_instance(instance_identity), int(error) as AbilityRuntime.ActivationError)


## Local callback identity only. No network or persistent identity is derived here.
static func _resolve_instance(identity: int) -> GameplayAbility:
	if identity == 0 or not is_instance_id_valid(identity):
		return null
	return instance_from_id(identity) as GameplayAbility
