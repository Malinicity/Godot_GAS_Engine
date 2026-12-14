## Scene-facing compatibility API for event delivery and effect-event construction.
## Dispatch policy lives in the application layer; the composition root binds
## the delivery port. Existing class name and resource path are retained.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEventRuntime extends RefCounted

var delivery: GodotGameplayEventDelivery = null
var ingress: GameplayIngressLedger = null


func dispatch(
	event: GameplayEventData, specs: Array[GameplayAbilitySpec], include_owner_tasks: bool = false
) -> bool:
	if delivery == null:
		return false
	var span: GameplayIngressLedger.Span = ingress.begin(GameplayIngressLedger.Kind.EVENT) if ingress != null else null
	var accepted: bool = GameplayEventDispatcher.dispatch(delivery.open_dispatch(event, specs, include_owner_tasks))
	if ingress != null:
		ingress.finish(span, accepted)
	return accepted


func register_external_task(task: GameplayAbilityTask) -> bool:
	return delivery != null and delivery.register_external_task(task)


func has_external_task(task: GameplayAbilityTask) -> bool:
	return delivery != null and delivery.has_external_task(task)


func unregister_external_task(task: GameplayAbilityTask) -> void:
	if delivery != null:
		delivery.unregister_external_task(task)


static func eligible_listeners(
	event_tag: StringName, specs: Array[GameplayAbilitySpec]
) -> Array[GameplayAbilitySpec]:
	return GodotGameplayEventDelivery.eligible_listeners(event_tag, specs)


## One canonical hierarchy rule for events and tags.
static func matches(event_tag: StringName, listener_tag: StringName) -> bool:
	return GameplayTagState.is_descendant_of(event_tag, listener_tag)


## Build the event an effect broadcasts, so the six fields are populated in one
## place rather than at each of the call sites that fire one.
static func from_spec(event_tag: StringName, spec: GameplayEffectSpec, target: Node) -> GameplayEventData:
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = event_tag
	event.target = target
	event.context = spec.context
	if spec.context != null:
		event.instigator = spec.context.instigator
	return event
