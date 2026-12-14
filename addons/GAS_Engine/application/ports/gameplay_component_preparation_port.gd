## Indexed preparation and compensation capability for one application.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayComponentPreparationPort extends RefCounted


func count() -> int:
	return 0


func prepare_at(_index: int) -> bool:
	return false


func discard_at(_index: int) -> void:
	pass


func prepared_count() -> int:
	return 0


func clear_prepared() -> void:
	pass
