## Bounded FIFO application port for externally requested ability commands.
## Synchronous ASC APIs remain available. This queue defines an explicit
## command boundary, not a transaction over arbitrary authored callbacks.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityCommandQueue extends RefCounted

const CAPACITY: int = 1024
const FRAME_BUDGET: int = 64

enum Kind { ACTIVATE, REMOVE }
enum Status { QUEUED, SUCCEEDED, REFUSED, CANCELLED, FULL, CLOSED }

## Receipt is observational: the request owns an independent handle copy.
## Sequence is local to this queue and never reused after cleanup.
class Receipt extends RefCounted:
	var sequence: int = 0
	var kind: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE
	var status: GameplayAbilityCommandQueue.Status = Status.QUEUED
	var activation: GameplayAbilityActivationResult = null
	var activation_id: int = 0


class Request extends RefCounted:
	var handle: GameplayAbilityHandle = null
	var kind: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE
	var removal: AbilityRuntime.AbilityRemovalPolicy = AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY
	var receipt: Receipt = null


var _waiting: Array[Request] = []
var _sequence: int = 0
var _epoch: int = 0
var _flushing: bool = false
var _closed: bool = false


func enqueue_activate(handle: GameplayAbilityHandle) -> Receipt:
	return _enqueue(Kind.ACTIVATE, handle, AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY)


func enqueue_remove(
	handle: GameplayAbilityHandle,
	policy: AbilityRuntime.AbilityRemovalPolicy = AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY
) -> Receipt:
	return _enqueue(Kind.REMOVE, handle, policy)


func _enqueue(kind: Kind, handle: GameplayAbilityHandle, policy: AbilityRuntime.AbilityRemovalPolicy) -> Receipt:
	var receipt: Receipt = Receipt.new()
	_sequence += 1
	receipt.sequence = _sequence
	receipt.kind = kind
	if _closed:
		receipt.status = Status.CLOSED
		return receipt
	if handle == null or not handle.is_valid():
		receipt.status = Status.REFUSED
		return receipt
	if _waiting.size() >= CAPACITY:
		receipt.status = Status.FULL
		return receipt
	var command: Request = Request.new()
	command.handle = GameplayAbilityHandle.new()
	command.handle.owner_instance_id = handle.owner_instance_id
	command.handle.id = handle.id
	command.kind = kind
	command.removal = policy
	command.receipt = receipt
	_waiting.append(command)
	return receipt


## Work submitted from callbacks belongs to the next flush. A recursive
## flush cannot drain it. A cleanup cancels the remaining epoch immediately.
func flush(owner: AbilitySystemComponent, budget: int = FRAME_BUDGET) -> int:
	if _closed or _flushing or not is_instance_valid(owner) or budget <= 0:
		return 0
	_flushing = true
	var epoch: int = _epoch
	var count: int = mini(_waiting.size(), mini(budget, CAPACITY))
	var executed: int = 0
	while executed < count and epoch == _epoch and not _waiting.is_empty():
		if not is_instance_valid(owner):
			cancel_pending()
			break
		var request: Request = _waiting.pop_front()
		_execute(request, owner)
		executed += 1
	_flushing = false
	return executed


static func _execute(request: Request, owner: AbilitySystemComponent) -> void:
	var receipt: Receipt = request.receipt
	match request.kind:
		Kind.ACTIVATE:
			var result: GameplayAbilityActivationResult = owner.try_activate_ability_handle(request.handle)
			receipt.activation = result
			receipt.status = Status.SUCCEEDED if result.is_ok() else Status.REFUSED
			if is_instance_valid(result.instance):
				receipt.activation_id = result.instance.activation_id
		Kind.REMOVE:
			var removed: bool = owner.remove_ability_handle(request.handle, request.removal)
			receipt.status = Status.SUCCEEDED if removed else Status.REFUSED


func pending_count() -> int:
	return _waiting.size()


func cancel_pending() -> void:
	_epoch += 1
	for request: Request in _waiting:
		request.receipt.status = Status.CANCELLED
	_waiting.clear()


func close() -> void:
	_closed = true
	cancel_pending()
