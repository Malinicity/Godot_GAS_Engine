## Everything this machine did before it was allowed to, in the order it did it.
##
## A client that predicts is a client with a small pile of unauthorised changes
## on it. The pile is not the problem - being wrong about one frame is the whole
## point of predicting - the problem is unwinding it. Things were done because
## of other things: the cooldown went on because the cost was paid, the spark
## played because the cooldown started. Undoing the cost and leaving the
## cooldown is a character that cannot cast an ability it never cast.
##
## So a key is a place in a chain and the journal unwinds by that chain, newest
## first. Rejecting a guess rejects everything that stood on it.
##
## The journal never travels. It is this machine's record of what it owes, and
## the only thing that comes back from the authority is which key was accepted
## or refused - the peer that predicted is the peer that knows what it did.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayPredictionJournal extends RefCounted

var _written: Array[GameplayPredictionOperation] = []
var _settling: bool = false
const MAX_OPERATIONS: int = 4096
const MAX_ENTITY_OPERATIONS: int = 256
const MAX_WINDOWS: int = 128
var strict_reservations: bool = false
var _reserved: bool = false
var _reservation_revoked: bool = false
var _reserved_entity: int = 0
var _counts: Dictionary[int, int] = {}
var _routes: Dictionary[GameplayPredictionOperation, int] = {}
signal reservation_unresolved(entity: GameplayNetEntityId)


func is_mutating() -> bool:
	return _reserved or _settling


func abort_active() -> void:
	if _reserved:
		_reservation_revoked = true


func _entity_count(entity: int) -> int:
	return _counts.get(entity, 0)


func _append(operation: GameplayPredictionOperation, entity: int) -> void:
	_written.append(operation)
	_routes[operation] = entity
	_counts[entity] = _entity_count(entity) + 1


func _release(operation: GameplayPredictionOperation) -> void:
	if not _routes.has(operation):
		return
	var entity: int = _routes[operation]
	_routes.erase(operation)
	_written.erase(operation)
	var remaining: int = _entity_count(entity) - 1
	if remaining > 0:
		_counts[entity] = remaining
	else:
		_counts.erase(entity)


func has_capacity(entity: int = 0) -> bool:
	return not is_mutating() and _written.size() < MAX_OPERATIONS and _entity_count(entity) < MAX_ENTITY_OPERATIONS


func transact(key: GameplayPredictionKey, entity: GameplayNetEntityId, target: GameplayPredictionReversalPort, producer: Callable) -> GameplayPredictionOperation:
	var selected: GameplayPredictionKey = key if key != null else current_window()
	if selected == null or not selected.is_valid() or entity == null or not entity.is_valid() or target == null or not target.is_available() or not producer.is_valid():
		return null
	if not has_capacity(entity.value) or _entity_for(selected) != entity.value:
		return null
	var canonical: GameplayPredictionKey = null
	for window: GameplayPredictionKey in _window_stack:
		if window.same_as(selected):
			canonical = window
			break
	if canonical == null:
		return null
	_reserved = true
	_reservation_revoked = false
	_reserved_entity = entity.value
	var pinned: GameplayPredictionKey = _copy_key(canonical)
	var operation: GameplayPredictionOperation = producer.call(_copy_key(pinned)) as GameplayPredictionOperation
	var valid: bool = not _reservation_revoked and target.is_available()
	if operation != null and _routes.has(operation):
		operation = null
	if operation != null:
		operation.key = pinned
		if valid:
			_entity_by_key[_encode(pinned)] = _reserved_entity
			_append(operation, _reserved_entity)
		elif not operation.reverse_with(target) and not operation.needs_no_compensation():
			reservation_unresolved.emit(GameplayNetEntityId.of(_reserved_entity))
	_reserved = false
	_reserved_entity = 0
	_reservation_revoked = false
	return operation if valid else null


static func _copy_key(key: GameplayPredictionKey) -> GameplayPredictionKey:
	var chain: Array[GameplayPredictionKey] = key.chain()
	var copied: GameplayPredictionKey = null
	for index: int in range(chain.size() - 1, -1, -1):
		var value: GameplayPredictionKey = GameplayPredictionKey.of(chain[index].peer, chain[index].value)
		value.parent = copied
		copied = value
	return copied

var _counted: int = 0

