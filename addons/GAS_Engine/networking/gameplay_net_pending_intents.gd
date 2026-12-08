## Bounded client-side intent leases. Values are detached from mutable messages.
## Retries get new packet sequences but keep the same semantic prediction key.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetPendingIntents extends RefCounted

const CAPACITY: int = 128
const RETRY_MSEC: int = 500
const TIMEOUT_MSEC: int = 10000
const RETRY_BUDGET: int = 32

class Intent extends RefCounted:
	var entity: int = 0
	var definition: int = 0
	var peer: int = 0
	var key: int = 0
	var retry_at: int = 0
	var deadline: int = 0

	func request() -> GameplayNetMessage:
		var made: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.ACTIVATION_REQUEST, GameplayNetEntityId.of(entity))
		made.definition = GameplayNetDefinitionId.from_wire(definition)
		made.prediction_key = GameplayPredictionKey.of(peer, key)
		return made


var _pending: Dictionary[int, Intent] = {}


func has_capacity() -> bool:
	return _pending.size() < CAPACITY


func size() -> int:
	return _pending.size()


func admit(message: GameplayNetMessage, local_peer: int, now: int) -> bool:
	if message == null or message.kind != GameplayNetMessage.Kind.ACTIVATION_REQUEST or not message.is_complete() or not message.is_predicted():
		return false
	var key: GameplayPredictionKey = message.prediction_key
	if key.peer != local_peer or key.value <= 0:
		return false
	var existing: Intent = _pending.get(key.value)
	if existing != null:
		return existing.entity == message.entity.value and existing.definition == message.definition.value and existing.peer == key.peer
	if not has_capacity():
		return false
	var intent: Intent = Intent.new()
	intent.entity = message.entity.value
	intent.definition = message.definition.value
	intent.peer = key.peer
	intent.key = key.value
	intent.retry_at = now + RETRY_MSEC
	intent.deadline = now + TIMEOUT_MSEC
	_pending[key.value] = intent
	return true


func matches_answer(message: GameplayNetMessage) -> bool:
	if message == null or message.prediction_key == null or message.entity == null or message.definition == null:
		return false
	var key: GameplayPredictionKey = message.prediction_key
	var intent: Intent = _pending.get(key.value)
	return intent != null and intent.peer == key.peer and intent.entity == message.entity.value and intent.definition == message.definition.value


func consume_answer(message: GameplayNetMessage) -> bool:
	if not matches_answer(message):
		return false
	_pending.erase(message.prediction_key.value)
	return true


func expired(now: int) -> Array[Intent]:
	var result: Array[Intent] = []
	for key: int in _pending.keys():
		var intent: Intent = _pending[key]
		if now >= intent.deadline:
			result.append(intent)
			_pending.erase(key)
	return result


func retries(now: int) -> Array[GameplayNetMessage]:
	var result: Array[GameplayNetMessage] = []
	for intent: Intent in _pending.values():
		if now >= intent.retry_at and now < intent.deadline:
			intent.retry_at = now + RETRY_MSEC
			result.append(intent.request())
			if result.size() >= RETRY_BUDGET:
				break
	return result


func drain() -> Array[Intent]:
	var result: Array[Intent] = []
	result.assign(_pending.values())
	_pending.clear()
	return result


func forget_entity(entity: int) -> void:
	for key: int in _pending.keys():
		if _pending[key].entity == entity:
			_pending.erase(key)
