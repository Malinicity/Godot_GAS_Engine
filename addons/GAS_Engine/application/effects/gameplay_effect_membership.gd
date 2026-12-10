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
## Dictionary insertion order is authoritative. Ordinary retirement erases
## identity directly; only transactional extraction needs a rollback position.
var _ordered: Dictionary[GameplayEffectIndexedRow, bool] = {}


func _init(indexer: GameplayEffectMembershipIndex = null) -> void:
	_index = indexer if indexer != null else GameplayEffectMembershipIndex.new()


func rows_snapshot() -> Array[GameplayEffectIndexedRow]:
	var detached: Array[GameplayEffectIndexedRow] = []
	detached.assign(_ordered.keys())
	return detached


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
	_ordered[active] = true
	_index.add(active)


func extract(active: GameplayEffectIndexedRow) -> int:
	if not contains(active):
		return -1
	var at: int = _ordered.keys().find(active)
	erase(active)
	return at


func restore(active: GameplayEffectIndexedRow, at_index: int) -> void:
	if active == null or contains(active):
		return
	# Rollback alone pays for reconstructing exact insertion order.
	var rows: Array[GameplayEffectIndexedRow] = rows_snapshot()
	rows.insert(clampi(at_index, 0, rows.size()), active)
	_ordered.clear()
	for row: GameplayEffectIndexedRow in rows:
		_ordered[row] = true
	_index.add(active)


func erase(active: GameplayEffectIndexedRow) -> void:
	if active != null and _ordered.erase(active):
		_index.drop(active)


func clear() -> void:
	_ordered.clear()
	_index.clear()
