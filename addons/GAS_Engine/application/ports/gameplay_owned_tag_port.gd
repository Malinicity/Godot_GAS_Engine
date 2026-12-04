## Ordered activation-owned tag changes without native query or cost resources.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayOwnedTagPort extends RefCounted


func is_available() -> bool:
	return false


func change_owned_tag(_tag: StringName, _grant: bool) -> void:
	pass


func change_owned_tags(tags: Array[StringName], grant: bool) -> void:
	for tag: StringName in tags:
		if not is_available():
			break
		change_owned_tag(tag, grant)
