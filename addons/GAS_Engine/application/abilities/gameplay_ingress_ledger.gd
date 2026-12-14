## Bounded, value-only causal spans shared by synchronous and deferred ingress.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayIngressLedger extends RefCounted

const CAPACITY: int = 256

enum Kind { QUEUED, ACTIVATE, REMOVE, INPUT, REMOTE_INPUT, EVENT, TARGET, TASK, TICK, EXPIRE, END, COMMIT, TAG_TRIGGER, PASSIVE, NETWORK_RECEIVE, NETWORK_PUBLISH, NETWORK_DECODE_REFUSED }

class Span extends RefCounted:
	var id: int = 0
	var parent_id: int = 0
	var entity_id: int = 0
	var kind: GameplayIngressLedger.Kind = Kind.QUEUED
	var subject_id: int = 0
	var activation_id: int = 0
	var accepted: bool = false
	var started_usec: int = 0
	var finished_usec: int = 0
	var network_entity: int = 0
	var network_peer: int = 0
	var network_recipient: int = 0
	var network_epoch: int = 0
	var packet_sequence: int = 0
	var prediction_peer: int = 0
	var prediction_value: int = 0
	var network_definition: int = 0
	var network_run: int = 0
	var _previous: int = 0
	var _entered: bool = false
	var _settled: bool = false

	func reading() -> Span:
		var copy: Span = Span.new()
		copy.id = id
		copy.parent_id = parent_id
		copy.entity_id = entity_id
		copy.kind = kind
		copy.subject_id = subject_id
		copy.activation_id = activation_id
		copy.accepted = accepted
		copy.started_usec = started_usec
		copy.finished_usec = finished_usec
		copy.network_entity = network_entity
		copy.network_peer = network_peer
		copy.network_recipient = network_recipient
		copy.network_epoch = network_epoch
		copy.packet_sequence = packet_sequence
		copy.prediction_peer = prediction_peer
		copy.prediction_value = prediction_value
		copy.network_definition = network_definition
		copy.network_run = network_run
		return copy


# Only numeric identities cross entity boundaries; no global object retention.
static var _issued: int = 0
static var _current: int = 0
var _entity: int = 0
var _records: Array[Span] = []
# Logical oldest entry once the bounded history has filled.
var _oldest: int = 0


func bind_owner(identity: int) -> void:
	if _entity == 0:
		_entity = identity


static func active_id() -> int:
	return _current


func reserve(kind: GameplayIngressLedger.Kind, subject: int = 0, origin: int = 0) -> Span:
	_issued += 1
	var span: Span = Span.new()
	span.id = _issued
	span.parent_id = _current if _current != 0 else origin
	span.entity_id = _entity
	span.kind = kind
	span.subject_id = subject
	return span


func enter(span: Span) -> void:
	if span == null or span._entered or span._settled or span.entity_id != _entity:
		return
	span._entered = true
	span._previous = _current
	_current = span.id


func begin(kind: GameplayIngressLedger.Kind, subject: int = 0, origin: int = 0) -> Span:
	var span: Span = reserve(kind, subject, origin)
	enter(span)
	return span


func finish(span: Span, accepted: bool, activation: int = 0) -> void:
	if span == null or span._settled or span.entity_id != _entity:
		return
	if span._entered:
		if _current != span.id:
			return
		_current = span._previous
	span._settled = true
	span.accepted = accepted
	span.activation_id = activation
	if _records.size() < CAPACITY:
		_records.append(span.reading())
	else:
		_records[_oldest] = span.reading()
		_oldest = (_oldest + 1) % CAPACITY


func recent() -> Array[Span]:
	var result: Array[Span] = []
	for offset: int in _records.size():
		var span: Span = _records[(_oldest + offset) % CAPACITY]
		result.append(span.reading())
	return result
