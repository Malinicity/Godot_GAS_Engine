## Compatibility/application boundary for gameplay tags: resolve authored names
## before asking the pure domain state. All existing public contracts stay here.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayTagRuntime extends RefCounted

## Preserve the public enum and take each value from the canonical domain.
enum Change {
	NONE = GameplayTagState.Change.NONE,
	ADDED = GameplayTagState.Change.ADDED,
	INCREMENTED = GameplayTagState.Change.INCREMENTED,
	DECREMENTED = GameplayTagState.Change.DECREMENTED,
	REMOVED = GameplayTagState.Change.REMOVED,
}

const SEPARATOR: String = GameplayTagFamily.SEPARATOR
var _state: GameplayTagState = GameplayTagState.new()


static func _current(tag: StringName) -> StringName:
	return GameplayTagRedirects.resolve(tag)


func add(tag: StringName) -> GameplayTagRuntime.Change:
	if tag == &"":
		return Change.NONE
	return int(_state.add(_current(tag))) as GameplayTagRuntime.Change


func remove(tag: StringName) -> GameplayTagRuntime.Change:
	return int(_state.remove(_current(tag))) as GameplayTagRuntime.Change


func clear(tag: StringName) -> GameplayTagRuntime.Change:
	return int(_state.clear(_current(tag))) as GameplayTagRuntime.Change


func clear_all() -> void:
	_state.clear_all()


func receipt_identity() -> GameplayTagState.ReceiptIdentity:
	return _state.receipt_identity()


func revision() -> int:
	return _state.revision()


func invalidate_receipts() -> void:
	_state.invalidate_receipts()


## Native mutation only. Callers publish these receipts after the full batch.
func change_one(tag: StringName, adding: bool) -> GameplayTagState.ChangeReceipt:
	var receipt: GameplayTagState.ChangeReceipt = GameplayTagState.ChangeReceipt.new()
	receipt.tag = tag
	receipt.change = int(add(tag) if adding else remove(tag)) as GameplayTagState.Change
	receipt.count_after = count_exact(tag)
	for ancestor: StringName in ancestors_of(tag):
		receipt.ancestors[ancestor] = count(ancestor)
	return receipt


func stage_exact_count(tag: StringName, wanted: int) -> Array[GameplayTagState.ChangeReceipt]:
	var changes: Array[GameplayTagState.ChangeReceipt] = []
	if tag == &"" or wanted < 0:
		return changes
	var held: int = count_exact(tag)
	while held != wanted:
		var receipt: GameplayTagState.ChangeReceipt = change_one(tag, held < wanted)
		if receipt.change == GameplayTagState.Change.NONE:
			break
		changes.append(receipt)
		held = receipt.count_after
	return changes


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
