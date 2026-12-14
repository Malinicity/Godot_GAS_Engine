## Native typed compatibility view over one semantic ordered membership and index.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectActiveRegistry extends RefCounted

var _membership: GameplayEffectMembership = GameplayEffectMembership.new(GameplayEffectActiveIndex.new())

var index: GameplayEffectActiveIndex:
	get:
		return _membership.index as GameplayEffectActiveIndex


func snapshot() -> Array[ActiveGameplayEffect]:
	return GameplayEffectActiveIndex.native_rows(_membership.rows_view())


## Compatibility read view; typed projection cannot mutate membership.
func live_view() -> Array[ActiveGameplayEffect]:
	return snapshot()


func contains(active: ActiveGameplayEffect) -> bool:
	return _membership.contains(active)


func size() -> int:
	return _membership.size()


func append(active: ActiveGameplayEffect) -> void:
	_membership.append(active)


func extract(active: ActiveGameplayEffect) -> int:
	return _membership.extract(active)


func restore(active: ActiveGameplayEffect, at_index: int) -> void:
	_membership.restore(active, at_index)


func erase(active: ActiveGameplayEffect) -> void:
	_membership.erase(active)


func clear() -> void:
	_membership.clear()
