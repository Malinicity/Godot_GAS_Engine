## Semantic effect timing and attachment state. Native rows supply the authored policy and turn reading.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectTimingState extends RefCounted


enum Policy { INSTANT, DURATION, INFINITE, TURN_BASED }

## The logical receipt of tags this effect grants - kept even while
## inhibited. Whether it is actually applied to the tag runtime right now is
## `state_attached`, owned by GameplayEffectInhibitionRuntime alone.
var granted_tags: Array[StringName] = []
## Whether `granted_tags`/`contributed_modifiers` are currently applied to
## the tag runtime/aggregator. False exactly when `inhibited` is true, plus
## the brief window during removal after they have been dropped but before
## the receipt itself is cleared.
var state_attached: bool = true
## Seconds left, for a DURATION effect.
var time_remaining: float = 0.0


func duration_policy() -> GameplayEffectTimingState.Policy:
	return Policy.INSTANT


func turns_remaining() -> int:
	return 0
