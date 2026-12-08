## Three independent SceneMultiplayer instances over actual loopback UDP.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const EffectFactory = preload("res://test/fixtures/test_effect_factory.gd")
const HEALTH: StringName = &"health"
const WAIT_MSEC: int = 5000

## Faults are injected at the carrier seam, with all delivered bytes still
## crossing the real ENet socket and strict session envelope.
class FaultCarrier extends GameplayNetTransportMultiplayer:
	var hold_snapshot: bool = false
	var drop_ack: bool = false
	var held: PackedByteArray = PackedByteArray()
	var reordered: int = 0
	var dropped: int = 0
	var names: GameplayNetNames = GameplayNetNames.from_project()

	func send(packet: PackedByteArray, to_peer: int, reliable: bool = true, channel: int = 0) -> bool:
		var message: GameplayNetMessage = GameplayNetCodec.decode(packet, names)
		if message != null and message.kind == GameplayNetMessage.Kind.STATE_ACK and drop_ack:
			drop_ack = false
			dropped += 1
			return true
		if message != null and message.kind == GameplayNetMessage.Kind.STATE_SNAPSHOT and hold_snapshot:
			hold_snapshot = false
			held = packet.duplicate()
			return true
		var sent: bool = super.send(packet, to_peer, reliable, channel)
		if message != null and message.kind == GameplayNetMessage.Kind.STATE_SNAPSHOT and not held.is_empty() and sent:
			var delayed: PackedByteArray = held
			held = PackedByteArray()
			var late: bool = super.send(delayed, to_peer, reliable, channel)
			var duplicate: bool = super.send(packet, to_peer, reliable, channel)
			if late and duplicate:
				reordered += 1
			return late and duplicate
		return sent


var _roots: Array[Node] = []
var _peers: Array[ENetMultiplayerPeer] = []
var _apis: Array[SceneMultiplayer] = []
var _transports: Array[FaultCarrier] = []
var _runtimes: Array[GameplayNetworkRuntime] = []
var _owner_reads: Array[GameplayNetState] = []
var _watcher_reads: Array[GameplayNetState] = []


func after_each() -> void:
	for runtime: GameplayNetworkRuntime in _runtimes:
		runtime.dispose()
	for carrier: GameplayNetTransportMultiplayer in _transports:
		carrier.unbind()
	for api: SceneMultiplayer in _apis:
		api.multiplayer_peer = null
	for socket: ENetMultiplayerPeer in _peers:
		socket.close()
	_runtimes.clear()
	_transports.clear()
	_apis.clear()
	_peers.clear()
	_roots.clear()
	_owner_reads.clear()
	_watcher_reads.clear()


func _machine(socket: ENetMultiplayerPeer, role: GameplayNetAuthority.Role) -> GameplayNetworkRuntime:
	# SceneMultiplayer created outside SceneTree.set_multiplayer() has no
	# root path. Even raw peer_packet delivery requires a valid scene root.
	# Give each peer its own live subtree and keep explicit polling below.
	var peer_root: Node = Node.new()
	peer_root.name = "S4PeerRoot_%d" % _roots.size()
	add_child_autofree(peer_root)
	_roots.append(peer_root)
	_peers.append(socket)
	var api: SceneMultiplayer = SceneMultiplayer.new()
	api.root_path = peer_root.get_path()
	api.multiplayer_peer = socket
	assert_eq(api.root_path, peer_root.get_path(), "custom multiplayer root is initialized before polling")
	_apis.append(api)
	var carrier: FaultCarrier = FaultCarrier.new()
	assert_true(carrier.bind(api), "ENet carrier binds the initialized API")
	_transports.append(carrier)
	var runtime: GameplayNetworkRuntime = GameplayNetworkRuntime.new()
	runtime.role = role
	runtime.peer = carrier.local_peer()
	runtime.replication_mode = GameplayNetReplication.Mode.MIXED
	assert_true(runtime.enable_strict_authority())
	runtime.set_transport(carrier)
	assert_true(runtime.transport == carrier, "strict runtime accepts the session carrier")
	_runtimes.append(runtime)
	return runtime


