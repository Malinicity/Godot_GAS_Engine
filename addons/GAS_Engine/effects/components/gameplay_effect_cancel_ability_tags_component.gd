## When this effect applies, cancels every running ability whose effective
## tags match `query`.
##
## Delegates to AbilityRuntime.cancel_matching_query() - the one cancellation
## algorithm, shared with a successful activation's own
## GameplayAbility.cancel_abilities_query and the legacy cancel_with_tags().
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectCancelAbilityTagsComponent extends GameplayEffectComponent

@export var query: GameplayTagQuery = null


func on_effect_applied(context: GameplayEffectComponentRuntimeContext) -> void:
	context.target_access().cancel_matching(query)
