## Native authoring bridge for authored effect queries and materialized children.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNativeChainDelivery extends RefCounted

func is_available() -> bool:
	return false


## Default generation supports isolated test/extension ports without an ASC.
func generation() -> int:
	return 0


func accepts_generation(epoch: int) -> bool:
	return is_available() and generation() == epoch


func target_matches(_query: GameplayTagQuery) -> bool:
	return false


func source_matches(_spec: GameplayEffectSpec, _query: GameplayTagQuery) -> bool:
	return false


func submit(_spec: GameplayEffectSpec) -> void:
	pass
