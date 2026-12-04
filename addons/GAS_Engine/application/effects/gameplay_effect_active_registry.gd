## Owns active effect membership and all index maintenance.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectActiveRegistry extends RefCounted

var index: GameplayEffectActiveIndex = GameplayEffectActiveIndex.new()
var _ordered: Array[ActiveGameplayEffect] = []


func snapshot() -> Array[ActiveGameplayEffect]:
	return _ordered.duplicate()


## Internal borrowed view, retained for the existing purge/query compatibility API.
func live_view() -> Array[ActiveGameplayEffect]:
	return _ordered


func contains(active: ActiveGameplayEffect) -> bool:
	return active != null and _ordered.has(active)


func size() -> int:
	return _ordered.size()


func append(active: ActiveGameplayEffect) -> void:
	_ordered.append(active)
	index.add(active)


func extract(active: ActiveGameplayEffect) -> int:
	var at: int = _ordered.find(active)
	if at >= 0:
		_ordered.remove_at(at)
		index.drop(active)
	return at


func restore(active: ActiveGameplayEffect, at_index: int) -> void:
	_ordered.insert(clampi(at_index, 0, _ordered.size()), active)
	index.add(active)


func erase(active: ActiveGameplayEffect) -> void:
	_ordered.erase(active)
	index.drop(active)


func clear() -> void:
	_ordered.clear()
	index.clear()
