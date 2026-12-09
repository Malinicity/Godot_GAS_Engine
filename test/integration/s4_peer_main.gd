## Separate-process S4 scenario; all gameplay messages cross real ENet.
## @meta_license: GAS_Engine Community Use License 1.0
extends SceneTree

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")
const EffectFactory = preload("res://test/fixtures/test_effect_factory.gd")
const HEALTH: StringName = &"health"
const ENTITY: int = 101
const PROBE_SEQUENCE: int = 987654
const DEADLINE_MSEC: int = 45000

class FaultCarrier extends GameplayNetTransportMultiplayer:
	var names: GameplayNetNames = GameplayNetNames.from_project()
	var dropped: int = 0
	var reordered: int = 0
	var duplicated: int = 0
	var drop_request: bool = false
	var drop_ack: bool = false
	var hold_confirm: bool = false
	var held: PackedByteArray = PackedByteArray()

	func send(packet: PackedByteArray, to_peer: int, reliable: bool = true, channel: int = 0) -> bool:
		var message: GameplayNetMessage = GameplayNetCodec.decode(packet, names)
		if message == null:
			return false
		if (drop_request and message.kind == GameplayNetMessage.Kind.ACTIVATION_REQUEST) or (drop_ack and message.kind == GameplayNetMessage.Kind.STATE_ACK):
			drop_request = false if message.kind == GameplayNetMessage.Kind.ACTIVATION_REQUEST else drop_request
			drop_ack = false if message.kind == GameplayNetMessage.Kind.STATE_ACK else drop_ack
			dropped += 1
			return true
		if hold_confirm and message.kind == GameplayNetMessage.Kind.ACTIVATION_CONFIRM:
			hold_confirm = false
			held = packet.duplicate()
			return true
		var sent: bool = super.send(packet, to_peer, reliable, channel)
		if sent and not held.is_empty() and message.kind == GameplayNetMessage.Kind.ACTIVATION_FINISHED:
			var delayed: PackedByteArray = held
			held = PackedByteArray()
			if not super.send(delayed, to_peer, reliable, channel):
				return false
			reordered += 1
			if not super.send(packet, to_peer, reliable, channel):
				return false
			duplicated += 1
		return sent

var role: String = ""
var work: String = ""
var deadline: int = 0
var stage: int = 0
var socket: ENetMultiplayerPeer = null
var api: SceneMultiplayer = null
var carrier: FaultCarrier = null
var runtime: GameplayNetworkRuntime = null
var fixture: ASCFixture = null
var source: Resource = null
var probe: ProbeAbility = null
var latest: GameplayNetState = null
var admissions: int = 0
var terminals: int = 0
var terminal_success: bool = false
var old_frame: PackedByteArray = PackedByteArray()
var raw_probes: int = 0
var admitted_probes: int = 0
var previous_observer: int = 0
var owner_peer: int = 0
var started: bool = false
var stopped: bool = false
var entity: GameplayNetEntityId = GameplayNetEntityId.of(ENTITY)

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() == 2:
		role = args[0]
		work = args[1]
	deadline = Time.get_ticks_msec() + DEADLINE_MSEC

func _path(name: String) -> String:
	return work.path_join(name + ".txt")

func _read(name: String) -> String:
	return FileAccess.get_file_as_string(_path(name)).strip_edges() if FileAccess.file_exists(_path(name)) else ""

func _mark(name: String, value: String = "1") -> void:
	var temp: String = _path(name) + ".tmp"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		_fail("cannot write marker " + name)
		return
	file.store_string(value)
	file.close()
	if DirAccess.rename_absolute(temp, _path(name)) != OK:
		_fail("cannot publish marker " + name)

func _fail(reason: String) -> void:
	if stopped:
		return
	stopped = true
	printerr("S4_FAIL ", role, ": ", reason)
	quit(1)

func _finish() -> void:
	if stopped:
		return
	stopped = true
	print("S4_PASS ", role, " pid=", OS.get_process_id())
	quit(0)

