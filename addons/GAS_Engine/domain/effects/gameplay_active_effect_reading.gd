## Detached consumer values; never authoritative runtime state.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayActiveEffectReading extends RefCounted

var handle: GameplayEffectHandle = null
var level: float = 0.0
var stack_count: int = 1
var inhibited: bool = false
var time_remaining: float = 0.0
var remaining_turns: int = 0
var granted_tags: Array[StringName] = []
