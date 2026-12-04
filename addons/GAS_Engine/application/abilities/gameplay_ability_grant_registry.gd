## Entity-local grant identity and ordered membership.
## The coordinator owns activation and retirement; the registry owns neither.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityGrantRegistry extends RefCounted

var _owner_identity: int = 0
var _next_id: int = 1
var _closed: bool = false
var _ordered: Array[GameplayAbilitySpec] = []
var _by_id: Dictionary[int, GameplayAbilitySpec] = {}


func bind_owner(identity: int) -> void:
	if not _closed and _owner_identity == 0:
		_owner_identity = identity


func issue_handle() -> GameplayAbilityHandle:
	var handle: GameplayAbilityHandle = GameplayAbilityHandle.new()
	if _closed or _owner_identity == 0:
		return handle
	handle.owner_instance_id = _owner_identity
	handle.id = _next_id
	_next_id += 1
	return handle


func _owns(handle: GameplayAbilityHandle) -> bool:
	return not _closed and handle != null and handle.is_valid() and handle.owner_instance_id == _owner_identity


func register(spec: GameplayAbilitySpec) -> bool:
	if spec == null or not _owns(spec.handle) or _by_id.has(spec.handle.id):
		return false
	_ordered.append(spec)
	_by_id[spec.handle.id] = spec
	return true


func forget(spec: GameplayAbilitySpec) -> void:
	if spec != null and resolve(spec.handle) == spec:
		_ordered.erase(spec)
		_by_id.erase(spec.handle.id)


func resolve(handle: GameplayAbilityHandle) -> GameplayAbilitySpec:
	return _by_id.get(handle.id) if _owns(handle) else null


func contains(spec: GameplayAbilitySpec) -> bool:
	return _ordered.has(spec)


func snapshot() -> Array[GameplayAbilitySpec]:
	return _ordered.duplicate()


## Reset membership without recycling any identity.
func clear() -> void:
	_ordered.clear()
	_by_id.clear()


func close() -> void:
	clear()
	_closed = true
	_owner_identity = 0
