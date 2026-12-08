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

static var _shared: GodotCommandFrameBudget = null


static func take(queue: GameplayAbilityCommandQueue, frame: int) -> int:
	if _shared == null:
		_shared = GodotCommandFrameBudget.new()
	return _shared.claim(queue, frame)


func claim(queue: GameplayAbilityCommandQueue, frame: int) -> int:
	if queue == null or frame < 0:
		return 0
	var identity: int = queue.get_instance_id()
	_registered[identity] = weakref(queue)
	if frame != _frame:
		_begin_frame(frame)
	var granted: int = _quotas.get(identity, 0)
	_quotas.erase(identity)
	return granted


func _begin_frame(frame: int) -> void:
	_frame = frame
	_quotas.clear()
	var ready: Array[int] = []
	for identity: int in _registered.keys():
		var queue: GameplayAbilityCommandQueue = _registered[identity].get_ref() as GameplayAbilityCommandQueue
		if queue == null:
			_registered.erase(identity)
		elif queue.has_ready_work():
			ready.append(identity)
	if ready.is_empty():
		return
	ready.sort()
	var count: int = ready.size()
	var start: int = posmod(_rotation, count)
	var remaining: int = GLOBAL_BUDGET
	# Round robin grants one slot per queue per pass, capped locally.
	for offset: int in range(mini(GLOBAL_BUDGET, count * GameplayAbilityCommandQueue.FRAME_BUDGET)):
		var identity: int = ready[(start + offset) % count]
		_quotas[identity] = _quotas.get(identity, 0) + 1
		remaining -= 1
		if remaining == 0:
			break
	_rotation = (start + maxi(1, GLOBAL_BUDGET % count)) % count
