## Read-only timing queries over the entity's active effects.
## Seconds and turns remain distinct units.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectTimingQueries extends RefCounted

## The longest remaining duration among effects granting a tag, in seconds,
## for a cooldown sweep in the UI. INF when something grants it with no end -
## an INFINITE effect leaves `time_remaining` at 0.0, which used to read as a
## cooldown that already had rather than one that never expires. Turn-based
## effects are not counted: ask `tag_turns_remaining` for those instead. Nor is
## an inhibited one - `granted_tags` is the receipt uninhibiting puts back, not
## a claim the owner holds them, and reading it alone reported seconds, and
## forever, on a tag `has_tag` denied at that same instant. `state_attached`
## says the receipt is applied; `_is_immune_to` skips inhibited for the same
## reason.
static func tag_duration_remaining(tag: StringName, active_effects: Array[ActiveGameplayEffect]) -> float:
	var longest: float = 0.0
	for effect: ActiveGameplayEffect in active_effects:
		if not effect.state_attached or not effect.granted_tags.has(tag):
			continue
		var policy: GameplayEffect.DurationPolicy = effect.get_effect_def().policy
		if policy == GameplayEffect.DurationPolicy.INFINITE:
			return INF
		if policy == GameplayEffect.DurationPolicy.DURATION and effect.time_remaining > longest:
			longest = effect.time_remaining
	return longest


## The most turns left among turn-based effects granting a tag.
##
## The counterpart to `tag_duration_remaining`, and separate from it because
## turns and seconds are different units: a UI that mixed them would count down
## a three-turn debuff in seconds. Skips inhibited effects on the same grounds.
static func tag_turns_remaining(tag: StringName, active_effects: Array[ActiveGameplayEffect]) -> int:
	var longest: int = 0
	for effect: ActiveGameplayEffect in active_effects:
		if not effect.state_attached or not effect.granted_tags.has(tag) or effect.spec == null:
			continue
		if effect.get_effect_def().policy != GameplayEffect.DurationPolicy.TURN_BASED:
			continue
		longest = maxi(longest, effect.spec.remaining_turns)
	return longest
