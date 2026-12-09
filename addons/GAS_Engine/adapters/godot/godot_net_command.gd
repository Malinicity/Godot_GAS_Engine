## Weakly bound native command delivery and registry adapter.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotNetCommand extends GameplayNetCommandPort

var _runtime: WeakRef = null


func _init(runtime: GameplayNetworkRuntime) -> void:
	_runtime = weakref(runtime) if runtime != null else null


func _target() -> GameplayNetworkRuntime:
	var reference: Object = _runtime.get_ref() if _runtime != null else null
	return reference as GameplayNetworkRuntime


func is_authority() -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.is_authority()


func register_definition(definition: Resource) -> GameplayNetDefinitionId:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime.registry.register_definition(definition) if runtime != null else GameplayNetDefinitionId.new()


func definition_for(id: GameplayNetDefinitionId) -> Resource:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime.registry.definition_for(id) if runtime != null else null


func actor_for(id: GameplayNetEntityId) -> GameplayNetActorPort:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime == null:
		return null
	var owner: AbilitySystemComponent = runtime.registry.asc_for(id)
	return GodotNetActor.new(owner, id) if is_instance_valid(owner) else null


func owner_of(id: GameplayNetEntityId) -> int:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime.registry.owner_of(id) if runtime != null else GameplayNetRegistrationLedger.NO_PEER


func encode_aim(data: GameplayAbilityTargetData) -> GameplayNetAim:
	var runtime: GameplayNetworkRuntime = _target()
	return GameplayTargetDataTranslator.to_aim(data, runtime.registry) if runtime != null else null


func decode_aim(aim: GameplayNetAim) -> GameplayAbilityTargetData:
	var runtime: GameplayNetworkRuntime = _target()
	return GameplayTargetDataTranslator.from_aim(aim, runtime.registry) if runtime != null else null


func encode_event(event: GameplayEventData) -> GameplayEventWire:
	var runtime: GameplayNetworkRuntime = _target()
	return GameplayEventTranslator.to_wire(event, runtime.registry) if runtime != null else null


func publish(message: GameplayNetMessage) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.publish(message)


func refuse(message: GameplayNetMessage, reason: StringName) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime != null:
		runtime._refuse(message, reason)


func can_open_prediction() -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.pending_intents.has_capacity() and not runtime.journal.is_mutating() and runtime.journal.size() < GameplayPredictionJournal.MAX_OPERATIONS


func discard_prediction(key: GameplayPredictionKey) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime != null:
		runtime.journal.close_window(key)


func next_prediction() -> GameplayPredictionKey:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime.journal.next_key_in_window(runtime.peer) if runtime != null else null


func open_prediction(key: GameplayPredictionKey, entity: GameplayNetEntityId) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime != null:
		runtime.journal.open_window(key, entity)


func try_open_prediction(key: GameplayPredictionKey, entity: GameplayNetEntityId) -> bool:
	var runtime: GameplayNetworkRuntime = _target()
	return runtime != null and runtime.journal.open_window(key, entity)


func notify_activation(
	entity: GameplayNetEntityId, definition: Resource, key: GameplayPredictionKey, assigned: GameplayNetActivationId
) -> void:
	var runtime: GameplayNetworkRuntime = _target()
	if runtime != null:
		runtime.activation_requested.emit(entity, definition, key, assigned)
