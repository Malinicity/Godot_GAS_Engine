## Executable counterpart of the direct-target quickstart guide.
## Both scene and script grants use the same activation contract.
## @meta_license: GAS_Engine Community Use License 1.0
class_name QuickStartFireball extends GameplayAbility

## What this takes off a target's health.
@export var damage: float = 30.0

func _activate_ability() -> bool:
	var aimed: GameplayAbilityTargetData = get_activation_target_data()
	if aimed == null or not aimed.has_targets():
		return false

	var paid: AbilityCommitResult = commit_ability()
	if not paid.is_ok():
		return false

	var hit: GameplayTargetApplicationResult = apply_effect_to_targets(_damage_effect(), aimed)
	return hit.applied_count() > 0


## Instant damage writes the base through the target's attribute contract.
func _damage_effect() -> GameplayEffect:
	var how_much: GameplayScalableFloat = GameplayScalableFloat.new()
	how_much.value = -damage

	var magnitude: GameplayScalableMagnitude = GameplayScalableMagnitude.new()
	magnitude.value = how_much

	var modifier: GameplayEffectModifier = GameplayEffectModifier.new()
	modifier.attribute_name = QuickStartAttributes.HEALTH
	modifier.operation = GameplayEffectModifier.Operation.ADD
	modifier.magnitude = magnitude

	var effect: GameplayEffect = GameplayEffect.new()
	effect.policy = GameplayEffect.DurationPolicy.INSTANT
	effect.modifiers = [modifier] as Array[GameplayEffectModifier]
	return effect