func _pump_until(predicate: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + WAIT_MSEC
	while Time.get_ticks_msec() < deadline:
		for api: SceneMultiplayer in _apis:
			if api.multiplayer_peer != null:
				api.poll()
		for runtime: GameplayNetworkRuntime in _runtimes:
			runtime.poll_network()
		if predicate.call() == true:
			return true
		await get_tree().process_frame
	return false


func _entity(runtime: GameplayNetworkRuntime, id: GameplayNetEntityId, owner: int) -> ASCFixture:
	var index: int = _runtimes.find(runtime)
	var fixture: ASCFixture = Fixture.create("S4Peer_%d" % index)
	_roots[index].add_child(fixture.owner)
	fixture.asc.set_process(false)
	assert_true(runtime.attach(fixture.asc, id, owner))
	return fixture


func test_authority_owner_and_late_observer_over_enet() -> void:
	var host: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var started: Error = host.create_server(0, 2)
	assert_eq(started, OK)
	if started != OK:
		return
	var authority: GameplayNetworkRuntime = _machine(host, GameplayNetAuthority.Role.AUTHORITY)
	var port: int = host.get_host().get_local_port()
	var owner_socket: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var joined: Error = owner_socket.create_client("127.0.0.1", port)
	assert_eq(joined, OK)
	if joined != OK:
		return
	var owner: GameplayNetworkRuntime = _machine(owner_socket, GameplayNetAuthority.Role.CLIENT)
	var connected: bool = await _pump_until(func() -> bool: return _transports[1].session_ready(1))
	assert_true(connected, "strict owner handshake over ENet")
	if not connected:
		return
	var id: GameplayNetEntityId = GameplayNetEntityId.of(101)
	var source: ASCFixture = _entity(authority, id, owner.peer)
	source.set_base(HEALTH, 70.0)
	var effect: GameplayEffect = EffectFactory.infinite([] as Array[GameplayEffectModifier])
	effect.take_over_path("res://test_only/s4_private_effect.tres")
	EffectFactory.apply(source.asc, effect)
	owner.state_applied.connect(func(_id: GameplayNetEntityId, reading: GameplayNetState) -> void: _owner_reads.append(reading))
	_transports[0].hold_snapshot = true
	_transports[1].drop_ack = true
	_entity(owner, id, owner.peer)
	var synced: bool = await _pump_until(func() -> bool: return not _owner_reads.is_empty())
	assert_true(synced, "owner receives correlated initial state")
	if not synced:
		return
	var opening_owner: GameplayNetState = _owner_reads[_owner_reads.size() - 1]
	assert_gt(opening_owner.effects.size(), 0)
	assert_eq(_transports[0].reordered, 1, "delayed and duplicate snapshots crossed ENet")
	assert_eq(_transports[1].dropped, 1, "the first ACK was deliberately lost")

	var watcher_socket: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	joined = watcher_socket.create_client("127.0.0.1", port)
	assert_eq(joined, OK)
	if joined != OK:
		return
	var watcher: GameplayNetworkRuntime = _machine(watcher_socket, GameplayNetAuthority.Role.CLIENT)
	connected = await _pump_until(func() -> bool: return _transports[2].session_ready(1))
	assert_true(connected, "late observer handshake over ENet")
	if not connected:
		return
	watcher.state_applied.connect(func(_id: GameplayNetEntityId, reading: GameplayNetState) -> void: _watcher_reads.append(reading))
	_entity(watcher, id, owner.peer)
	synced = await _pump_until(func() -> bool: return not _watcher_reads.is_empty())
	assert_true(synced, "late observer receives correlated initial state")
	if not synced:
		return
	var final_watcher: GameplayNetState = _watcher_reads[_watcher_reads.size() - 1]
	var final_owner: GameplayNetState = _owner_reads[_owner_reads.size() - 1]
	assert_eq(final_watcher.effects.size(), 0)
	# Dictionary.get() returns Variant even on a typed dictionary. Index the
	# typed values only when present, preserving the failing sentinel otherwise.
	var watcher_health: float = final_watcher.attributes[HEALTH] if final_watcher.attributes.has(HEALTH) else -1.0
	var owner_health: float = final_owner.attributes[HEALTH] if final_owner.attributes.has(HEALTH) else -1.0
	assert_almost_eq(watcher_health, 70.0, 0.01)
	assert_almost_eq(owner_health, 70.0, 0.01)

	# Replace the observer's real transport connection, then rejoin while
	# the authority and owner remain live. No old client session is reused.
	var previous_peer: int = watcher.peer
	host.disconnect_peer(previous_peer)
	var departed: bool = await _pump_until(func() -> bool: return not _transports[0].session_ready(previous_peer))
	assert_true(departed, "authority retires the disconnected observer session")
	if not departed:
		return
	watcher.dispose()
	_transports[2].unbind()
	_apis[2].multiplayer_peer = null
	watcher_socket.close()
	var replacement_socket: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	joined = replacement_socket.create_client("127.0.0.1", port)
	assert_eq(joined, OK)
	if joined != OK:
		return
	var replacement: GameplayNetworkRuntime = _machine(replacement_socket, GameplayNetAuthority.Role.CLIENT)
	connected = await _pump_until(func() -> bool: return _transports[3].session_ready(1))
	assert_true(connected, "replacement observer establishes a fresh session")
	if not connected:
		return
	_watcher_reads.clear()
	replacement.state_applied.connect(func(_id: GameplayNetEntityId, reading: GameplayNetState) -> void: _watcher_reads.append(reading))
	_entity(replacement, id, owner.peer)
	synced = await _pump_until(func() -> bool: return not _watcher_reads.is_empty())
	assert_true(synced, "replacement receives the observer projection")
	if not synced:
		return
	var rejoined: GameplayNetState = _watcher_reads[_watcher_reads.size() - 1]
	assert_eq(rejoined.effects.size(), 0)
	assert_true(authority.registry.set_owner(id, replacement.peer))
	var transferred: bool = await _pump_until(func() -> bool:
		var old_read: GameplayNetState = _owner_reads[_owner_reads.size() - 1]
		var new_read: GameplayNetState = _watcher_reads[_watcher_reads.size() - 1]
		return old_read.effects.is_empty() and not new_read.effects.is_empty()
	)
	assert_true(transferred, "ownership change refreshes both recipient projections without another explicit snapshot")
