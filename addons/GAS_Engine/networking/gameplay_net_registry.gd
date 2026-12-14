## The two tables that turn a name into a thing, and back.
##
## A message names an entity and a definition. This machine has an
## AbilitySystemComponent and a Resource. Neither pair is derivable from the
## other - that is the whole reason net ids exist - so the mapping is a table
## somebody fills in, and this is it.
##
## Entities are registered by whoever knows: the authority assigns the id and
## every peer registers its own node under the id it was told. Definitions
## register themselves, because their id is derived from where they live, but
## they are still registered rather than trusted: a hash collides, and two
## abilities answering one id is a thing to refuse at start-up rather than
## discover when the wrong one activates.
##
## Ownership lives here too, next to what it is about. Which peer owns an
## entity is the question every authority rule ends up asking, and an answer
## kept somewhere else is an answer that can disagree with the entity table it
## is about.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetRegistry extends RefCounted

const NO_PEER: int = GameplayNetRegistrationLedger.NO_PEER

## What an entity registered without an opinion is: whatever the runtime says.
##
## Its own value rather than one of the modes, because "no opinion" and "MIXED"
## are different things - an entity that asked for MIXED keeps it when the
## runtime's default changes, and one that asked for nothing follows.
const RUNTIME_DEFAULT: int = GameplayNetRegistrationLedger.RUNTIME_DEFAULT

const COLLISION: String = (
	"GAS_Engine: net definition id %d is claimed by both %s and %s. "
	+ "Rename one of them: two definitions answering one id is one of them "
	+ "activating in place of the other."
)

## Keyed by the id's value rather than by the id object, because two ids for
## one entity are two objects and a dictionary would keep both.
var _bindings: GodotNetEntityBindings = GodotNetEntityBindings.new()

## Scene bindings are local; the ledger owns all identity and routing decisions.
var _registration: GameplayNetRegistrationLedger = GameplayNetRegistrationLedger.new()
var _routing_epoch: int = 0


func routing_epoch() -> int:
	return _routing_epoch
var _definition_by_id: Dictionary[int, Resource] = {}

## What a local effect handle is called on the wire.
##
## Mapped and not converted, which is the difference the phase draws: a
## handle names an application in one process, this names it on every
## machine that heard about it, and a number counted here is the one thing
## that can be both. Local hash buckets preserve object identity without
## keeping the retired handle itself alive.
class EffectAlias extends RefCounted:
	var reference: WeakRef = null
	var wire_id: int = 0

# Local hash buckets only; collisions are resolved by the actual weak reference.
# Neither the hash nor a native identity crosses the wire.
var _net_effect_by_handle: Dictionary[int, Array] = {}
const ALIAS_SWEEP_INTERVAL: int = 128
var _effects_named: int = 0


#region Entities
## Put a component under an id, owned by a peer.
##
## Refuses an id that already names a different component, and refuses a
## component that already answers to a different id - both directions of the
## same bijection, and a hand-maintained check could only ever see the first
## of them: nothing before this read `_entity_by_asc` back, so a second id for
## one ASC quietly took over half the mapping and left the other half stale.
## An entity told about is either both tables agreeing, or neither is written.
##
## Re-registering the same pair is not a refusal - a peer told twice about an
## entity it already has is an ordinary thing on a network, and treating it as
## an error would make every retransmission an error - but only when what is
## being said about it has not changed. An owner or a replication mode that
## has is a transfer, not a retransmission, and a transfer goes through
## `set_owner()` or `set_replication_mode()`, which is where a caller that
## meant one finds out whether it happened rather than having it happen
## silently inside a call that looks like a repeat.
func register_entity(
	id: GameplayNetEntityId,
	asc: AbilitySystemComponent,
	owner_peer: int = NO_PEER,
	replication_mode: int = RUNTIME_DEFAULT
) -> bool:
	if id == null or not id.is_valid() or not is_instance_valid(asc):
		return false
	var token: int = _bindings.propose_token(asc)
	if not _registration.register_entity(id.value, token, owner_peer, replication_mode):
		return false
	_bindings.bind(id.value, asc, token)
	_routing_epoch += 1
	return true


## Change who owns an entity already registered here. False for an id nobody
## registered: setting ownership on an entity that names nothing is a mistake
## worth learning about, the same reason `set_replication_mode` refuses one.
func set_owner(id: GameplayNetEntityId, new_owner_peer: int) -> bool:
	if id == null or not _registration.set_owner(id.value, new_owner_peer):
		return false
	_routing_epoch += 1
	return true


#region How much is said about one entity
## Say how much to replicate about this entity, whatever the runtime's default.
##
## A boss whose every attribute matters and a crowd of villagers whose health
## bar is the whole of what anybody sees are two different amounts of network,
## and a runtime with one setting makes a game choose the expensive one for
## everybody. False for an entity nobody registered: setting a mode on an id
## that names nothing is a mistake worth learning about.
func set_replication_mode(
	id: GameplayNetEntityId, mode: GameplayNetReplication.Mode
) -> bool:
	if id == null or not _registration.set_mode(id.value, int(mode)):
		return false
	_routing_epoch += 1
	return true


