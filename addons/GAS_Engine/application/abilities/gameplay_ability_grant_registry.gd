## Entity-local grant identity and ordered membership.
## The coordinator owns activation and retirement; the registry owns neither.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityGrantRegistry extends RefCounted

var _identities: GameplayEntityIdentitySequence = GameplayEntityIdentitySequence.new()
## Dictionary keys preserve insertion order; identity membership and retirement
## no longer shift or scan the ordered array.
var _ordered: Dictionary[GameplayAbilityGrantState, bool] = {}
var _by_id: Dictionary[int, GameplayAbilityGrantState] = {}


func bind_owner(identity: int) -> void:
	_identities.bind_owner(identity)


func issue_handle() -> GameplayAbilityHandle:
	var handle: GameplayAbilityHandle = GameplayAbilityHandle.new()
	handle.owner_instance_id = _identities.owner_identity()
	handle.id = _identities.issue()
	return handle


func _owns(handle: GameplayAbilityHandle) -> bool:
	return handle != null and _identities.owns(handle.owner_instance_id, handle.id)


func register(spec: GameplayAbilityGrantState) -> bool:
	if spec == null or not _owns(spec.handle) or _by_id.has(spec.handle.id) or _ordered.has(spec):
		return false
	_ordered[spec] = true
	_by_id[spec.handle.id] = spec
	return true


func forget(spec: GameplayAbilityGrantState) -> void:
	if spec != null and resolve(spec.handle) == spec:
		_ordered.erase(spec)
		_by_id.erase(spec.handle.id)


func resolve(handle: GameplayAbilityHandle) -> GameplayAbilityGrantState:
	return _by_id.get(handle.id) if _owns(handle) else null


func contains(spec: GameplayAbilityGrantState) -> bool:
	return _ordered.has(spec)


func snapshot() -> Array[GameplayAbilityGrantState]:
	var detached: Array[GameplayAbilityGrantState] = []
	detached.assign(_ordered.keys())
	return detached


## Reset membership without recycling any identity.
func clear() -> void:
	_ordered.clear()
	_by_id.clear()


func close() -> void:
	clear()
	_identities.close()
