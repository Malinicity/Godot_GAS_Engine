## Entity-scoped monotonic identity allocation; separate instance per registry.
## Binding and terminal retirement are owned here, not by individual handles.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEntityIdentitySequence extends RefCounted

var _owner_identity: int = 0
var _next_id: int = 1
var _closed: bool = false


func bind_owner(identity: int) -> void:
	if not _closed and _owner_identity == 0:
		_owner_identity = identity


func owner_identity() -> int:
	return _owner_identity


func issue() -> int:
	if _closed or _owner_identity == 0:
		return 0
	var issued: int = _next_id
	_next_id += 1
	return issued


func owns(owner: int, identity: int) -> bool:
	return not _closed and _owner_identity != 0 and owner == _owner_identity and identity != 0


func close() -> void:
	_closed = true
	_owner_identity = 0
