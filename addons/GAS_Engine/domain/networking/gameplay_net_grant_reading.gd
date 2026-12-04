## A named grant as seen by replication, without an authored instance.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetGrantReading extends RefCounted


var _definition_id: int = 0
var _running: bool = false


func _init(definition_id: int, running: bool) -> void:
	_definition_id = definition_id
	_running = running


func definition_id() -> int:
	return _definition_id


func is_running() -> bool:
	return _running
