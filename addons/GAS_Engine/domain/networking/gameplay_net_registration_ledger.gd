## Scalar identity, ownership and definition-name registration. Local tokens never travel on the wire.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetRegistrationLedger extends RefCounted

const NO_PEER: int = -1
const RUNTIME_DEFAULT: int = -1

var _local_by_entity: Dictionary[int, int] = {}
var _entity_by_local: Dictionary[int, int] = {}
var _owners: Dictionary[int, int] = {}
var _modes: Dictionary[int, int] = {}
var _definition_paths: Dictionary[int, String] = {}


func register_entity(entity: int, local: int, owner: int, mode: int) -> bool:
	if entity == 0 or local == 0:
		return false
	if _local_by_entity.has(entity):
		if _local_by_entity[entity] != local or owner_of(entity) != owner:
			return false
		return mode == RUNTIME_DEFAULT or mode_for(entity, RUNTIME_DEFAULT) == mode
	if _entity_by_local.has(local):
		return false
	_local_by_entity[entity] = local
	_entity_by_local[local] = entity
	_owners[entity] = owner
	if mode != RUNTIME_DEFAULT:
		_modes[entity] = mode
	return true


func entity_of(local: int) -> int:
	return _entity_by_local.get(local, 0)


func owner_of(entity: int) -> int:
	return _owners.get(entity, NO_PEER)


func set_owner(entity: int, peer: int) -> bool:
	if not _local_by_entity.has(entity):
		return false
	_owners[entity] = peer
	return true


func set_mode(entity: int, mode: int) -> bool:
	if not _local_by_entity.has(entity):
		return false
	_modes[entity] = mode
	return true


func mode_for(entity: int, fallback: int) -> int:
	return _modes.get(entity, fallback)


func clear_mode(entity: int) -> bool:
	return _modes.erase(entity)


func forget_entity(entity: int) -> void:
	if _local_by_entity.has(entity):
		_entity_by_local.erase(_local_by_entity[entity])
		_local_by_entity.erase(entity)
	_owners.erase(entity)
	_modes.erase(entity)


func claim_definition(id: int, path: String) -> bool:
	if id == 0 or path.is_empty():
		return false
	if _definition_paths.has(id) and _definition_paths[id] != path:
		return false
	_definition_paths[id] = path
	return true


func path_for(id: int) -> String:
	return _definition_paths.get(id, "")


func clear() -> void:
	_local_by_entity.clear()
	_entity_by_local.clear()
	_owners.clear()
	_modes.clear()
	_definition_paths.clear()
