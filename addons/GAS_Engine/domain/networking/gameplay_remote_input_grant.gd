## Frozen local grant projection for remote input; never serialized.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayRemoteInputGrant extends RefCounted


var _owner: int = 0
var _id: int = 0
var _slot: int = -1
var _security: GameplayNetworkRules.Security = GameplayNetworkRules.Security.SERVER_ONLY
var _direct: bool = false
var _remote_cancel: bool = false


func _init(
	handle: GameplayAbilityHandle, slot: int, security: GameplayNetworkRules.Security,
	direct: bool, remote_cancel: bool
) -> void:
	if handle != null:
		_owner = handle.owner_instance_id
		_id = handle.id
	_slot = slot
	_security = security
	_direct = direct
	_remote_cancel = remote_cancel


func handle() -> GameplayAbilityHandle:
	var result: GameplayAbilityHandle = GameplayAbilityHandle.new()
	result.owner_instance_id = _owner
	result.id = _id
	return result


func permits(pressed: bool) -> bool:
	if not _direct or _owner == 0 or _id == 0:
		return false
	if pressed:
		return GameplayNetworkRules.accepts_remote_start(_security)
	return GameplayNetworkRules.accepts_remote_end(_security, _remote_cancel)


## Ambiguity is refused even if only one candidate would permit input.
static func unique_for_slot(
	candidates: Array[GameplayRemoteInputGrant], slot: int
) -> GameplayRemoteInputGrant:
	if slot < 0:
		return null
	var found: GameplayRemoteInputGrant = null
	for candidate: GameplayRemoteInputGrant in candidates:
		if candidate == null or candidate._slot != slot:
			continue
		if found != null:
			return null
		found = candidate
	return found