## How much is said about this entity, or `fallback` when it has no say of its
## own.
##
## The fallback is handed in rather than read from a runtime: this registry
## knows what each entity asked for and nothing about whose default it is.
func replication_mode_for(
	id: GameplayNetEntityId, fallback: GameplayNetReplication.Mode
) -> GameplayNetReplication.Mode:
	if id == null:
		return fallback
	return _registration.mode_for(id.value, int(fallback)) as GameplayNetReplication.Mode


## Forget what this entity asked for, so it follows the runtime again.
func clear_replication_mode(id: GameplayNetEntityId) -> bool:
	if id == null or not _registration.clear_mode(id.value):
		return false
	_routing_epoch += 1
	return true
#endregion


## Forget everything this registry itself knows about an entity: which
## component it names, who owns it, and how much is said about it. Reused
## under the same id afterward, the next occupant starts from nothing rather
## than inheriting an opinion this registry formed about whoever had it before.
func forget_entity(id: GameplayNetEntityId) -> void:
	if id == null:
		return
	_bindings.forget(id.value)
	_registration.forget_entity(id.value)
	_routing_epoch += 1


## Every component this registry currently names, for a runtime tearing itself
## down that has to tell each one it is no longer theirs.
func registered_ascs() -> Array[AbilitySystemComponent]:
	return _bindings.owners()


## The component an id names here, or null when this machine has none.
##
## Null is an ordinary answer, not a failure: a client is told about entities
## it has not spawned yet, and a message about one it does not have is a
## message to drop rather than to act on halfway.
func asc_for(id: GameplayNetEntityId) -> AbilitySystemComponent:
	if id == null or not id.is_valid():
		return null
	return _bindings.resolve(id.value)


func entity_for(asc: AbilitySystemComponent) -> GameplayNetEntityId:
	if not is_instance_valid(asc):
		return GameplayNetEntityId.new()
	return GameplayNetEntityId.of(_registration.entity_of(_bindings.existing_token(asc)))


## Which peer owns an entity, or NO_PEER when nobody does.
##
## An entity nobody owns is ordinary - a monster, a door, anything the
## authority drives - and it is not the same as an entity owned by peer zero.
func owner_of(id: GameplayNetEntityId) -> int:
	return _registration.owner_of(id.value) if id != null else NO_PEER


func is_owned_by(id: GameplayNetEntityId, by_peer: int) -> bool:
	return by_peer != NO_PEER and owner_of(id) == by_peer


func entity_count() -> int:
	return _bindings.count()
#endregion


#region Definitions
## Register a definition and hand back the id both machines will call it.
##
## Refuses a collision rather than overwriting: two definitions answering one
## id is one of them activating in place of the other, and that is a thing to
## find out about at start-up with both names in hand.
func register_definition(definition: Resource) -> GameplayNetDefinitionId:
	var id: GameplayNetDefinitionId = GameplayNetDefinitionId.of_resource(definition)
	if not id.is_valid():
		return id

	if not _registration.claim_definition(id.value, definition.resource_path):
		push_error(COLLISION % [id.value, _registration.path_for(id.value), definition.resource_path])
		return GameplayNetDefinitionId.new()

	_definition_by_id[id.value] = definition
	return id


## What an id names here, or null when this machine has not registered it.
func definition_for(id: GameplayNetDefinitionId) -> Resource:
	if id == null or not id.is_valid():
		return null
	var found: Resource = _definition_by_id.get(id.value)
	return found


func definition_count() -> int:
	return _definition_by_id.size()


## The wire name for a local effect handle, assigned the first time it is
## asked for and the same one every time after.
##
## Counted rather than derived. There is nothing about an application to
## derive a stable number from - it is one moment on one machine - so the
## authority counts and everyone else is told, which is the same shape the
## entity ids have and for the same reason.
func net_effect_id(handle: GameplayEffectHandle) -> int:
	if handle == null:
		return GameplayNetEffectState.NONE
	var key: int = hash(handle)
	var bucket: Array = _net_effect_by_handle.get(key, [])
	for alias: EffectAlias in bucket:
		if alias.reference.get_ref() == handle:
			return alias.wire_id
	_effects_named += 1
	var entry: EffectAlias = EffectAlias.new()
	entry.reference = weakref(handle)
	entry.wire_id = _effects_named
	bucket.append(entry)
	_net_effect_by_handle[key] = bucket
	if _effects_named % ALIAS_SWEEP_INTERVAL == 0:
		_sweep_effect_aliases()
	return entry.wire_id
#endregion


## Let go of everything, for a runtime being torn down.
##
## A registry holding components is a registry keeping a whole scene's worth of
## nodes reachable, which is the leak this addon has already had once.
func clear() -> void:
	_routing_epoch += 1
	_bindings.clear()
	_registration.clear()
	_definition_by_id.clear()
	_net_effect_by_handle.clear()


## Retired handles must not be kept alive by an observation registry. Keep
## aliases stable while a handle is reachable, and sweep dead entries in batches.
func _sweep_effect_aliases() -> void:
	for key: int in _net_effect_by_handle.keys():
		var bucket: Array = _net_effect_by_handle[key]
		for index: int in range(bucket.size() - 1, -1, -1):
			var entry: EffectAlias = bucket[index]
			if entry.reference.get_ref() == null:
				bucket.remove_at(index)
		if bucket.is_empty():
			_net_effect_by_handle.erase(key)
