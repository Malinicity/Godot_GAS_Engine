## What `AbilityRuntime.try_activate()` answers: whether activation started,
## not whether it will finish. `SUCCESS` means the gates passed and
## `_begin_runtime_activation()` ran - never that `_activate_ability()` will
## return true. A body that later fails or cancels is reported through
## `AbilitySystemComponent.ability_runtime_ended`, not by revisiting this
## result. `ACTIVATION_FAILED` is reserved for a failure before execution
## ever started - the runtime instance could not be created.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityActivationResult extends RefCounted

enum Status {
	SUCCESS = GameplayAbilityActivationReceipt.Status.SUCCESS,
	SPEC_NOT_FOUND = GameplayAbilityActivationReceipt.Status.SPEC_NOT_FOUND,
	ALREADY_ACTIVE = GameplayAbilityActivationReceipt.Status.ALREADY_ACTIVE,
	ON_COOLDOWN = GameplayAbilityActivationReceipt.Status.ON_COOLDOWN,
	BLOCKED_BY_TAGS = GameplayAbilityActivationReceipt.Status.BLOCKED_BY_TAGS,
	MISSING_REQUIRED_TAGS = GameplayAbilityActivationReceipt.Status.MISSING_REQUIRED_TAGS,
	BLOCKED_BY_ACTIVE_ABILITY = GameplayAbilityActivationReceipt.Status.BLOCKED_BY_ACTIVE_ABILITY,
	BLOCKED_EXTERNALLY = GameplayAbilityActivationReceipt.Status.BLOCKED_EXTERNALLY,
	INSUFFICIENT_RESOURCES = GameplayAbilityActivationReceipt.Status.INSUFFICIENT_RESOURCES,
	INVALID_DEFINITION = GameplayAbilityActivationReceipt.Status.INVALID_DEFINITION,
	PENDING_REMOVAL = GameplayAbilityActivationReceipt.Status.PENDING_REMOVAL,
	ACTIVATION_FAILED = GameplayAbilityActivationReceipt.Status.ACTIVATION_FAILED,
}

var status: GameplayAbilityActivationResult.Status = Status.SPEC_NOT_FOUND
var handle: GameplayAbilityHandle = null
## Compatibility view only. A freed instance or a reused actor cannot answer
## for an earlier activation. The result never stores a scene object.
var _instance_id: int = 0
var _receipt: GameplayAbilityActivationReceipt = null
var _completion_scope: GameplayAbilityActivationScope = null

var instance: GameplayAbility:
	get:
		if _instance_id == 0:
			return null
		var candidate: GameplayAbility = instance_from_id(_instance_id) as GameplayAbility
		var expected: int = _receipt.activation_id if _receipt != null else activation_id
		if candidate != null and expected > 0 and candidate.activation_id != expected:
			return null
		return candidate
	set(value):
		_instance_id = value.get_instance_id() if is_instance_valid(value) else 0
## Captured before publication, never read from a reused Node after callbacks.
var activation_id: int = 0


func completion_scope() -> GameplayAbilityActivationScope:
	return _completion_scope


func is_ok() -> bool:
	return status == Status.SUCCESS


## Capture once, before activation/refusal observers are notified.
## Legacy public fields remain writable for existing callers.
func capture_receipt() -> void:
	if _receipt == null:
		_receipt = GameplayAbilityActivationReceipt.new(
			int(status) as GameplayAbilityActivationReceipt.Status, handle, activation_id
		)


func receipt() -> GameplayAbilityActivationReceipt:
	capture_receipt()
	return _receipt
