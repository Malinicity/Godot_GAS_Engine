## One synchronous dispatch session; native payloads stay bound at the delivery adapter.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEventDispatchPort extends RefCounted


func is_available() -> bool:
	return false


func event_tag() -> StringName:
	return &""


## Compatibility hook for existing port implementations.
func capture_missing_tags() -> void:
	pass


## Admission succeeds before any waiting task or publication is invoked.
func admit() -> bool:
	capture_missing_tags()
	return is_available()


func deliver_waiting_tasks() -> void:
	pass


func listeners() -> Array[GameplayAbilityHandle]:
	var empty: Array[GameplayAbilityHandle] = []
	return empty


func publish() -> void:
	pass


func accepts(_handle: GameplayAbilityHandle) -> bool:
	return false


func activate(_handle: GameplayAbilityHandle) -> void:
	pass
