## Bounded FIFO application port for externally requested ability commands.
## Synchronous ASC APIs remain available. This queue defines an explicit
## command boundary, not a transaction over arbitrary authored callbacks.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityCommandQueue extends RefCounted

const CAPACITY: int = 1024
const FRAME_BUDGET: int = 64
const TRACE_CAPACITY: int = 256

enum Kind { ACTIVATE, REMOVE, SELF_EVENT }
enum Status { QUEUED, SUCCEEDED, REFUSED, CANCELLED, FULL, CLOSED }

## Receipt is observational: the request owns an independent handle copy.
## Sequence is local to this queue and never reused after cleanup.
class Receipt extends RefCounted:
	var sequence: int = 0
	var kind: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE
	var status: GameplayAbilityCommandQueue.Status = Status.QUEUED
	var activation: GameplayAbilityActivationResult = null
	var activation_id: int = 0
	var parent_sequence: int = 0


class Request extends RefCounted:
	var handle: GameplayAbilityHandle = null
	var kind: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE
	var removal: AbilityRuntime.AbilityRemovalPolicy = AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY
	var receipt: Receipt = null
	var event_tag: StringName = &""
	var magnitude: float = 0.0
	var due_at: float = 0.0


## Terminal, value-only causal record; never retains the running Node.
class TraceEntry extends RefCounted:
	var sequence: int = 0
	var kind: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE
	var status: GameplayAbilityCommandQueue.Status = Status.QUEUED
	var activation_id: int = 0
	var parent_sequence: int = 0


var _waiting: Array[Request] = []
var _trace: Array[TraceEntry] = []
var _clock: float = 0.0
var _executing_sequence: int = 0
var _owner_id: int = 0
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


## Locally authored event. Resolve actor identity and tags at delivery.
## A delayed head intentionally preserves FIFO instead of being overtaken.
func enqueue_self_event(tag: StringName, magnitude: float = 0.0, delay: float = 0.0) -> Receipt:
	var request: Request = Request.new()
	request.kind = Kind.SELF_EVENT
	request.event_tag = tag
	request.magnitude = magnitude
	request.due_at = _clock + delay
	return _admit(request, tag != &"" and is_finite(magnitude) and is_finite(delay) and delay >= 0.0 and is_finite(request.due_at))


func advance_time(delta: float) -> void:
	if is_finite(delta) and delta >= 0.0 and is_finite(_clock + delta):
		_clock += delta


func _enqueue(kind: GameplayAbilityCommandQueue.Kind, handle: GameplayAbilityHandle, policy: AbilityRuntime.AbilityRemovalPolicy) -> Receipt:
	var request: Request = Request.new()
	request.kind = kind
	request.removal = policy
	request.due_at = _clock
	if handle != null and handle.is_valid():
		request.handle = GameplayAbilityHandle.new()
		request.handle.owner_instance_id = handle.owner_instance_id
		request.handle.id = handle.id
	return _admit(request, request.handle != null)


func _admit(request: Request, valid: bool) -> Receipt:
	var receipt: Receipt = Receipt.new()
	_sequence += 1
	receipt.sequence = _sequence
	receipt.kind = request.kind
	receipt.parent_sequence = _executing_sequence
	if _closed:
		receipt.status = Status.CLOSED
	elif not valid:
		receipt.status = Status.REFUSED
	elif _waiting.size() >= CAPACITY:
		receipt.status = Status.FULL
	else:
		request.receipt = receipt
		_waiting.append(request)
		return receipt
	_record(receipt)
	return receipt


## Work submitted from callbacks belongs to the next flush. A recursive
## flush cannot drain it. A cleanup cancels the remaining epoch immediately.
func flush(owner: AbilitySystemComponent, budget: int = FRAME_BUDGET) -> int:
	if _closed or _flushing or not is_instance_valid(owner) or budget <= 0:
		return 0
	if _owner_id != 0 and owner.get_instance_id() != _owner_id:
		return 0
	_owner_id = owner.get_instance_id()
	_flushing = true
	var epoch: int = _epoch
	var count: int = mini(_waiting.size(), mini(budget, CAPACITY))
	var executed: int = 0
	while executed < count and epoch == _epoch and not _waiting.is_empty():
		if not is_instance_valid(owner):
			cancel_pending()
			break
		if _waiting[0].due_at > _clock:
			break
		var request: Request = _waiting.pop_front()
		_executing_sequence = request.receipt.sequence
		_execute(request, owner)
		_record(request.receipt)
		_executing_sequence = 0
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
			receipt.activation_id = result.activation_id
		Kind.REMOVE:
			var removed: bool = owner.remove_ability_handle(request.handle, request.removal)
			receipt.status = Status.SUCCEEDED if removed else Status.REFUSED
		Kind.SELF_EVENT:
			var event: GameplayEventData = GameplayEventData.new()
			event.event_tag = request.event_tag
			event.magnitude = request.magnitude
			event.instigator = owner.get_effect_target()
			event.target = event.instigator
			owner.send_gameplay_event(event)
			receipt.status = Status.SUCCEEDED


func pending_count() -> int:
	return _waiting.size()


func cancel_pending() -> void:
	_epoch += 1
	for request: Request in _waiting:
		request.receipt.status = Status.CANCELLED
		_record(request.receipt)
	_waiting.clear()


func close() -> void:
	_closed = true
	cancel_pending()


func _record(receipt: Receipt) -> void:
	var entry: TraceEntry = TraceEntry.new()
	entry.sequence = receipt.sequence
	entry.kind = receipt.kind
	entry.status = receipt.status
	entry.activation_id = receipt.activation_id
	entry.parent_sequence = receipt.parent_sequence
	_trace.append(entry)
	if _trace.size() > TRACE_CAPACITY:
		_trace.pop_front()


func recent_trace() -> Array[TraceEntry]:
	var result: Array[TraceEntry] = []
	for entry: TraceEntry in _trace:
		var copy: TraceEntry = TraceEntry.new()
		copy.sequence = entry.sequence
		copy.kind = entry.kind
		copy.status = entry.status
		copy.activation_id = entry.activation_id
		copy.parent_sequence = entry.parent_sequence
		result.append(copy)
	return result
