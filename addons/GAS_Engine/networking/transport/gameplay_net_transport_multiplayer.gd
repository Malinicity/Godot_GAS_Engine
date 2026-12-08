## The transport over Godot's own SceneMultiplayer.
##
## `send_bytes` and `peer_packet`, which is the raw-packet half of Godot's
## networking rather than the RPC half. RPCs are a Node-shaped API: they need a
## node path both peers agree on, and the ability system is a component that may
## live anywhere in anybody's scene. Bytes need nobody to agree about a tree.
##
## Object decoding is never enabled. Godot can put an Object in a packet and
## take one out again, and a peer that allowed it would be constructing whatever
## class the far side named. This addon's codec builds messages by hand from
## numbers and strings, and this transport does not undo that.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetTransportMultiplayer extends GameplayNetTransport

## Godot's own multiplayer, or null before anybody bound one.
var api: SceneMultiplayer = null
var _sessions: GameplayNetSessionEnvelope = GameplayNetSessionEnvelope.new()
var _bound_peer: MultiplayerPeer = null
## Set before bind, on all peers. Legacy raw codec carriers are explicit.
var require_sessions: bool = false
func configure_sessions(required: bool) -> bool:
	# A new runtime must not inherit an established carrier's replay window.
	if required and require_sessions and not _sessions.established_peers().is_empty():
		return false
	if require_sessions != required:
		_sessions.reset()
		require_sessions = required
	return true


func session_ready(peer: int) -> bool:
	return _can_exchange() and (_sessions.ready(peer) if require_sessions else peers().has(peer))


## Start using this SceneMultiplayer, and stop using whatever was there.
##
## Disconnected before connected, and the same way round every time: binding
## twice used to leave two connections to `peer_packet`, and every packet then
## arrived twice - which for an activation request is one ability activating
## twice and for a state delta is nothing at all, so it was only ever noticed by
## the half that hurt.
func bind(scene_multiplayer: SceneMultiplayer) -> bool:
	if require_sessions and api != null and api == scene_multiplayer and _bound_peer == api.multiplayer_peer:
		return true
	_unbind()
	api = scene_multiplayer
	if api == null:
		return false
	# Never enabled, and said out loud here so that a project that turned it on
	# elsewhere is turning it off for this transport rather than inheriting it.
	_bound_peer = api.multiplayer_peer
	api.allow_object_decoding = false
	api.peer_packet.connect(_on_peer_packet)
	api.peer_disconnected.connect(_on_peer_departed)
	api.peer_connected.connect(_on_peer_joined)
	poll_sessions()
	return true


## Let go of the multiplayer this was using.
##
## A transport that outlives its SceneMultiplayer and still holds a callable
## into it is the leak shape the dispose work in F5.1.2 was about.
func unbind() -> void:
	_unbind()


func send(
	packet: PackedByteArray,
	to_peer: int,
	reliable: bool = true,
	channel: int = 0
) -> bool:
	if not _can_exchange() or packet.is_empty():
		return false
	# Ordered even when unreliable: a state reading that arrives after a newer
	# one is worse than one that never arrives, and the message's own sequence
	# is the last line of defence rather than the first.
	var mode: MultiplayerPeer.TransferMode = (
		MultiplayerPeer.TRANSFER_MODE_RELIABLE
		if reliable
		else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	)
	var framed: PackedByteArray = _sessions.wrap(to_peer, packet) if require_sessions else packet
	return not framed.is_empty() and api.send_bytes(framed, to_peer, mode, channel) == OK


func _can_exchange() -> bool:
	return api != null and api.multiplayer_peer != null and api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func local_peer() -> int:
	if api == null or api.multiplayer_peer == null or api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return GameplayNetRegistry.NO_PEER
	return api.get_unique_id()


func peers() -> Array[int]:
	var found: Array[int] = []
	if not _can_exchange():
		return found
	for id: int in api.get_peers():
		found.append(id)
	return found


## Whether this is actually on a network.
##
## A SceneMultiplayer with nobody on the far side still has a peer - Godot fits
## an offline one so that single-player code paths work unchanged - so "has a
## peer" answers yes off a network. What is asked is whether the peer is a real
## one.
func is_connected_to_network() -> bool:
	if api == null or api.multiplayer_peer == null:
		return false
	return not (api.multiplayer_peer is OfflineMultiplayerPeer) and _can_exchange()


func poll_sessions() -> void:
	if not require_sessions or not _can_exchange() or local_peer() == 1 or not peers().has(1):
		return
	_send_session_frame(1, _sessions.client_hello(1, Time.get_ticks_msec()))


func _on_peer_joined(_id: int) -> void:
	poll_sessions()


func _send_session_frame(id: int, packet: PackedByteArray) -> void:
	if _can_exchange() and not packet.is_empty():
		api.send_bytes(packet, id, MultiplayerPeer.TRANSFER_MODE_RELIABLE, 0)


func _on_peer_packet(id: int, packet: PackedByteArray) -> void:
	if not require_sessions:
		packet_received.emit(packet, id)
		return
	if local_peer() != 1 and id != 1:
		return
	var reading: GameplayNetSessionEnvelope.Reading = _sessions.read(id, local_peer() == 1, packet)
	_send_session_frame(id, reading.reply)
	if reading.established:
		session_established.emit(id)
	if not reading.payload.is_empty():
		packet_received.emit(reading.payload, id)


func _on_peer_departed(id: int) -> void:
	_sessions.forget(id)
	peer_departed.emit(id)


func _unbind() -> void:
	var departed: Array[int] = []
	if require_sessions:
		departed.assign(_sessions.established_peers())
	if api != null:
		if api.peer_packet.is_connected(_on_peer_packet):
			api.peer_packet.disconnect(_on_peer_packet)
		if api.peer_disconnected.is_connected(_on_peer_departed):
			api.peer_disconnected.disconnect(_on_peer_departed)
		if api.peer_connected.is_connected(_on_peer_joined):
			api.peer_connected.disconnect(_on_peer_joined)
	_sessions.reset()
	api = null
	_bound_peer = null
	for id: int in departed:
		peer_departed.emit(id)
