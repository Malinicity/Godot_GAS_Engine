## Issues and resolves GameplayEffectHandle identities, and answers
## GameplayEffectQuery lookups over a runtime's active effects.
##
## Split out of GameplayEffectRuntime the same way GameplayLiveMagnitudeRegistry
## and GameplayEffectComponentRuntime are: a focused collaborator, composed
## into the parent rather than folded inside it. Owns no active-effect
## registry of its own - `find`/`count` are asked against the array the
## runtime already keeps.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectHandleRegistry extends RefCounted

var tags: GameplayTagRuntime = null
var _identities: GameplayEntityIdentitySequence = GameplayEntityIdentitySequence.new()

var _by_id: Dictionary[int, ActiveGameplayEffect] = {}


func new_handle() -> GameplayEffectHandle:
	var handle: GameplayEffectHandle = GameplayEffectHandle.new()
	handle.owner_instance_id = _identities.owner_identity()
	handle.id = _identities.issue()
	handle.seal_identity()
	return handle


func register(active: ActiveGameplayEffect) -> void:
	if active != null and _owns(active.handle) and not _by_id.has(active.handle.id):
		if active.claim_identity(get_instance_id()):
			_by_id[active.handle.id] = active


func forget(active: ActiveGameplayEffect) -> void:
	if active != null and _owns(active.handle) and resolve(active.handle) == active:
		_by_id.erase(active.handle.id)


## Never resolves a handle from another ASC, even one that happens to share
## the same numeric id - owner_instance_id is checked first.
func resolve(handle: GameplayEffectHandle) -> ActiveGameplayEffect:
	if not _owns(handle):
		return null
	return _by_id.get(handle.id)


func find(query: GameplayEffectQuery, active_effects: Array[ActiveGameplayEffect]) -> Array[ActiveGameplayEffect]:
	var matched: Array[ActiveGameplayEffect] = []
	for active: ActiveGameplayEffect in active_effects:
		if query == null or query.matches_with_tags(active, tags):
			matched.append(active)
	return matched


func find_handles(query: GameplayEffectQuery, active_effects: Array[ActiveGameplayEffect]) -> Array[GameplayEffectHandle]:
	var found: Array[GameplayEffectHandle] = []
	# Custom queries may invoke callbacks; retain the separate matching phase.
	var matched: Array[ActiveGameplayEffect] = active_effects if query == null else find(query, active_effects)
	for active: ActiveGameplayEffect in matched:
		found.append(active.handle)
	return found


func count(query: GameplayEffectQuery, active_effects: Array[ActiveGameplayEffect]) -> int:
	if query == null:
		return active_effects.size()
	var matched: int = 0
	for active: ActiveGameplayEffect in active_effects:
		if query.matches_with_tags(active, tags):
			matched += 1
	return matched


func duration_remaining(handle: GameplayEffectHandle) -> float:
	var active: ActiveGameplayEffect = resolve(handle)
	if active == null:
		return 0.0
	var policy: GameplayEffectTimingState.Policy = active.duration_policy()
	if policy == GameplayEffectTimingState.Policy.INFINITE:
		return INF
	if policy == GameplayEffectTimingState.Policy.DURATION:
		return active.time_remaining
	return 0.0


func turns_remaining(handle: GameplayEffectHandle) -> int:
	var active: ActiveGameplayEffect = resolve(handle)
	if active == null or active.spec == null:
		return 0
	if active.duration_policy() != GameplayEffectTimingState.Policy.TURN_BASED:
		return 0
	return active.spec.remaining_turns


func bind_owner(identity: int) -> void:
	_identities.bind_owner(identity)


func _owns(handle: GameplayEffectHandle) -> bool:
	return handle != null and _identities.owns(handle.owner_instance_id, handle.id)


func close() -> void:
	_identities.close()
	_by_id.clear()
	tags = null
