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
var _owner_identity: int = 0
var _closed: bool = false

var _by_id: Dictionary[int, ActiveGameplayEffect] = {}
var _next_id: int = 1


func new_handle() -> GameplayEffectHandle:
	var handle: GameplayEffectHandle = GameplayEffectHandle.new()
	if _closed or _owner_identity == 0:
		return handle
	handle.owner_instance_id = _owner_identity
	handle.id = _next_id
	_next_id += 1
	return handle


func register(active: ActiveGameplayEffect) -> void:
	if active != null and _owns(active.handle) and not _by_id.has(active.handle.id):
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
	for active: ActiveGameplayEffect in find(query, active_effects):
		found.append(active.handle)
	return found


func count(query: GameplayEffectQuery, active_effects: Array[ActiveGameplayEffect]) -> int:
	return find(query, active_effects).size()


func duration_remaining(handle: GameplayEffectHandle) -> float:
	var active: ActiveGameplayEffect = resolve(handle)
	if active == null:
		return 0.0
	var policy: GameplayEffect.DurationPolicy = active.get_effect_def().policy
	if policy == GameplayEffect.DurationPolicy.INFINITE:
		return INF
	if policy == GameplayEffect.DurationPolicy.DURATION:
		return active.time_remaining
	return 0.0


func turns_remaining(handle: GameplayEffectHandle) -> int:
	var active: ActiveGameplayEffect = resolve(handle)
	if active == null or active.spec == null:
		return 0
	if active.get_effect_def().policy != GameplayEffect.DurationPolicy.TURN_BASED:
		return 0
	return active.spec.remaining_turns


func bind_owner(identity: int) -> void:
	if not _closed and _owner_identity == 0:
		_owner_identity = identity


func _owns(handle: GameplayEffectHandle) -> bool:
	return not _closed and handle != null and handle.is_valid() and handle.owner_instance_id == _owner_identity


func close() -> void:
	_closed = true
	_owner_identity = 0
	_by_id.clear()
	tags = null
