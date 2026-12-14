## One ability a GameplayEffectGrantAbilitiesComponent grants while its effect
## is active.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectAbilityGrant extends Resource

## What happens to the granted spec when the granting effect is removed.
enum RemovalPolicy {
	CANCEL_AND_REMOVE_ON_EFFECT_END,  # Cancel a running activation and retire immediately.
	REMOVE_ON_ACTIVE_END,             # No new activations; retire once none is running.
	KEEP_AFTER_EFFECT_END,            # Never retired by this effect ending.
}

@export var ability_scene: PackedScene = null
@export var ability_script: GDScript = null

## Resolved against the granting spec's level. Null defaults to that level
## unscaled.
@export var level: GameplayScalableFloat = null

@export var input_id: int = -1
@export var removal_policy: GameplayEffectAbilityGrant.RemovalPolicy = RemovalPolicy.CANCEL_AND_REMOVE_ON_EFFECT_END

## Captured grants describe the state owned by an active stack.
static func same_definition(left: GameplayEffectAbilityGrant, right: GameplayEffectAbilityGrant) -> bool:
	if left == right:
		return true
	if left == null or right == null or left.get_script() != right.get_script():
		return false
	if left.get_script() != load("res://addons/GAS_Engine/effects/gameplay_effect_ability_grant.gd"):
		return false
	return (
		left.ability_scene == right.ability_scene and left.ability_script == right.ability_script and left.input_id == right.input_id
		and left.removal_policy == right.removal_policy
		and GameplayScalableFloat.same_definition(left.level, right.level)
	)
