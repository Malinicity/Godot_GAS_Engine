## The one place the ability system talks to another machine.
##
## Everything that crosses a network goes through here: grants, revokes, a
## client asking to activate, the authority answering, and the state that
## follows. Nothing in `effects/` or `abilities/` sends anything, and that is
## the point rather than a tidiness preference - RPCs scattered through a
## system are a system whose network behaviour can only be read by reading all
## of it, and whose authority rules end up written slightly differently in
## eleven places.
##
## It owns no transport. Messages come out of `message_ready` and go in through
## `receive()`, and how they travel is the game's business: this addon has no
## opinion about ENet, Steam, WebRTC or a recording of yesterday's match, and a
## runtime that picked one would be untestable without it.
##
## What it does own is the refusals. Every message is checked for direction,
## for ownership and for having been seen before, and a message that fails any
## of those is dropped rather than half-applied.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetworkRuntime extends GameplayNetworkReceiveApi

## Enable before attaching entities or establishing a transport. Strict mode
## refuses entity ID recycling; use fresh IDs for new incarnations.
func enable_strict_authority() -> bool:
	if registry.entity_count() != 0 or transport != null:
		return false
	activation.require_effective_grants = true
	journal.strict_reservations = true
	return true
func forget_peer(id: int) -> void:
	transport_generation += 1
	_highest.erase(id)
	_seen.erase(id)
	state.forget_peer(id)
	activation.forget_peer(id)
	if activation.require_effective_grants and not is_authority() and id == AUTHORITY_PEER:
		_prediction_settlement.abandon()


## Start carrying messages over this transport, and stop using the last one.
##
## Disconnected before connected: binding twice used to leave two connections to
## the same signal, and every packet then arrived twice - which for an
## activation request is one ability activating twice.
func set_transport(value: GameplayNetTransport) -> void:
	if transport == value:
		return
	if value != null and not value.configure_sessions(activation.require_effective_grants):
		_refuse(null, REASON_POLICY)
		return
	transport_generation += 1
	if transport != null:
		transport.packet_received.disconnect(_on_packet_received)
		transport.peer_departed.disconnect(forget_peer)
		transport.session_established.disconnect(_prediction_settlement.reconnected)
	transport = null
	_highest.clear()
	_seen.clear()
	state.reset_delivery()
	activation.clear_intents()
	if activation.require_effective_grants and not is_authority():
		_prediction_settlement.abandon()
	batching.discard()
	transport = value
	if transport != null:
		transport.packet_received.connect(_on_packet_received)
		transport.peer_departed.connect(forget_peer)
		transport.session_established.connect(_prediction_settlement.reconnected)


#region Several messages that arrive together
## The rules live in GameplayNetBatchRuntime; these are the names a caller
## knows.
func begin_batch(atomic: bool = true) -> void:
	batching.begin(atomic)
func end_batch() -> bool:
	return batching.finish()
func is_batching() -> bool:
	return batching.is_gathering()


## Close a batch somebody left open, from wherever this runtime is being ticked.
##
## One route, and it is this one: the runtime is a RefCounted with no frame of
## its own, and inventing a `_process` for it would make every game that holds
## one hold a Node. Whoever ticks the ability system calls this.
func flush_deferred_batch() -> bool:
	return batching.flush()
#endregion


#region On and off the wire
## The names this machine agrees with its peers about, which is what lets a tag
## cross as a position in a table rather than as its text.
##
## The project's own tags by default, which two builds of one project share. A
## game that adds names - its attribute names, say - adds the same ones on every
## machine: a packet written against a different table is refused as a protocol
## mismatch rather than read as some other tag.
var names: GameplayNetNames = GameplayNetNames.from_project()


## Gather before announcing: signal-based transports must see the wrapper
## only, otherwise they would deliver every member twice.
func publish(message: GameplayNetMessage) -> bool:
	return causal_trace.observe(GameplayIngressLedger.Kind.NETWORK_PUBLISH, message, peer, transport_generation, _publication.publish.bind(message))

func can_publish(message: GameplayNetMessage) -> bool:
	return _publication.can_publish(message)


## Every state baseline and its dependent deltas travel reliably.
func _must_arrive(_message: GameplayNetMessage) -> bool:
	return true


## A packet arrived. Whatever it decodes to goes through the one door.
func _on_packet_received(packet: PackedByteArray, from_peer: int) -> void:
	receive_packet(packet, from_peer)


## Bytes that arrived from `from_peer`, decoded against this machine's own names
## and handed to the door a real packet reaches.
##
## Public because anything that carries packets without being a transport - a
## test's link, a replay - has to reach the same decode a transport does, or it
## proves the crossing against a table this machine does not hold.
##
## A packet that does not decode is refused with the codec's own reason rather
## than dropped: a peer sending a version this build does not speak, or written
## against names this machine does not hold, is a thing somebody has to be able
## to find out.
func receive_packet(packet: PackedByteArray, from_peer: int) -> bool:
	var message: GameplayNetMessage = GameplayNetCodec.decode(packet, names)
	if message == null:
		return causal_trace.observe(GameplayIngressLedger.Kind.NETWORK_DECODE_REFUSED, null, from_peer, transport_generation, _decode_refused.bind(GameplayNetCodec.last_refusal))
	return receive_from_peer(message, from_peer)


func _decode_refused(reason: StringName) -> bool:
	message_refused.emit(null, reason)
	return false
#endregion


func _init() -> void:
	_publication = GodotNetPublication.new(self)
	_prediction_settlement = GodotNetPredictionSettlement.new(self)
	journal.reservation_unresolved.connect(_prediction_settlement.reservation_unresolved)
	var command: GodotNetCommand = GodotNetCommand.new(self)
	requests.exchange = command
	var exchange: GodotNetExchange = GodotNetExchange.new(self)
	state.exchange = exchange
	batching.exchange = exchange
	activation.exchange = command
	activation.requests = requests

