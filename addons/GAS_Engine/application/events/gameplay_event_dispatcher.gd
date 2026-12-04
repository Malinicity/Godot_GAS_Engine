## Synchronous event publication and ordered delivery over a single scoped session.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEventDispatcher extends RefCounted


static func dispatch(port: GameplayEventDispatchPort) -> void:
	if port == null or not port.is_available() or port.event_tag() == &"":
		return
	port.capture_missing_tags()
	var selected: Array[GameplayAbilityHandle] = port.listeners()
	port.publish()
	for handle: GameplayAbilityHandle in selected:
		if not port.is_available():
			break
		if port.accepts(handle):
			port.activate(handle)
