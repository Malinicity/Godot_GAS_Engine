## Canonical effect write mode; periodic and instant effects mutate base.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectWritePolicy extends RefCounted


enum Mode { BASE_MUTATION, CONTRIBUTION }


static func mode_for(policy: GameplayEffectTimingState.Policy, period: float) -> GameplayEffectWritePolicy.Mode:
	if policy == GameplayEffectTimingState.Policy.INSTANT or period > 0.0:
		return Mode.BASE_MUTATION
	return Mode.CONTRIBUTION