var _window_stack: Array[GameplayPredictionKey] = []

var _entity_by_key: Dictionary[String, int] = {}


static func _encode(key: GameplayPredictionKey) -> String:
	return "%d:%d" % [key.peer, key.value]


func next_key(peer: int, parent: GameplayPredictionKey = null) -> GameplayPredictionKey:
	_counted += 1
	if parent != null:
		return parent.deriving(_counted)
	return GameplayPredictionKey.of(peer, _counted)


func current_window() -> GameplayPredictionKey:
	if _window_stack.is_empty():
		return null
	return _copy_key(_window_stack[-1]) if strict_reservations else _window_stack[-1]


## while something else is still in flight.
func next_key_in_window(peer: int) -> GameplayPredictionKey:
	return next_key(peer, current_window())


## Start attributing whatever happens next to this guess, nested inside
## whichever window is already open.
##
## Answers whether it opened - always, for a valid key, now that a second one
## nests rather than being refused. A key built by `next_key_in_window`
## already stands on the window it is nesting inside of, so what pushing it
## here adds is only that later work attributes to the new, innermost guess
## until it closes - not that the two guesses become related, which the key
## itself already made true.
##
## `entity` is optional and remembered for `forget_entity` alone - R7-03. A
## caller with no entity to name (this addon's own suite predicting nothing
## in particular) gets exactly today's behaviour: a window nothing will ever
## be asked to forget by id.
func open_window(key: GameplayPredictionKey, entity: GameplayNetEntityId = null) -> bool:
	if key == null or not key.is_valid() or is_mutating() or _window_stack.size() >= MAX_WINDOWS:
		return false
	if _entity_by_key.size() >= MAX_OPERATIONS + MAX_WINDOWS and not _entity_by_key.has(_encode(key)):
		return false
	if strict_reservations:
		if entity == null or not entity.is_valid() or not has_capacity(entity.value) or _entity_by_key.has(_encode(key)):
			return false
		for window: GameplayPredictionKey in _window_stack:
			if window.same_as(key):
				return false
		key = _copy_key(key)
	_window_stack.append(key)
	if entity != null and entity.is_valid():
		_entity_by_key[_encode(key)] = entity.value
	return true


## Stop this window. Answers whether it was actually open.
##
## Found by identity rather than required to be innermost: each window is one
## guess's own round trip to the authority, concurrent nested guesses answer
## in whichever order their own network traffic happens to, and an outer
## guess answered before the inner one it is standing under has nothing to
## wait for - the inner is still exactly as open, and still `current_window`,
## once the outer is gone. Only a key nothing here ever opened fails to be
## found at all, which is the one shape closing somebody else's window ever
## took.
func close_window(key: GameplayPredictionKey) -> bool:
	if key == null or _reserved:
		return false
	for index: int in range(_window_stack.size()):
		if _window_stack[index].same_as(key):
			_window_stack.remove_at(index)
			if strict_reservations or under(key).is_empty():
				_entity_by_key.erase(_encode(key))
			return true
	return false


## Write down one thing this machine did ahead of the answer.
##
## An operation that names no guess of its own belongs to the innermost open
## window, which is what a window is for. One that names a guess keeps it: an
## operation deriving from a key inside somebody else's window is still that
## key's, and quietly re-parenting it would unwind it at the wrong time.
func record(operation: GameplayPredictionOperation) -> void:
	if operation == null or strict_reservations or is_mutating() or _written.has(operation):
		return
	if operation.key == null or not operation.key.is_valid():
		operation.key = current_window()
	if operation.key == null or not operation.key.is_valid():
		return
	var entity: int = _entity_for(operation.key)
	if not has_capacity(entity):
		return
	if entity > 0:
		if _entity_by_key.size() >= MAX_OPERATIONS + MAX_WINDOWS and not _entity_by_key.has(_encode(operation.key)):
			return
		_entity_by_key[_encode(operation.key)] = entity
	_append(operation, entity)


func _entity_for(key: GameplayPredictionKey) -> int:
	for cursor: GameplayPredictionKey in key.chain():
		var encoded: String = _encode(cursor)
		if _entity_by_key.has(encoded):
			return _entity_by_key[encoded]
	return 0