func _process(_delta: float) -> bool:
	if stopped:
		return true
	if Time.get_ticks_msec() >= deadline:
		_fail("deadline at stage %d" % stage)
		return true
	if not started:
		started = true
		if role not in ["authority", "owner", "observer"] or work.is_empty():
			_fail("invalid process arguments")
			return true
		_mark(role + "_pid", str(OS.get_process_id()))
		if not _open():
			_fail("cannot open ENet")
			return true
	if api != null and api.multiplayer_peer != null:
		api.poll()
	if runtime != null:
		runtime.poll_network()
	match role:
		"authority": _authority()
		"owner": _owner()
		"observer": _observer()
	return stopped

func _open() -> bool:
	socket = ENetMultiplayerPeer.new()
	var result: Error = socket.create_server(0, 2) if role == "authority" else socket.create_client("127.0.0.1", int(_read("port")))
	if result != OK:
		return false
	api = SceneMultiplayer.new()
	api.root_path = root.get_path()
	api.multiplayer_peer = socket
	carrier = FaultCarrier.new()
	if not carrier.bind(api):
		return false
	runtime = GameplayNetworkRuntime.new()
	runtime.role = GameplayNetAuthority.Role.AUTHORITY if role == "authority" else GameplayNetAuthority.Role.CLIENT
	runtime.peer = carrier.local_peer()
	if not runtime.enable_strict_authority():
		return false
	runtime.replication_mode = GameplayNetReplication.Mode.MIXED
	runtime.set_transport(carrier)
	if runtime.transport != carrier:
		return false
	runtime.state_applied.connect(_state)
	runtime.activation_answered.connect(_admitted)
	runtime.activation_terminal.connect(_terminal)
	if role == "authority":
		carrier.hold_confirm = true
		api.peer_packet.connect(_raw_packet)
		carrier.packet_received.connect(_admitted_packet)
		_mark("port", str(socket.get_host().get_local_port()))
	return true

func _attach(owns: int) -> bool:
	fixture = Fixture.create(role)
	root.add_child(fixture.owner)
	fixture.asc.set_process(false)
	if not runtime.attach(fixture.asc, entity, owns):
		return false
	var handle: GameplayAbilityHandle
	if _read("source_mode") == "script":
		var code: GDScript = preload("res://test/fixtures/s5_predicted_ability.gd")
		source = code
		runtime.registry.register_definition(code)
		handle = fixture.asc.give_ability_script(code)
	else:
		var scene: PackedScene = AbilityFactory.net_ability(GameplayAbility.NetExecutionPolicy.LOCAL_PREDICTED, "res://test_only/s4_process_probe.tscn")
		source = scene
		runtime.registry.register_definition(scene)
		handle = fixture.asc.give_ability(scene)
	var spec: GameplayAbilitySpec = fixture.asc.get_ability_spec(handle)
	probe = spec.per_actor_instance as ProbeAbility if spec != null else null
	return probe != null

func _state(_id: GameplayNetEntityId, reading: GameplayNetState) -> void:
	latest = reading

func _admitted(_key: GameplayPredictionKey, _run: GameplayNetActivationId, accepted: bool) -> void:
	if not accepted:
		_fail("activation rejected")
	admissions += 1

func _terminal(_key: GameplayPredictionKey, _run: GameplayNetActivationId, success: bool) -> void:
	terminals += 1
	terminal_success = success

func _matches(health: float, private_effects: bool) -> bool:
	if latest == null or not latest.attributes.has(HEALTH) or fixture == null or not is_instance_valid(fixture.asc):
		return false
	var reading: float = latest.attributes[HEALTH]
	return is_equal_approx(reading, health) and is_equal_approx(fixture.base_of(HEALTH), health) and (not latest.effects.is_empty()) == private_effects

