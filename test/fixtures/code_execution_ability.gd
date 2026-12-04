## A pure code-authored PER_EXECUTION ability, with no scene.
## @meta_license: GAS_Engine Community Use License 1.0
extends GameplayAbility


func _init() -> void:
	instancing_policy = InstancingPolicy.PER_EXECUTION
	ability_tags = [&"Ability.CodeExecution"]


func _activate_ability() -> bool:
	return true
