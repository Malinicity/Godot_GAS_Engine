## Resolves world state for the chained-effect use case.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectChainDelivery extends GameplayNativeChainDelivery

var _owner: AbilitySystemComponent = null


func bind(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner)


func generation() -> int:
	return _owner.effects.generation() if is_available() else -1


func accepts_generation(epoch: int) -> bool:
	return is_available() and _owner.effects.accepts_generation(epoch)


func target_matches(query: GameplayTagQuery) -> bool:
	return is_available() and query.matches_runtime(_owner.tags)


func source_matches(spec: GameplayEffectSpec, query: GameplayTagQuery) -> bool:
	return is_instance_valid(spec.source_asc) and query.matches_runtime(spec.source_asc.tags)


func submit(spec: GameplayEffectSpec) -> void:
	if is_available():
		_owner.apply_effect_spec_result(spec)
