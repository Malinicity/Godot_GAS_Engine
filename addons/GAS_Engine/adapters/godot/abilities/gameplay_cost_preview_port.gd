## Native affordability preview uses the exact resolved effect, not a reconstructed charge.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCostPreviewPort extends GameplayCostPricingPort


func can_afford(_effect: GameplayEffect) -> bool:
	return false
