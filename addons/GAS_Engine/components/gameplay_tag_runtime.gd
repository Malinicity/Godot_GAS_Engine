## Compatibility/application boundary for gameplay tags: resolve authored names
## before asking the pure domain state. All existing public contracts stay here.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayTagRuntime extends RefCounted

enum Change { NONE, ADDED, INCREMENTED, DECREMENTED, REMOVED }

const SEPARATOR: String = GameplayTagFamily.SEPARATOR
var _state: GameplayTagState = GameplayTagState.new()


static func _current(tag: StringName) -> StringName:
	return GameplayTagRedirects.resolve(tag)


static func _change(value: GameplayTagState.Change) -> GameplayTagRuntime.Change:
	match value:
		GameplayTagState.Change.ADDED:
			return Change.ADDED
		GameplayTagState.Change.INCREMENTED:
			return Change.INCREMENTED
		GameplayTagState.Change.DECREMENTED:
			return Change.DECREMENTED
		GameplayTagState.Change.REMOVED:
			return Change.REMOVED
		_:
			return Change.NONE


func add(tag: StringName) -> GameplayTagRuntime.Change:
	if tag == &"":
		return Change.NONE
	return _change(_state.add(_current(tag)))


func remove(tag: StringName) -> GameplayTagRuntime.Change:
	return _change(_state.remove(_current(tag)))


func clear(tag: StringName) -> GameplayTagRuntime.Change:
	return _change(_state.clear(_current(tag)))


func clear_all() -> void:
	_state.clear_all()


func count_exact(tag: StringName) -> int:
	return _state.count_exact(_current(tag))


func count(tag: StringName) -> int:
	return _state.count(_current(tag))


static func ancestors_of(tag: StringName) -> Array[StringName]:
	return GameplayTagFamily.ancestors_of(tag)


func active_tags() -> Array[StringName]:
	return _state.active_tags()


func has_exact(tag: StringName) -> bool:
	return _state.has_exact(_current(tag))


func has(tag: StringName) -> bool:
	return _state.has(_current(tag))


static func tag_set_has(active_tags: Array[StringName], requested_tag: StringName) -> bool:
	return GameplayTagState.tag_set_has(active_tags, _current(requested_tag))


func has_any(tags: Array[StringName]) -> bool:
	for tag: StringName in tags:
		if has(tag):
			return true
	return false


func has_all(tags: Array[StringName]) -> bool:
	for tag: StringName in tags:
		if not has(tag):
			return false
	return true


static func is_descendant_of(candidate: StringName, parent: StringName) -> bool:
	return GameplayTagState.is_descendant_of(candidate, parent)
