## Recipient-filtered replication reads and authoritative state writes.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayReplicationEntityPort extends RefCounted


func is_available() -> bool:
	return false


func attribute_names() -> Array[StringName]:
	var empty: Array[StringName] = []
	return empty


func base_value(_name: StringName) -> float:
	return 0.0


func current_value(_name: StringName) -> float:
	return 0.0


func tag_names() -> Array[StringName]:
	var empty: Array[StringName] = []
	return empty


func tag_count(_tag: StringName) -> int:
	return 0


func grants() -> Array[GameplayNetGrantReading]:
	var empty: Array[GameplayNetGrantReading] = []
	return empty


func effect_readings() -> Array[GameplayNetEffectState]:
	var empty: Array[GameplayNetEffectState] = []
	return empty


func cue_tags() -> Array[StringName]:
	var empty: Array[StringName] = []
	return empty


## False means the write failed and must not be acknowledged.
func accepts_attribute(_name: StringName) -> bool:
	return false


func write_attribute(
	_name: StringName, _has_base: bool, _base: float, _has_current: bool, _current: float
) -> bool:
	return false


func add_tag(_tag: StringName) -> void:
	pass


func remove_tag(_tag: StringName) -> void:
	pass

## Atomic authoritative write capability. Adapters without this contract refuse
## the batch rather than acknowledging a partially applied reading.
func apply_atomic(
	_state: GameplayNetState, _names: Array[StringName], _desired: Dictionary[StringName, int]
) -> bool:
	return false
