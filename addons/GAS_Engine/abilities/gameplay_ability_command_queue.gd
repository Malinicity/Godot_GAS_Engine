## Bounded FIFO application port for externally requested ability commands.
## Synchronous ASC APIs remain available. This queue defines an explicit
## command boundary, not a transaction over arbitrary authored callbacks.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityCommandQueue extends RefCounted

const CAPACITY: int = 1024
const FRAME_BUDGET: int = 64
const TRACE_CAPACITY: int = 256

enum Kind { ACTIVATE, REMOVE, SELF_EVENT, CANCEL_ACTIVATION, CAPTURED_EVENT, TARGET_DATA }
enum DeliveryPolicy { STRICT_FIFO, READY_FIRST }
enum Status { QUEUED, SUCCEEDED, REFUSED, CANCELLED, FULL, CLOSED }

## Receipt is observational: the request owns an independent handle copy.
## Sequence is local to this queue and never reused after cleanup.
class Receipt extends RefCounted:
	var _sequence: int = 0
	var _kind: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE
	var _status: GameplayAbilityCommandQueue.Status = Status.QUEUED
	var _activation: GameplayAbilityActivationReceipt = null
	var _parent_sequence: int = 0
	var _epoch: int = 0
	var _admitted_at: float = 0.0
	var _settled_at: float = -1.0
	var _target_activation: int = 0
	var _causal: GameplayIngressLedger.Span = null

	func causal_id() -> int:
		return _causal.id if _causal != null else 0

	func causal_parent_id() -> int:
		return _causal.parent_id if _causal != null else 0

	var sequence: int:
		get:
			return _sequence
		set(_value):
			pass
	var kind: GameplayAbilityCommandQueue.Kind:
		get:
			return _kind
		set(_value):
			pass
	var status: GameplayAbilityCommandQueue.Status:
		get:
			return _status
		set(_value):
			pass
	var activation: GameplayAbilityActivationReceipt:
		get:
			return _activation
		set(_value):
			pass
	var parent_sequence: int:
		get:
			return _parent_sequence
		set(_value):
			pass
	var activation_id: int:
		get:
			return _activation.activation_id if _activation != null else _target_activation
		set(_value):
			pass

	func is_succeeded() -> bool:
		return _status == Status.SUCCEEDED

	func epoch() -> int:
		return _epoch

	func admitted_at() -> float:
		return _admitted_at

	func settled_at() -> float:
		return _settled_at

	func _init(number: int = 0, command: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE, parent: int = 0) -> void:
		_sequence = number
		_kind = command
		_parent_sequence = parent

	func _settle(outcome: GameplayAbilityCommandQueue.Status, result: GameplayAbilityActivationReceipt = null) -> void:
		if _status != Status.QUEUED or outcome == Status.QUEUED:
			return
		_activation = result
		_status = outcome


class Request extends RefCounted:
	var handle: GameplayAbilityHandle = null
	var kind: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE
	var removal: AbilityRuntime.AbilityRemovalPolicy = AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY
	var receipt: Receipt = null
	var event_tag: StringName = &""
	var magnitude: float = 0.0
	var due_at: float = 0.0
	var target_activation: int = 0
	var context: GameplayCommandExecutionPort.ActivationPayload = null
	var event: GameplayCommandExecutionPort.EventPayload = null
	var target_data: GameplayCommandExecutionPort.TargetPayload = null


## Terminal, value-only causal record; never retains the running Node.
class TraceEntry extends RefCounted:
	var sequence: int = 0
	var kind: GameplayAbilityCommandQueue.Kind = Kind.ACTIVATE
	var status: GameplayAbilityCommandQueue.Status = Status.QUEUED
	var activation_id: int = 0
	var parent_sequence: int = 0
	var causal_id: int = 0
	var causal_parent_id: int = 0
	var epoch: int = 0
	var admitted_at: float = 0.0
	var settled_at: float = 0.0


## Strict FIFO is the compatibility default. READY_FIRST preserves sequence
## among ready work without letting a scheduled future command block it.
var delivery_policy: GameplayAbilityCommandQueue.DeliveryPolicy = DeliveryPolicy.STRICT_FIFO

var ingress: GameplayIngressLedger = GameplayIngressLedger.new()
## Insertion-ordered sequence keys: deleting a delivered request shifts no other request.
var _waiting: Dictionary[int, Request] = {}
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


