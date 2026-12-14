## Immutable observational activation outcome, independent of the running scene.
## Handle reads reconstruct an independent value; no runtime object is retained.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityActivationReceipt extends RefCounted

enum Status {
	SUCCESS,
	SPEC_NOT_FOUND,
	ALREADY_ACTIVE,
	ON_COOLDOWN,
	BLOCKED_BY_TAGS,
	MISSING_REQUIRED_TAGS,
	BLOCKED_BY_ACTIVE_ABILITY,
	BLOCKED_EXTERNALLY,
	INSUFFICIENT_RESOURCES,
	INVALID_DEFINITION,
	PENDING_REMOVAL,
	ACTIVATION_FAILED,
}

var _status: GameplayAbilityActivationReceipt.Status = Status.SPEC_NOT_FOUND
var _has_handle: bool = false
var _owner_id: int = 0
var _grant_id: int = 0
var _activation_id: int = 0

var status: GameplayAbilityActivationReceipt.Status:
	get:
		return _status
	set(_value):
		pass

var activation_id: int:
	get:
		return _activation_id
	set(_value):
		pass

var handle: GameplayAbilityHandle:
	get:
		if not _has_handle:
			return null
		var copied: GameplayAbilityHandle = GameplayAbilityHandle.new()
		copied.owner_instance_id = _owner_id
		copied.id = _grant_id
		return copied
	set(_value):
		pass


func _init(
	in_status: GameplayAbilityActivationReceipt.Status,
	in_handle: GameplayAbilityHandle,
	in_activation_id: int
) -> void:
	_status = in_status
	_has_handle = in_handle != null
	if _has_handle:
		_owner_id = in_handle.owner_instance_id
		_grant_id = in_handle.id
	_activation_id = in_activation_id


func is_ok() -> bool:
	return _status == Status.SUCCESS