func _authority() -> void:
	match stage:
		0:
			owner_peer = int(_read("owner_peer"))
			if owner_peer <= 0 or not carrier.session_ready(owner_peer):
				return
			if not _attach(owner_peer):
				_fail("authority attach")
				return
			fixture.set_base(HEALTH, 70.0)
			var effect: GameplayEffect = EffectFactory.infinite([] as Array[GameplayEffectModifier])
			effect.take_over_path("res://test_only/s4_process_effect.tres")
			EffectFactory.apply(fixture.asc, effect)
			_mark("authority_ready")
			stage = 1
		1:
			previous_observer = int(_read("observer_peer"))
			if previous_observer <= 0 or _read("owner_initial").is_empty() or _read("observer_initial").is_empty() or _read("owner_terminal").is_empty():
				return
			if raw_probes != 1 or admitted_probes != 1:
				return
			if probe.activations != 1 or carrier.reordered != 1 or carrier.duplicated != 1:
				_fail("authority execution or fault counts")
				return
			if not _record_activation_trace(false):
				_fail("authority activation trace missing")
				return
			_mark("disconnect_observer")
			socket.disconnect_peer(previous_observer)
			stage = 2
		2:
			if carrier.session_ready(previous_observer):
				return
			_mark("observer_gone")
			stage = 3
		3:
			var replacement: int = int(_read("replacement_peer"))
			if replacement <= 0 or not carrier.session_ready(replacement) or _read("observer_rejoined").is_empty() or raw_probes < 2:
				return
			if admitted_probes != 1 or raw_probes != 2:
				_fail("old session frame reached authenticated ingress")
				return
			fixture.set_base(HEALTH, 63.0)
			if not runtime.registry.set_owner(entity, replacement):
				_fail("ownership transfer")
				return
			_mark("transferred")
			stage = 4
		4:
			if _read("owner_final") != "63|0" or _read("observer_final") != "63|1":
				return
			if probe.activations != 1 or not is_equal_approx(fixture.base_of(HEALTH), 63.0):
				_fail("authority did not converge")
				return
			_mark("authority_final", "63|1|2|1|1|1")
			_finish()

func _owner() -> void:
	match stage:
		0:
			if not carrier.session_ready(1):
				return
			_mark("owner_peer", str(runtime.peer))
			stage = 1
		1:
			if _read("authority_ready").is_empty():
				return
			carrier.drop_ack = true
			if not _attach(runtime.peer):
				_fail("owner attach")
				return
			stage = 2
		2:
			if not _matches(70.0, true):
				return
			_mark("owner_initial")
			carrier.drop_request = true
			var decision: GameplayNetAuthority.Start = runtime.start(fixture.asc, source)
			if decision != GameplayNetAuthority.Start.PREDICT_AND_ASK:
				_fail("owner activation was not admitted locally")
				return
			stage = 3
		3:
			if terminals == 0:
				return
			if admissions != 1 or terminals != 1 or not terminal_success or carrier.dropped != 2 or runtime.pending_intents.size() != 0:
				_fail("terminal correlation or deliberate loss")
				return
			if not _record_activation_trace(true):
				_fail("owner activation trace missing")
				return
			_mark("owner_terminal", "1|1|2")
			stage = 4
		4:
			if _read("transferred").is_empty() or not _matches(63.0, false):
				return
			if terminals != 1 or admissions != 1:
				_fail("duplicate terminal publication")
				return
			_mark("owner_final", "63|0")
			stage = 5
		5:
			if not _read("authority_final").is_empty():
				_finish()