func enqueue_activate_with(handle: GameplayAbilityHandle, context: GameplayAbilityActivationContext) -> Receipt:
	var request: Request = _request_for(Kind.ACTIVATE, handle)
	var captured_epoch: int = _epoch
	request.context = GodotAbilityCommandTarget.capture_activation(context)
	return _admit(request, request.handle != null and request.context != null, captured_epoch)


func enqueue_cancel(handle: GameplayAbilityHandle, identity: int) -> Receipt:
	var request: Request = _request_for(Kind.CANCEL_ACTIVATION, handle)
	request.target_activation = identity
	return _admit(request, request.handle != null and identity > 0)


func enqueue_gameplay_event(event: GameplayEventData, delay: float = 0.0) -> Receipt:
	var request: Request = Request.new()
	request.kind = Kind.CAPTURED_EVENT
	request.due_at = _clock + delay
	var captured_epoch: int = _epoch
	request.event = GodotAbilityCommandTarget.capture_event(event)
	return _admit(request, request.event != null and is_finite(delay) and delay >= 0.0 and is_finite(request.due_at), captured_epoch)


func enqueue_target_data(handle: GameplayAbilityHandle, identity: int, data: GameplayAbilityTargetData) -> Receipt:
	var request: Request = _request_for(Kind.TARGET_DATA, handle)
	request.target_activation = identity
	var captured_epoch: int = _epoch
	request.target_data = GodotAbilityCommandTarget.capture_target(data)
	return _admit(request, request.handle != null and identity > 0 and request.target_data != null, captured_epoch)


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
	var request: Request = _request_for(kind, handle)
	request.removal = policy
	return _admit(request, request.handle != null)


func _request_for(kind: GameplayAbilityCommandQueue.Kind, handle: GameplayAbilityHandle) -> Request:
	var request: Request = Request.new()
	request.kind = kind
	request.due_at = _clock
	if handle != null and handle.is_valid():
		request.handle = GameplayAbilityHandle.new()
		request.handle.owner_instance_id = handle.owner_instance_id
		request.handle.id = handle.id
	return request


func _admit(request: Request, valid: bool, captured_epoch: int = -1) -> Receipt:
	_sequence += 1
	var receipt: Receipt = Receipt.new(_sequence, request.kind, _executing_sequence)
	receipt._epoch = _epoch
	receipt._admitted_at = _clock
	receipt._target_activation = request.target_activation
	receipt._causal = ingress.reserve(GameplayIngressLedger.Kind.QUEUED, receipt.sequence)
	if _closed:
		receipt._settle(Status.CLOSED)
	elif captured_epoch >= 0 and captured_epoch != _epoch:
		receipt._settle(Status.CANCELLED)
	elif not valid:
		receipt._settle(Status.REFUSED)
	elif _waiting.size() >= CAPACITY:
		receipt._settle(Status.FULL)
	else:
		request.receipt = receipt
		_waiting[receipt.sequence] = request
		return receipt
	_record(receipt)
	return receipt


## Work submitted from callbacks belongs to the next flush. A recursive
## flush cannot drain it. A cleanup cancels the remaining epoch immediately.
func flush(owner: AbilitySystemComponent, budget: int = FRAME_BUDGET) -> int:
	var target: GodotAbilityCommandTarget = GodotAbilityCommandTarget.new()
	target.bind(owner)
	return flush_to(target, budget)


## Application execution depends on a typed port, not a scene node.
func flush_to(target: GameplayCommandExecutionPort, budget: int = FRAME_BUDGET) -> int:
	if _closed or _flushing or target == null or not target.is_available() or budget <= 0:
		return 0
	var identity: int = target.entity_identity()
	if identity == 0 or (_owner_id != 0 and identity != _owner_id):
		return 0
	_owner_id = identity
	_flushing = true
	var epoch: int = _epoch
	var count: int = mini(_waiting.size(), mini(budget, FRAME_BUDGET))
	var cutoff: int = _sequence
	var executed: int = 0
	while executed < count and epoch == _epoch and not _waiting.is_empty():
		if not target.is_available() or target.entity_identity() != _owner_id:
			cancel_pending()
			break
		var ready: int = _ready_sequence(cutoff)
		if ready < 0:
			break
		var request: Request = _waiting[ready]
		_waiting.erase(ready)
		_executing_sequence = request.receipt.sequence
		ingress.enter(request.receipt._causal)
		_execute(request, target)
		# Cleanup may cancel the queue while a callback is in flight. The
		# executed operation keeps its actual outcome, not a forged rollback.
		_record(request.receipt)
		_executing_sequence = 0
		executed += 1
	_flushing = false
	return executed


