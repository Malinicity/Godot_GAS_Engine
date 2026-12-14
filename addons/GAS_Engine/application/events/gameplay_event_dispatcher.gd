## Synchronous event publication and ordered delivery over a single scoped session.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEventDispatcher extends RefCounted


## True means admitted, not that every callback completed or an ability activated.
static func dispatch(port: GameplayEventDispatchPort) -> bool:
	if port == null or not port.is_available() or port.event_tag() == &"":
		return false
	if not port.admit():
		return false
	if not port.is_available():
		return true
	port.deliver_waiting_tasks()
	if not port.is_available():
		return true
	var selected: Array[GameplayAbilityHandle] = port.listeners()
	if not port.is_available():
		return true
	port.publish()
	for handle: GameplayAbilityHandle in selected:
		if not port.is_available():
			break
		if port.accepts(handle) and port.is_available():
			port.activate(handle)
	return true
