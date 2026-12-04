## Additional evaluation requirements and compatibility profile.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEvaluationReadPort extends GameplayAttributeReadPort


func held_tags() -> Array[StringName]:
	var empty: Array[StringName] = []
	return empty


func matches(_query: GameplayTagQuery) -> bool:
	return false


func channel_folded() -> bool:
	return false
