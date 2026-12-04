## Shared component callback identity and compatibility context.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectComponentContext extends RefCounted

var spec: GameplayEffectSpec = null
var active_effect: ActiveGameplayEffect = null
var target_asc: AbilitySystemComponent = null
var target_port: GameplayEffectComponentTargetPort = null
var component_index: int = -1
var component_state: GameplayEffectComponentState = null


func target_access() -> GameplayEffectComponentTargetPort:
	return target_port if target_port != null else GodotEffectComponentTarget.new(target_asc if is_instance_valid(target_asc) else null)
