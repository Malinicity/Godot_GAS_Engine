## Scoped chain iteration. The adapter owns authored child materialization.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectChainPort extends RefCounted


func is_available() -> bool:
	return false


func count() -> int:
	return 0


func admits(_index: int) -> bool:
	return false


func submit(_index: int) -> void:
	pass
