## The result of instantiating and validating an ability scene, held open for
## exactly one transactional operation: commit it into a real grant, or
## discard it and free what it instantiated.
##
## Never held across frames. A prepared grant is built and resolved - one way
## or the other - inside the single call that created it; nothing in this
## addon keeps one waiting for a future decision.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name PreparedAbilityGrant extends GameplayPreparedGrantState


## The scene's own root instance, still unparented. Null when validation
## failed before instantiation produced anything to hold.
var probe: GameplayAbility = null

var definition: GameplayAbilityDefinitionSnapshot = null
var source: GameplayAbilitySource = null

## The single native disposal path for an unconsumed preparation.
func discard() -> void:
	if not consume():
		return
	if is_instance_valid(probe):
		probe.free()
	probe = null