func _ready_sequence(cutoff: int) -> int:
	for sequence: int in _waiting:
		var request: Request = _waiting[sequence]
		if sequence > cutoff:
			break
		if request.due_at <= _clock:
			return sequence
		if delivery_policy == DeliveryPolicy.STRICT_FIFO:
			break
	return -1


func has_ready_work() -> bool:
	return _ready_sequence(_sequence) >= 0


## Demand, not capacity: sparse queues must not reserve unused slots.
func ready_count() -> int:
	if _closed:
		return 0
	var count: int = 0
	for sequence: int in _waiting:
		var request: Request = _waiting[sequence]
		if request.due_at <= _clock:
			count += 1
			if count == FRAME_BUDGET:
				break
		elif delivery_policy == DeliveryPolicy.STRICT_FIFO:
			break
	return count


static func _execute(request: Request, target: GameplayCommandExecutionPort) -> void:
	var receipt: Receipt = request.receipt
	match request.kind:
		Kind.ACTIVATE:
			var result: GameplayAbilityActivationReceipt = target.activate_captured(request.handle, request.context) if request.context != null else target.activate(request.handle)
			if result == null:
				receipt._settle(Status.REFUSED)
				return
			receipt._settle(Status.SUCCEEDED if result.is_ok() else Status.REFUSED, result)
		Kind.REMOVE:
			var policy: GameplayCommandExecutionPort.Retirement = (
				GameplayCommandExecutionPort.Retirement.AFTER_ACTIVE_END
				if request.removal == AbilityRuntime.AbilityRemovalPolicy.AFTER_ACTIVE_END
				else GameplayCommandExecutionPort.Retirement.IMMEDIATE
			)
			var removed: bool = target.retire(request.handle, policy)
			receipt._settle(Status.SUCCEEDED if removed else Status.REFUSED)
		Kind.SELF_EVENT:
			var sent: bool = target.send_self_event(request.event_tag, request.magnitude)
			receipt._settle(Status.SUCCEEDED if sent else Status.REFUSED)
		Kind.CANCEL_ACTIVATION:
			receipt._settle(Status.SUCCEEDED if target.cancel_activation(request.handle, request.target_activation) else Status.REFUSED)
		Kind.CAPTURED_EVENT:
			receipt._settle(Status.SUCCEEDED if target.send_event_captured(request.event) else Status.REFUSED)
		Kind.TARGET_DATA:
			receipt._settle(Status.SUCCEEDED if target.submit_target_captured(request.handle, request.target_activation, request.target_data) else Status.REFUSED)


func pending_count() -> int:
	return _waiting.size()


func cancel_pending() -> void:
	_epoch += 1
	for sequence: int in _waiting:
		var request: Request = _waiting[sequence]
		request.receipt._settle(Status.CANCELLED)
		_record(request.receipt)
	_waiting.clear()


func close() -> void:
	_closed = true
	cancel_pending()


func _record(receipt: Receipt) -> void:
	receipt._settled_at = _clock
	ingress.finish(receipt._causal, receipt.is_succeeded(), receipt.activation_id)
	var entry: TraceEntry = TraceEntry.new()
	entry.sequence = receipt.sequence
	entry.kind = receipt.kind
	entry.status = receipt.status
	entry.activation_id = receipt.activation_id
	entry.parent_sequence = receipt.parent_sequence
	entry.causal_id = receipt.causal_id()
	entry.causal_parent_id = receipt.causal_parent_id()
	entry.epoch = receipt.epoch()
	entry.admitted_at = receipt.admitted_at()
	entry.settled_at = receipt.settled_at()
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
		copy.causal_id = entry.causal_id
		copy.causal_parent_id = entry.causal_parent_id
		copy.epoch = entry.epoch
		copy.admitted_at = entry.admitted_at
		copy.settled_at = entry.settled_at
		result.append(copy)
	return result
