## Typed Godot view of the semantic membership index.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectActiveIndex extends GameplayEffectMembershipIndex


func stack_candidates(spec: GameplayEffectSpec) -> Array[ActiveGameplayEffect]:
	if spec == null or spec.effect_def == null:
		var empty: Array[ActiveGameplayEffect] = []
		return empty
	return native_rows(stack_rows(spec.stack_identity()))


func requirement_dependents(tag: StringName) -> Array[ActiveGameplayEffect]:
	return native_rows(requirement_rows(tag))


func immunities() -> Array[ActiveGameplayEffect]:
	return native_rows(immunity_rows())


static func native_rows(rows: Array[GameplayEffectIndexedRow]) -> Array[ActiveGameplayEffect]:
	var found: Array[ActiveGameplayEffect] = []
	for row: GameplayEffectIndexedRow in rows:
		var active: ActiveGameplayEffect = row as ActiveGameplayEffect
		if active != null:
			found.append(active)
	return found
