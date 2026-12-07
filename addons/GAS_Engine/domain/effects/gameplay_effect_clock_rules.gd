## Value-only authored clock policy, captured once per active effect.
## Runtime remaining duration and period remain separate, mutable spec values.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectClockRules extends RefCounted

enum Inhibition { SKIP_MISSED_TICKS, EXECUTE_IMMEDIATELY_ON_UNINHIBIT, RESET_PERIOD_ON_UNINHIBIT }

var _policy: GameplayEffectTimingState.Policy
var _turn_start: bool
var _turns: int
var _inhibition: GameplayEffectClockRules.Inhibition


func _init(
	initial_policy: GameplayEffectTimingState.Policy = GameplayEffectTimingState.Policy.INSTANT,
	turn_start: bool = true, turns: int = 1,
	inhibition: GameplayEffectClockRules.Inhibition = Inhibition.SKIP_MISSED_TICKS
) -> void:
	_policy = initial_policy
	_turn_start = turn_start
	_turns = turns
	_inhibition = inhibition


func policy() -> GameplayEffectTimingState.Policy:
	return _policy


func ticks_on_turn_start() -> bool:
	return _turn_start


func initial_turns() -> int:
	return _turns


func inhibition_policy() -> GameplayEffectClockRules.Inhibition:
	return _inhibition
