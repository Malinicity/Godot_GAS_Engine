## Application output port for synchronous event delivery.
## No direct dependency on a concrete scene or runtime coordinator.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEventDispatchPort extends RefCounted


func is_available() -> bool:
	return false


func capture_missing_tags(_event: GameplayEventData) -> void:
	pass


func publish(_event: GameplayEventData) -> void:
	pass


func accepts(_spec: GameplayAbilitySpec, _event: GameplayEventData) -> bool:
	return false


func activate(_handle: GameplayAbilityHandle, _event: GameplayEventData) -> void:
	pass
