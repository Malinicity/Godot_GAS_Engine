## Output contract for live ability rules and activation-owned tags.
## The gate and tag semantics need no concrete scene facade.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityRulePort extends RefCounted


func is_available() -> bool:
	return false


func relationship_verdict(_carried: Array[StringName], _held: GameplayTagRuntime) -> GameplayAbilityActivationVerdict.Code:
	return GameplayAbilityActivationVerdict.Code.NONE


func relationship_queries(_carried: Array[StringName], _blocking: bool) -> Array[GameplayTagQuery]:
	return [] as Array[GameplayTagQuery]


func cost_status(_costs: Array[GameplayAbilityCost], _level: float) -> GameplayResolvedCost.Status:
	return GameplayResolvedCost.Status.INVALID_DEFINITION


func change_owned_tag(_tag: StringName, _grant: bool) -> void:
	pass
