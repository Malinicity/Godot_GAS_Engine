## Shared native frame allocation. Manual simulation flushes keep their
## explicit budget; automatic ASC processing shares a rotating global cap.
## Weak registration does not retain queues or scenes after teardown.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotCommandFrameBudget extends RefCounted

const GLOBAL_BUDGET: int = 256

var _registered: Dictionary[int, WeakRef] = {}
var _quotas: Dictionary[int, int] = {}
var _frame: int = -1
var _rotation: int = 0
var _unreserved: int = 0
var _claimed: Dictionary[int, bool] = {}

static var _shared: GodotCommandFrameBudget = null


static func take(queue: GameplayAbilityCommandQueue, frame: int) -> int:
	if _shared == null:
		_shared = GodotCommandFrameBudget.new()
	return _shared.claim(queue, frame)


func claim(queue: GameplayAbilityCommandQueue, frame: int) -> int:
	if queue == null or frame < 0:
		return 0
	var identity: int = queue.get_instance_id()
	if not _registered.has(identity):
		_registered[identity] = weakref(queue)
	if frame != _frame:
		_begin_frame(frame)
	if _claimed.has(identity):
		return 0
	_claimed[identity] = true
	var demand: int = queue.ready_count()
	var reserved: int = _quotas.get(identity, 0)
	_quotas.erase(identity)
	var granted: int = mini(reserved, demand)
	_unreserved += reserved - granted
	var extra: int = mini(demand - granted, _unreserved)
	_unreserved -= extra
	return granted + extra


func _begin_frame(frame: int) -> void:
	_frame = frame
	_quotas.clear()
	_claimed.clear()
	_unreserved = GLOBAL_BUDGET
	var ready: Array[int] = []
	var demand: Dictionary[int, int] = {}
	for identity: int in _registered.keys():
		var reference: Object = _registered[identity].get_ref()
		var queue: GameplayAbilityCommandQueue = reference as GameplayAbilityCommandQueue
		if queue == null:
			_registered.erase(identity)
		else:
			var waiting: int = queue.ready_count()
			if waiting > 0:
				ready.append(identity)
				demand[identity] = waiting
	if ready.is_empty():
		return
	ready.sort()
	var count: int = ready.size()
	var start: int = posmod(_rotation, count)
	# Round robin over actual demand; protect known work from late arrivals.
	for round_index: int in GameplayAbilityCommandQueue.FRAME_BUDGET:
		var assigned: bool = false
		for offset: int in count:
			var identity: int = ready[(start + offset) % count]
			if demand[identity] <= round_index:
				continue
			_quotas[identity] = _quotas.get(identity, 0) + 1
			_unreserved -= 1
			assigned = true
			if _unreserved == 0:
				break
		if not assigned or _unreserved == 0:
			break
	_rotation = (start + maxi(1, GLOBAL_BUDGET % count)) % count
