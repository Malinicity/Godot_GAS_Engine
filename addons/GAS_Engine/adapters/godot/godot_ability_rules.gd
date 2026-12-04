## Scene-facing implementation; relationship edits are read live, not cached.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotAbilityRules extends GameplayAbilityRulePort

var _owner: AbilitySystemComponent = null


func bind(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner)


func relationship_verdict(carried: Array[StringName], held: GameplayTagRuntime) -> GameplayAbilityActivationVerdict.Code:
	if not is_available() or _owner.ability_tag_relationships == null:
		return GameplayAbilityActivationVerdict.Code.NONE
	return _owner.ability_tag_relationships.verdict_for(carried, held)


func relationship_queries(carried: Array[StringName], blocking: bool) -> Array[GameplayTagQuery]:
	if not is_available() or _owner.ability_tag_relationships == null:
		var empty: Array[GameplayTagQuery] = []
		return empty
	var table: GameplayAbilityTagRelationships = _owner.ability_tag_relationships
	return table.blocks_for(carried) if blocking else table.cancels_for(carried)


func cost_status(costs: Array[GameplayAbilityCost], level: float) -> GameplayResolvedCost.Status:
	if not is_available():
		return GameplayResolvedCost.Status.INVALID_DEFINITION
	return GameplayAbilityCostResolver.resolve(costs, _owner, level).status


func change_owned_tag(tag: StringName, grant: bool) -> void:
	if not is_available():
		return
	if grant:
		_owner.add_tag(tag)
	else:
		_owner.remove_tag(tag)
