## Semantic admission rules for reversible fixed charges and tag-only cooldowns.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCommitRules extends RefCounted


static func charge_header(
	policy: GameplayEffectTimingState.Policy, component_count: int, silent: bool
) -> bool:
	return policy == GameplayEffectTimingState.Policy.INSTANT and component_count == 0 and silent


static func fixed_debit(amount: float) -> bool:
	return is_finite(amount) and amount <= 0.0


static func cooldown_header(
	has_modifiers: bool, has_tags: bool, components_legal: bool, silent: bool
) -> bool:
	return not has_modifiers and has_tags and components_legal and silent


static func cooldown_duration(
	policy: GameplayEffectTimingState.Policy, seconds: float, turns: int
) -> bool:
	match policy:
		GameplayEffectTimingState.Policy.DURATION:
			return seconds > 0.0
		GameplayEffectTimingState.Policy.TURN_BASED:
			return turns > 0
	return false
