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
var _policy_members: Dictionary[int, Dictionary] = {}


func bind_owner(identity: int) -> void:
	_identities.bind_owner(identity)


func issue_handle() -> GameplayAbilityHandle:
	var handle: GameplayAbilityHandle = GameplayAbilityHandle.new()
	handle.owner_instance_id = _identities.owner_identity()
	handle.id = _identities.issue()
	handle.seal_identity()
	return handle


func _owns(handle: GameplayAbilityHandle) -> bool:
	return handle != null and _identities.owns(handle.owner_instance_id, handle.id)


func register(spec: GameplayAbilityGrantState) -> bool:
	if spec == null or not _owns(spec.handle) or _by_id.has(spec.handle.id) or _ordered.has(spec):
		return false
	if not spec.claim_identity(get_instance_id()):
		return false
	_ordered[spec] = true
	_by_id[spec.handle.id] = spec
	_file_policy(spec)
	spec.policy_membership_changed.connect(_rebuild_policy_index)
	return true


func forget(spec: GameplayAbilityGrantState) -> void:
	if spec != null and resolve(spec.handle) == spec:
		_ordered.erase(spec)
		_by_id.erase(spec.handle.id)
		for flag: int in _policy_members.keys():
			var bucket: Dictionary = _policy_members[flag]
			bucket.erase(spec)
			if bucket.is_empty():
				_policy_members.erase(flag)
		if spec.policy_membership_changed.is_connected(_rebuild_policy_index):
			spec.policy_membership_changed.disconnect(_rebuild_policy_index)
		spec.release_identity(get_instance_id())


func resolve(handle: GameplayAbilityHandle) -> GameplayAbilityGrantState:
	return _by_id.get(handle.id) if _owns(handle) else null


func contains(spec: GameplayAbilityGrantState) -> bool:
	return _ordered.has(spec)


func snapshot() -> Array[GameplayAbilityGrantState]:
	var detached: Array[GameplayAbilityGrantState] = []
	detached.assign(_ordered.keys())
	return detached


## No snapshot is needed when neither the indexed nor conservative cohort exists.
func has_policy_candidates(flag: GameplayAbilityGrantState.PolicyMembership) -> bool:
	return _policy_members.has(int(flag)) or _policy_members.has(GameplayAbilityGrantState.PolicyMembership.UNCLASSIFIED)


## An ordered snapshot of only the grants that can answer this policy.
## Unsealed authoring/test definitions are conservatively included; a mutable
## definition cannot make an eligible grant invisible to a lookup.
func policy_snapshot(flag: GameplayAbilityGrantState.PolicyMembership) -> Array[GameplayAbilityGrantState]:
	var result: Array[GameplayAbilityGrantState] = []
	var selected: Dictionary = _policy_members.get(int(flag), {})
	var uncertain: Dictionary = _policy_members.get(GameplayAbilityGrantState.PolicyMembership.UNCLASSIFIED, {})
	if uncertain.is_empty():
		result.assign(selected.keys())
		return result
	for spec: GameplayAbilityGrantState in _ordered:
		if selected.has(spec) or uncertain.has(spec):
			result.append(spec)
	return result


func _file_policy(spec: GameplayAbilityGrantState) -> void:
	var flags: int = spec.policy_membership_flags()
	if flags == 0:
		return
	for flag: int in [
		GameplayAbilityGrantState.PolicyMembership.PASSIVE,
		GameplayAbilityGrantState.PolicyMembership.OWNED_TAG_ADDED,
		GameplayAbilityGrantState.PolicyMembership.OWNED_TAG_PRESENT,
		GameplayAbilityGrantState.PolicyMembership.UNCLASSIFIED,
	]:
		if (flags & flag) != 0:
			var bucket: Dictionary = _policy_members.get(flag, {})
			bucket[spec] = true
			_policy_members[flag] = bucket


## Replacing a spec's definition is rare, but must retain registration order.
## Rebuild only on that explicit transition, never on a hot-path lookup.
func _rebuild_policy_index() -> void:
	_policy_members.clear()
	for spec: GameplayAbilityGrantState in _ordered:
		_file_policy(spec)


## Reset membership without recycling any identity.
func clear() -> void:
	for spec: GameplayAbilityGrantState in _ordered:
		if spec.policy_membership_changed.is_connected(_rebuild_policy_index):
			spec.policy_membership_changed.disconnect(_rebuild_policy_index)
		spec.release_identity(get_instance_id())
	_ordered.clear()
	_by_id.clear()
	_policy_members.clear()


func close() -> void:
	clear()
	_identities.close()
