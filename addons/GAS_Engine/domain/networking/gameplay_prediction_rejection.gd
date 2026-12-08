## Value-only outcome of one terminal prediction rejection.
## False reversal can mean conflict, already absent, or a failed native operation.
## Unknown cases require reconciliation rather than blind replay.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayPredictionRejection extends RefCounted

var _reversed: int = 0
var _no_change: int = 0
var _unresolved: int = 0
var _entities: Array[int] = []

var reversed_count: int:
	get:
		return _reversed
	set(_value):
		pass
var no_change_count: int:
	get:
		return _no_change
	set(_value):
		pass
var unresolved_count: int:
	get:
		return _unresolved
	set(_value):
		pass


func _init(reversed: int = 0, no_change: int = 0, unresolved: int = 0, entities: Array[int] = []) -> void:
	_reversed = reversed
	_no_change = no_change
	_unresolved = unresolved
	_entities.assign(entities)


func unresolved_entities() -> Array[int]:
	return _entities.duplicate()


func requires_reconciliation() -> bool:
	return _unresolved > 0
