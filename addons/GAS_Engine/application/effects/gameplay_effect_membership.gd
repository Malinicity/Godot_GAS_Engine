## Owns active effect membership and all index maintenance.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectMembership extends RefCounted

var index: GameplayEffectMembershipIndex = null
var _ordered: Array[GameplayEffectIndexedRow] = []


func _init(indexer: GameplayEffectMembershipIndex = null) -> void:
	index = indexer if indexer != null else GameplayEffectMembershipIndex.new()


func rows_snapshot() -> Array[GameplayEffectIndexedRow]:
	return _ordered.duplicate()


## Internal borrowed view, retained for the existing purge/query compatibility API.
func rows_view() -> Array[GameplayEffectIndexedRow]:
	return _ordered


func contains(active: GameplayEffectIndexedRow) -> bool:
	return active != null and _ordered.has(active)


func size() -> int:
	return _ordered.size()


func append(active: GameplayEffectIndexedRow) -> void:
	_ordered.append(active)
	index.add(active)


func extract(active: GameplayEffectIndexedRow) -> int:
	var at: int = _ordered.find(active)
	if at >= 0:
		_ordered.remove_at(at)
		index.drop(active)
	return at


func restore(active: GameplayEffectIndexedRow, at_index: int) -> void:
	_ordered.insert(clampi(at_index, 0, _ordered.size()), active)
	index.add(active)


func erase(active: GameplayEffectIndexedRow) -> void:
	_ordered.erase(active)
	index.drop(active)


func clear() -> void:
	_ordered.clear()
	index.clear()
