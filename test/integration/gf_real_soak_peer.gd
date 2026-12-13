## Preserve the complete S4 protocol scenario, then exercise sustained real ENet replication.
## @meta_license: GAS_Engine Community Use License 1.0
extends "res://test/integration/s4_peer_main.gd"

const SOAK_ROUNDS: int = 101
const SOAK_EFFECTS: int = 1000
const SOAK_TICKS: int = 128
const SOAK_ATTACK: StringName = &"attack"
const SOAK_PERIOD: float = 0.25

var round_index: int = 0
var client_index: int = 0
var base_attack: float = 0.0
var replacement_peer: int = 0
var round_started: int = 0
var next_publish: int = 0
var round_usec: Array[int] = []
var object_counts: Array[int] = []
var static_bytes: Array[int] = []
var soak_reading: GameplayNetState = null


func _initialize() -> void:
	super._initialize()
	deadline = Time.get_ticks_msec() + 240000


# state_applied delivers the wire delta, not a complete reading. Rebuild
# an independent recipient view across both snapshots and deltas.
func _state(id: GameplayNetEntityId, reading: GameplayNetState) -> void:
	super._state(id, reading)
	soak_reading = GameplayNetState.merge_readings(soak_reading, reading)


func _close() -> void:
	soak_reading = null
	super._close()


func _authority() -> void:
	if stage < 4:
		super._authority()
		return
	if stage == 4:
		if _read("owner_final") != "63|0" or _read("observer_final") != "63|1":
			return
		if probe.activations != 1 or not is_equal_approx(fixture.base_of(HEALTH), 63.0):
			_fail("authority did not converge before soak")
			return
		_mark("authority_final", "63|1|2|1|1|1")
		if not _prepare_soak():
			_fail("cannot establish periodic soak load")
			return
		stage = 5
	_tick_soak()


func _prepare_soak() -> bool:
	replacement_peer = int(_read("replacement_peer"))
	if replacement_peer <= 0:
		return false
	var periodic: GameplayEffect = EffectFactory.periodic(
		[EffectFactory.add(SOAK_ATTACK, 1.0)], 1000.0, SOAK_PERIOD
	)
	var standing: GameplayEffect = EffectFactory.duration([], 1000.0)
	periodic.resource_path = "res://test_only/gf_enet_periodic.tres"
	standing.resource_path = "res://test_only/gf_enet_standing.tres"
	for index: int in SOAK_EFFECTS - 1:
		var active: ActiveGameplayEffect = EffectFactory.apply(
			fixture.asc, periodic if index < SOAK_TICKS else standing
		)
		if active == null:
			return false
	if fixture.asc.get_active_effects().size() != SOAK_EFFECTS:
		return false
	base_attack = fixture.base_of(SOAK_ATTACK)
	_mark("gf_soak_base", str(base_attack))
	return true


func _tick_soak() -> void:
	if _read("gf_owner_%d" % round_index) == str(round_index) and _read("gf_observer_%d" % round_index) == str(round_index):
		if round_index > 0:
			round_usec.append(Time.get_ticks_usec() - round_started)
			object_counts.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
			static_bytes.append(int(Performance.get_monitor(Performance.MEMORY_STATIC)))
		if round_index == SOAK_ROUNDS:
			_mark("gf_soak_authority", JSON.stringify({
				"rounds": SOAK_ROUNDS, "effects": SOAK_EFFECTS,
				"ticks": round_index * SOAK_TICKS, "round_usec": round_usec,
				"object_counts": object_counts, "static_bytes": static_bytes,
			}))
			_finish()
			return
		round_index += 1
		round_started = Time.get_ticks_usec()
		fixture.asc.scheduler.advance_time(SOAK_PERIOD)
		if not _authority_matches():
			_fail("periodic authority divergence at round %d" % round_index)
			return
		next_publish = 0
	var now: int = Time.get_ticks_msec()
	if now >= next_publish:
		next_publish = now + 100
		runtime.delta_for(entity, owner_peer)
		runtime.delta_for(entity, replacement_peer)


func _authority_matches() -> bool:
	var expected: float = base_attack + float(round_index * SOAK_TICKS)
	return (
		fixture.asc.scheduler.last_paid_ticks == SOAK_TICKS
		and is_equal_approx(fixture.base_of(SOAK_ATTACK), expected)
		and is_equal_approx(fixture.current_of(SOAK_ATTACK), expected)
		and fixture.asc.get_active_effects().size() == SOAK_EFFECTS
	)


func _owner() -> void:
	if stage < 5:
		super._owner()
		return
	_observe_soak(0)


func _observer() -> void:
	if stage < 7:
		super._observer()
		return
	_observe_soak(SOAK_EFFECTS)


func _observe_soak(expected_effects: int) -> void:
	if client_index > SOAK_ROUNDS:
		if not _read("gf_soak_authority").is_empty():
			_finish()
		return
	var starting: String = _read("gf_soak_base")
	if starting.is_empty() or soak_reading == null or fixture == null:
		return
	var expected: float = starting.to_float() + float(client_index * SOAK_TICKS)
	if (
		not soak_reading.attributes.has(SOAK_ATTACK)
		or not is_equal_approx(soak_reading.attributes[SOAK_ATTACK], expected)
		or not is_equal_approx(fixture.base_of(SOAK_ATTACK), expected)
		or not is_equal_approx(fixture.current_of(SOAK_ATTACK), expected)
		or soak_reading.effects.size() != expected_effects
	):
		return
	if client_index == 0 and role == "owner":
		# The original S4 already drops two messages. Drop an additional
		# acknowledgement under load to exercise retransmission and convergence.
		carrier.drop_ack = true
	if client_index == SOAK_ROUNDS:
		_mark("gf_%s_drops" % role, str(carrier.dropped))
	_mark("gf_%s_%d" % [role, client_index], str(client_index))
	client_index += 1
