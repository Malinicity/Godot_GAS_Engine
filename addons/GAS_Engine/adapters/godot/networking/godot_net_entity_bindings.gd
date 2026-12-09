## Native weak scene bindings. Local tokens are allocated here and never serialized.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotNetEntityBindings extends RefCounted


class Binding extends RefCounted:
	var object_key: int = 0
	var token: int = 0
	var scene: WeakRef = null

	func owner() -> AbilitySystemComponent:
		var reference: Object = scene.get_ref() if scene != null else null
		return reference as AbilitySystemComponent


var _by_entity: Dictionary[int, Binding] = {}
var _by_object: Dictionary[int, Binding] = {}
var _next_token: int = 0


## This key is solely a native lookup acceleration, never a registration token.
func existing_token(owner: AbilitySystemComponent) -> int:
	if not is_instance_valid(owner):
		return 0
	var row: Binding = _by_object.get(owner.get_instance_id())
	return row.token if row != null and row.owner() == owner else 0


func propose_token(owner: AbilitySystemComponent) -> int:
	if not is_instance_valid(owner):
		return 0
	var existing: int = existing_token(owner)
	if existing != 0:
		return existing
	_next_token += 1
	return _next_token


## Called only after the ledger accepts the entity/token/owner/mode tuple.
func bind(entity: int, owner: AbilitySystemComponent, token: int) -> void:
	var row: Binding = _by_entity.get(entity)
	if row != null:
		return
	row = Binding.new()
	row.object_key = owner.get_instance_id()
	row.token = token
	row.scene = weakref(owner)
	_by_entity[entity] = row
	_by_object[row.object_key] = row


func resolve(entity: int) -> AbilitySystemComponent:
	var row: Binding = _by_entity.get(entity)
	return row.owner() if row != null else null


func forget(entity: int) -> void:
	var row: Binding = _by_entity.get(entity)
	if row == null:
		return
	if _by_object.get(row.object_key) == row:
		_by_object.erase(row.object_key)
	_by_entity.erase(entity)


func owners() -> Array[AbilitySystemComponent]:
	var found: Array[AbilitySystemComponent] = []
	for row: Binding in _by_entity.values():
		var owner: AbilitySystemComponent = row.owner()
		if is_instance_valid(owner):
			found.append(owner)
	return found


func count() -> int:
	return _by_entity.size()


func clear() -> void:
	_by_entity.clear()
	_by_object.clear()