## Everything done under a key or because of it, newest first.
##
## Newest first because that is the order it has to come off in: the spark
## before the cooldown, the cooldown before the cost. Undoing them in the order
## they were written would take the ground out before what was standing on it.
func under(key: GameplayPredictionKey) -> Array[GameplayPredictionOperation]:
	var standing: Array[GameplayPredictionOperation] = []
	if key == null:
		return standing
	for index: int in range(_written.size() - 1, -1, -1):
		var operation: GameplayPredictionOperation = _written[index]
		if operation.key.same_as(key) or operation.key.depends_on(key):
			standing.append(operation)
	return standing


## The authority agreed. The guess is now everybody's state.
##
## The operations are marked and dropped rather than replayed. Replaying them
## against the authoritative answer that follows would apply everything twice,
## which is the double cost this whole layer exists to make impossible; marking
## them first means a rejection arriving afterwards - a duplicate, a reorder -
## cannot reverse what has already been agreed.
func accept(key: GameplayPredictionKey) -> int:
	if is_mutating():
		return 0
	var bound: Array[GameplayPredictionOperation] = under(key)
	for operation: GameplayPredictionOperation in bound:
		operation.accepted = true
	_forget(bound, key)
	return bound.size()


## Strict network leases answer independently. A parent confirmation cannot
## accept a child's independently outstanding speculative writes.
func accept_separate(key: GameplayPredictionKey, leases: Dictionary[int, bool]) -> int:
	if is_mutating() or key == null:
		return 0
	var accepted: Array[GameplayPredictionOperation] = []
	for operation: GameplayPredictionOperation in under(key):
		var belongs: bool = false
		for ancestor: GameplayPredictionKey in operation.key.chain():
			if ancestor.same_as(key):
				belongs = true
				break
			if ancestor.peer == key.peer and leases.has(ancestor.value):
				break
		if belongs:
			operation.accepted = true
			accepted.append(operation)
	for operation: GameplayPredictionOperation in accepted:
		_release(operation)
		_entity_by_key.erase(_encode(operation.key))
	close_window(key)
	_entity_by_key.erase(_encode(key))
	return accepted.size()


## The authority refused. Put back everything that stood on the guess.
##
## In dependency order, and only the parts still owed: an operation already
## accepted is not this machine's to take back, and reversing it would undo
## state the authority itself sent.
func reject(key: GameplayPredictionKey, asc: AbilitySystemComponent) -> int:
	return reject_with(key, GodotPredictionReversal.new(asc))


func reject_with(key: GameplayPredictionKey, target: GameplayPredictionReversalPort) -> int:
	return reject_detailed_with(key, target).reversed_count


func reject_detailed(key: GameplayPredictionKey, asc: AbilitySystemComponent) -> GameplayPredictionRejection:
	return reject_detailed_with(key, GodotPredictionReversal.new(asc))


func reject_detailed_with(
	key: GameplayPredictionKey, target: GameplayPredictionReversalPort
) -> GameplayPredictionRejection:
	return _settle(key, target, null, null)


func reject_routed(key: GameplayPredictionKey, fallback: GameplayNetEntityId, exchange: GameplayNetExchangePort) -> GameplayPredictionRejection:
	return _settle(key, null, fallback, exchange)


func _settle(key: GameplayPredictionKey, default_target: GameplayPredictionReversalPort, fallback: GameplayNetEntityId, exchange: GameplayNetExchangePort) -> GameplayPredictionRejection:
	var entities: Array[int] = []
	if is_mutating():
		if fallback != null:
			entities.append(fallback.value)
		return GameplayPredictionRejection.new(0, 0, 1, entities)
	var owed: Array[GameplayPredictionOperation] = under(key)
	var routes: Array[int] = []
	for operation: GameplayPredictionOperation in owed:
		var value: int = _routes.get(operation, 0)
		routes.append(value if value > 0 or fallback == null else fallback.value)
	var destinations: Dictionary[int, GameplayPredictionReversalPort] = {}
	if exchange != null:
		for route: int in routes:
			if not destinations.has(route):
				destinations[route] = exchange.resolve_prediction_target(GameplayNetEntityId.of(route))
	# Retire the settled windows and detach their operations before callbacks.
	# A recursive response must not reverse the same operation a second time.
	_settling = true
	_forget(owed, key)
	var reversed_count: int = 0
	var no_change: int = 0
	var unresolved: int = 0
	for index: int in owed.size():
		var operation: GameplayPredictionOperation = owed[index]
		var target: GameplayPredictionReversalPort = default_target
		if exchange != null:
			target = destinations.get(routes[index])
			if not _still_routed(target, exchange, routes[index]):
				target = null
		if operation.reverse_with(target):
			reversed_count += 1
			for earlier: int in range(index + 1, owed.size()):
				if routes[earlier] == routes[index]:
					owed[earlier].rebase_after(operation, target)
		elif operation.needs_no_compensation():
			no_change += 1
		else:
			unresolved += 1
			if routes[index] > 0 and not entities.has(routes[index]):
				if exchange == null or _still_routed(destinations.get(routes[index]), exchange, routes[index]):
					entities.append(routes[index])
	_settling = false
	if entities.is_empty():
		return GameplayPredictionRejection.new(reversed_count, no_change, unresolved)
	return GameplayPredictionRejection.new(reversed_count, no_change, unresolved, entities)


