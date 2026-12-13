## The one physics hit a context payload commonly needs - space kind,
## position, normal, collider - composing GameplayTargetHit rather than
## redeclaring its fields a second time.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayHitContextPayload extends GameplayEffectContextPayload

## A mutable hit value owned by this payload. Application copies detach its
## position and normal while retaining the logical native collider identity.
var hit: GameplayTargetHit = null


func create_application_copy() -> GameplayEffectContextPayload:
	var copy: GameplayHitContextPayload = GameplayHitContextPayload.new()
	copy.hit = hit.copied() if hit != null else null
	return copy