func _observer() -> void:
	match stage:
		0:
			if not carrier.session_ready(1) or _read("authority_ready").is_empty():
				return
			_mark("observer_peer", str(runtime.peer))
			if not _attach(int(_read("owner_peer"))):
				_fail("observer attach")
				return
			stage = 1
		1:
			if not _matches(70.0, false):
				return
			_mark("observer_initial")
			var message: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.GENERIC_CONFIRM, entity)
			message.sequence = PROBE_SEQUENCE
			var bytes: PackedByteArray = GameplayNetCodec.encode(message, runtime.names)
			old_frame = carrier._sessions.wrap(1, bytes)
			if old_frame.is_empty() or api.send_bytes(old_frame, 1) != OK:
				_fail("initial replay probe")
				return
			stage = 2
		2:
			if _read("disconnect_observer").is_empty():
				return
			_close()
			stage = 3
		3:
			if _read("observer_gone").is_empty():
				return
			if not _open():
				_fail("observer reconnect")
				return
			stage = 4
		4:
			if not carrier.session_ready(1):
				return
			_mark("replacement_peer", str(runtime.peer))
			if not _attach(int(_read("owner_peer"))):
				_fail("replacement attach")
				return
			if api.send_bytes(old_frame, 1) != OK:
				_fail("replay transmission")
				return
			stage = 5
		5:
			if not _matches(70.0, false):
				return
			_mark("observer_rejoined")
			stage = 6
		6:
			if _read("transferred").is_empty() or not _matches(63.0, true):
				return
			if admissions != 0 or terminals != 0:
				_fail("private activation answer reached observer")
				return
			_mark("observer_final", "63|1")
			stage = 7
		7:
			if not _read("authority_final").is_empty():
				_finish()


## Compare wire identity, not process-local span IDs or epochs.
func _record_activation_trace(is_owner: bool) -> bool:
	var request_kind: GameplayIngressLedger.Kind = GameplayIngressLedger.Kind.NETWORK_PUBLISH if is_owner else GameplayIngressLedger.Kind.NETWORK_RECEIVE
	var terminal_kind: GameplayIngressLedger.Kind = GameplayIngressLedger.Kind.NETWORK_RECEIVE if is_owner else GameplayIngressLedger.Kind.NETWORK_PUBLISH
	var request: String = ""
	var terminal: String = ""
	for span: GameplayIngressLedger.Span in runtime.causal_trace.recent():
		if not span.accepted or span.network_entity != ENTITY or span.prediction_peer <= 0 or span.prediction_value <= 0 or span.packet_sequence <= 0:
			continue
		if span.kind == request_kind and span.subject_id == GameplayNetMessage.Kind.ACTIVATION_REQUEST:
			request = _wire_identity(span)
		if span.kind == terminal_kind and span.subject_id == GameplayNetMessage.Kind.ACTIVATION_FINISHED:
			terminal = _wire_identity(span)
	if request.is_empty() or terminal.is_empty():
		return false
	_mark(role + "_trace_request", request)
	_mark(role + "_trace_terminal", terminal)
	return true

func _wire_identity(span: GameplayIngressLedger.Span) -> String:
	return "%d|%d|%d|%d|%d|%d" % [span.network_entity, span.packet_sequence, span.network_definition, span.prediction_peer, span.prediction_value, span.network_run]

func _raw_packet(_peer: int, packet: PackedByteArray) -> void:
	var offset: int = GameplayNetSessionEnvelope.HEADER_BYTES + GameplayNetSessionEnvelope.TOKEN_BYTES
	if packet.size() <= offset or packet[2] != GameplayNetSessionEnvelope.Kind.DATA:
		return
	_adjudicate_probe(packet.slice(offset), false)

func _admitted_packet(packet: PackedByteArray, _peer: int) -> void:
	_adjudicate_probe(packet, true)

func _adjudicate_probe(packet: PackedByteArray, admitted: bool) -> void:
	var message: GameplayNetMessage = GameplayNetCodec.decode(packet, runtime.names)
	if message == null or message.kind != GameplayNetMessage.Kind.GENERIC_CONFIRM or message.sequence != PROBE_SEQUENCE:
		return
	if admitted:
		admitted_probes += 1
	else:
		raw_probes += 1

func _close() -> void:
	if runtime != null:
		runtime.dispose()
	if carrier != null:
		carrier.unbind()
	if api != null:
		api.multiplayer_peer = null
	if socket != null:
		socket.close()
	if fixture != null:
		fixture.destroy()
	fixture = null
	probe = null
	source = null
	latest = null
	runtime = null
	carrier = null
	api = null
	socket = null

func _finalize() -> void:
	_close()