## Do not resolve debt against a replacement occupant after a callback.
func _still_routed(
	pinned: GameplayPredictionReversalPort, exchange: GameplayNetExchangePort, route: int
) -> bool:
	if pinned == null or not pinned.is_available():
		return false
	var current: GameplayPredictionReversalPort = exchange.resolve_prediction_target(GameplayNetEntityId.of(route))
	if current == null or not current.is_available():
		return false
	if pinned.target_identity() == 0:
		return current == pinned
	return current.target_identity() == pinned.target_identity() and current.target_generation() == pinned.target_generation()


## Drop what has been answered for, and close the window it was open under.
##
## Closing it here is what makes a second answer harmless: a window left open
## under a guess that has been settled would go on attributing later work to
## a key nothing is waiting on, and the next rejection would unwind it.
func _forget(
	operations: Array[GameplayPredictionOperation], key: GameplayPredictionKey
) -> void:
	for operation: GameplayPredictionOperation in operations:
		_release(operation)
		_entity_by_key.erase(_encode(operation.key))
	if key != null:
		_entity_by_key.erase(_encode(key))
		for index: int in range(_window_stack.size() - 1, -1, -1):
			var window: GameplayPredictionKey = _window_stack[index]
			if window.same_as(key) or window.depends_on(key):
				_window_stack.remove_at(index)
				_entity_by_key.erase(_encode(window))


## Forget one entity's debt: its pending operations, its open windows, and
## which keys were ever its own - R7-03.
##
## An entity id is reused the moment it is detached and re-attached to
## somebody else, and a key on its own is a peer and a number - nothing about
## it says which character predicted it. Without this, a guess this entity
## made and never heard back on stayed in the journal under its old id, and a
## late answer arriving after the id had a new occupant unwound - or looked
## for something to put back on - whoever that occupant now was rather than
## whoever actually made the guess. Called from `detach()`'s purge, the way
## `registry.forget_entity` and `activation.forget` already forget everything
## else this runtime keeps per entity.
##
## Only keys this entity's own windows were opened under - direct
## registration, not the parent chain a nested window stands on. A window
## nested under this entity's guess is answering for whichever entity it was
## itself opened for, which can be a different one: the chain is a rollback
## dependency between guesses, not a claim that they are about the same
## character.
func forget_entity(entity: GameplayNetEntityId) -> void:
	if entity == null or not entity.is_valid():
		return
	if _reserved and _reserved_entity == entity.value:
		abort_active()
	var mine: Array[String] = []
	for encoded: String in _entity_by_key:
		if _entity_by_key[encoded] == entity.value:
			mine.append(encoded)
	for operation: GameplayPredictionOperation in _written.duplicate():
		if _routes.get(operation, 0) == entity.value or mine.has(_encode(operation.key)):
			_release(operation)

	for index: int in range(_window_stack.size() - 1, -1, -1):
		if mine.has(_encode(_window_stack[index])):
			_window_stack.remove_at(index)

	for encoded: String in mine:
		_entity_by_key.erase(encoded)


## How much this machine still owes an answer on.
func size() -> int:
	return _written.size()


func is_empty() -> bool:
	return _written.is_empty()


func clear() -> void:
	abort_active()
	_written.clear()
	_routes.clear()
	_counts.clear()
	_window_stack.clear()
	_entity_by_key.clear()
