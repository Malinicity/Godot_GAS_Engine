## Bounded client-side intent leases. Values are detached from mutable messages.
## Retries get new packet sequences but keep the same semantic prediction key.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetPendingIntents extends RefCounted

const CAPACITY: int = 128
const RETRY_MSEC: int = 500
const TIMEOUT_MSEC: int = 10000
const TERMINAL_TIMEOUT_MSEC: int = 60000
const RETRY_BUDGET: int = 32

class Intent extends RefCounted:
	var entity: int = 0
	var definition: int = 0
	var peer: int = 0
	var key: int = 0
	var retry_at: int = 0
	var deadline: int = 0
	var admitted_run: int = 0
	var ancestors: Array[int] = []
	var prediction_reversed: bool = false

	func request() -> GameplayNetMessage:
		var made: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.ACTIVATION_REQUEST, GameplayNetEntityId.of(entity))
		made.definition = GameplayNetDefinitionId.from_wire(definition)
		made.prediction_key = GameplayPredictionKey.of(peer, key)
		return made


var _pending: Dictionary[int, Intent] = {}
var _retry_cursor: int = 0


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
	for ancestor: GameplayPredictionKey in key.chain():
		if ancestor.peer == key.peer and ancestor.value != key.value:
			intent.ancestors.append(ancestor.value)
	intent.retry_at = now + RETRY_MSEC
	intent.deadline = now + TIMEOUT_MSEC
	_pending[key.value] = intent
	return true


func bound_intent(message: GameplayNetMessage) -> Intent:
	if message == null or message.prediction_key == null or message.entity == null or message.definition == null:
		return null
	var key: GameplayPredictionKey = message.prediction_key
	var intent: Intent = _pending.get(key.value)
	if intent == null or intent.peer != key.peer or intent.entity != message.entity.value or intent.definition != message.definition.value:
		return null
	return intent


func matches_answer(message: GameplayNetMessage) -> bool:
	return bound_intent(message) != null


func mark_admitted(intent: Intent, run: int, now: int) -> void:
	if intent.admitted_run == 0:
		intent.admitted_run = run
		intent.deadline = now + TERMINAL_TIMEOUT_MSEC
		intent.retry_at = now + RETRY_MSEC


func lease_keys(peer: int) -> Dictionary[int, bool]:
	var keys: Dictionary[int, bool] = {}
	for intent: Intent in _pending.values():
		if intent.peer == peer:
			keys[intent.key] = true
	return keys


func invalidate_descendants(key: GameplayPredictionKey) -> Array[int]:
	var entities: Array[int] = []
	for intent: Intent in _pending.values():
		if intent.peer == key.peer and intent.admitted_run == 0 and intent.ancestors.has(key.value):
			intent.prediction_reversed = true
			if not entities.has(intent.entity):
				entities.append(intent.entity)
	return entities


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
	var keys: Array[int] = []
	keys.assign(_pending.keys())
	for _offset: int in mini(RETRY_BUDGET, keys.size()):
		var key: int = keys[_retry_cursor % keys.size()]
		_retry_cursor = (_retry_cursor + 1) % keys.size()
		var intent: Intent = _pending[key]
		if now >= intent.retry_at and now < intent.deadline:
			intent.retry_at = now + RETRY_MSEC
			result.append(intent.request())
	return result


func drain() -> Array[Intent]:
	var result: Array[Intent] = []
	result.assign(_pending.values())
	_pending.clear()
	_retry_cursor = 0
	return result


func forget_entity(entity: int) -> void:
	for key: int in _pending.keys():
		if _pending[key].entity == entity:
			_pending.erase(key)
