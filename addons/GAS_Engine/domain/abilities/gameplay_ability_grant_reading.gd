## Detached consumer values; never authoritative runtime state.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityGrantReading extends RefCounted

var handle: GameplayAbilityHandle = null
var level: float = 1.0
var input_id: int = -1
var input_action: StringName = &""
var dynamic_tags: Array[StringName] = []
var active_count: int = 0
var pending_remove: bool = false
