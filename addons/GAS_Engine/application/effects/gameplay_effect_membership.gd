## Owns active effect membership and all index maintenance.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectMembership extends RefCounted

var _index: GameplayEffectMembershipIndex = null
var index: GameplayEffectMembershipIndex:
	get:
		return _index
	set(_value):
		pass
var _ordered: Array[GameplayEffectIndexedRow] = []


func _init(indexer: GameplayEffectMembershipIndex = null) -> void:
	_index = indexer if indexer != null else GameplayEffectMembershipIndex.new()


func rows_snapshot() -> Array[GameplayEffectIndexedRow]:
	return _ordered.duplicate()


## Compatibility read view; callers cannot change ordered membership.
func rows_view() -> Array[GameplayEffectIndexedRow]:
	return rows_snapshot()


func contains(active: GameplayEffectIndexedRow) -> bool:
	return active != null and _ordered.has(active)


func size() -> int:
	return _ordered.size()


func append(active: GameplayEffectIndexedRow) -> void:
	if active == null or contains(active):
		return
	_ordered.append(active)
	_index.add(active)


func extract(active: GameplayEffectIndexedRow) -> int:
	var at: int = _ordered.find(active)
	if at >= 0:
		_ordered.remove_at(at)
		_index.drop(active)
	return at


func restore(active: GameplayEffectIndexedRow, at_index: int) -> void:
	if active == null or contains(active):
		return
	_ordered.insert(clampi(at_index, 0, _ordered.size()), active)
	_index.add(active)


func erase(active: GameplayEffectIndexedRow) -> void:
	extract(active)


func clear() -> void:
	_ordered.clear()
	_index.clear()