## Hosts without processed ASCs call this explicitly from their simulation loop.
func poll_network() -> void:
	_prediction_settlement.poll()


#region Wiring
## Put a component on the network under an id, and tell it who to talk through.
##
## The component keeps exactly one reference to a runtime, or null. More than
## one would be a component two authorities disagree about; a reference held
## somewhere else would be a component whose network can be changed without it
## knowing. Refused outright, before the registry is ever touched, when
## another runtime already holds that reference: registering the entity first
## and setting the reference after would leave this registry believing it owns
## an entity a second runtime's registry believes the same thing about.
func attach(
	asc: AbilitySystemComponent,
	id: GameplayNetEntityId,
	owner_peer: int = GameplayNetRegistry.NO_PEER
) -> bool:
	if asc != null and asc.network != null and asc.network != self:
		return false
	if activation.require_effective_grants and (id == null or _retired_entity_ids.has(id.value) or _retired_entity_ids.size() + registry.entity_count() >= MAX_STRICT_ENTITY_IDS):
		return false
	if not registry.register_entity(id, asc, owner_peer):
		return false
	asc.network = self
	_prediction_settlement.attached(id)
	return true


## Let go of one entity: the reference back to this runtime, and everything
## this runtime itself remembers about it. An id reused for a different
## character afterward starts from nothing rather than inheriting a run
## counter, a duplicate-message fingerprint or a stale reading that were
## really about whoever had it before.
func detach(asc: AbilitySystemComponent) -> void:
	if asc == null:
		return
	var id: GameplayNetEntityId = registry.entity_for(asc)
	_purge_entity_bookkeeping(id)
	if asc.network == self:
		asc.network = null


func _purge_entity_bookkeeping(id: GameplayNetEntityId) -> void:
	if id == null or not id.is_valid():
		return
	if activation.require_effective_grants:
		_retired_entity_ids[id.value] = true
	registry.forget_entity(id)
	state.forget(id)
	activation.forget(id)
	# R7-03: a guess this entity made and never heard back on, forgotten by
	# id rather than left in the journal for whoever this id is reused for
	# next to inherit a late answer against.
	pending_intents.forget_entity(id.value)
	journal.forget_entity(id)


## Let go of everything. A runtime kept alive by a scene that has ended is a
## scene that cannot be freed.
##
## In this order: every component still pointing here is told first, while the
## registry that answers `registered_ascs()` still can - clearing the registry
## before that would let go of the very list this loop reads. The transport is
## unbound next, so a packet arriving after this call cannot invoke a runtime
## that is in the middle of forgetting itself. Only then are the caches
## cleared, which is safe to do in any order once nothing outside this object
## still has a reason to ask them anything.
func dispose() -> void:
	for asc: AbilitySystemComponent in registry.registered_ascs():
		if is_instance_valid(asc) and asc.network == self:
			asc.network = null
	set_transport(null)
	registry.clear()
	_highest.clear()
	_seen.clear()
	state.forget()
	activation.clear()
	_retired_entity_ids.clear()
	batching.discard()
	pending_intents.drain()
	journal.clear()
#endregion


#region What the authority says
## Grant an ability to an entity, and tell the peers. Lives in
## `GameplayNetActivationRuntime` with the rest of the conversation it opens.
func grant(id: GameplayNetEntityId, definition: Resource) -> bool:
	return activation.grant(id, definition)


func revoke(id: GameplayNetEntityId, definition: Resource) -> bool:
	return activation.revoke(id, definition)
#endregion


#region What a client asks for
## Ask to activate, or run it, or neither - whichever the grant's policy says.
## Lives in `GameplayNetActivationRuntime`; this is the name a caller knows.
func start(asc: AbilitySystemComponent, definition: Resource) -> GameplayNetAuthority.Start:
	return activation.start(GodotNetActor.new(asc, registry.entity_for(asc)), definition)


## Letting go of an ability that replicates its input directly.
##
## Its own door because an activation request has no opposite, and an ability
## whose meaning is in the release - a charge, a hold - needs one. The rule
## lives in GameplayNetRequestRuntime with the rest of what a client asks for.
func release(asc: AbilitySystemComponent, definition: Resource) -> bool:
	return requests.release(GodotNetActor.new(asc, registry.entity_for(asc)), definition)
#endregion


#region What the peers are told about state
## Everything about an entity, as this peer may be told it.
func snapshot_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage:
	return state.snapshot_for(id, to_peer)


## What changed since that peer was last told, or null when nothing did.
func delta_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage:
	return state.delta_for(id, to_peer)
#endregion


#region What a client sends beyond a request
## The five of them live in GameplayNetRequestRuntime; these are the names a
## caller already knows, kept so that moving the layer moved nothing else.
func send_target_data(
	id: GameplayNetEntityId,
	data: GameplayAbilityTargetData,
	activation: GameplayNetActivationId = null,
	key: GameplayPredictionKey = null
) -> GameplayNetMessage:
	return requests.target_data(id, data, activation, key)


func send_generic_confirm(id: GameplayNetEntityId) -> GameplayNetMessage:
	return requests.generic_confirm(id)


func send_generic_cancel(id: GameplayNetEntityId) -> GameplayNetMessage:
	return requests.generic_cancel(id)


func send_gameplay_event(
	id: GameplayNetEntityId, event: GameplayEventData
) -> GameplayNetMessage:
	return requests.gameplay_event(id, event)


func send_input(
	id: GameplayNetEntityId, definition: Resource, input_id: int, pressed: bool
) -> GameplayNetMessage:
	return requests.input(id, definition, input_id, pressed)
#endregion
