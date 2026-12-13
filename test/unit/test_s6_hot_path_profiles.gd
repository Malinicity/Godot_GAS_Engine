## S6 high-load timings with independent samples and exact reference answers.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const Probe = preload("res://test/fixtures/probe_ability.gd")
const OUT: String = "res://artifacts/gates/full/s6-hot-paths"
const SAMPLES: int = 101
const LOAD: int = 1000
const ATTACK: StringName = &"attack"


func test_dense_wire_delta_and_binary_codec_match_linear_reference() -> void:
	var linear: GameplayPerfProbe = GameplayPerfProbe.new()
	var indexed: GameplayPerfProbe = GameplayPerfProbe.new()
	var encoded: GameplayPerfProbe = GameplayPerfProbe.new()
	var decoded: GameplayPerfProbe = GameplayPerfProbe.new()
	# One excluded warmup plus independent states for every timed sample.
	for sample: int in SAMPLES + 1:
		var previous: GameplayNetState = _reading(sample, false)
		var current: GameplayNetState = _reading(sample, true)
		var started: int = Time.get_ticks_usec()
		var expected: GameplayNetState = _linear_delta(previous, current)
		var linear_us: int = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		var actual: GameplayNetState = GameplayNetReplication.delta_between(previous, current)
		var indexed_us: int = Time.get_ticks_usec() - started
		_assert_effect_delta(actual, expected)
		var message: GameplayNetMessage = GameplayNetMessage.of(
			GameplayNetMessage.Kind.STATE_SNAPSHOT, GameplayNetEntityId.of(1)
		)
		message.state = current
		message.sequence = sample + 1
		started = Time.get_ticks_usec()
		var packet: PackedByteArray = GameplayNetCodec.encode(message)
		var encode_us: int = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		var restored: GameplayNetMessage = GameplayNetCodec.decode(packet)
		var decode_us: int = Time.get_ticks_usec() - started
		assert_false(packet.is_empty())
		assert_not_null(restored)
		if restored != null:
			assert_not_null(restored.state)
		if restored != null and restored.state != null:
			assert_eq(restored.state.effects.size(), current.effects.size())
			# Independent oracle and full wire order, not just aggregate count.
			var differences: int = 0
			for row: int in mini(restored.state.effects.size(), current.effects.size()):
				if not restored.state.effects[row].same_as(current.effects[row]):
					differences += 1
			assert_eq(differences, 0)
		if sample > 0:
			linear.samples.append(float(linear_us))
			indexed.samples.append(float(indexed_us))
			encoded.samples.append(float(encode_us))
			decoded.samples.append(float(decode_us))
	var profiles: Dictionary[String, GameplayPerfProbe] = {"linear_delta": linear, "indexed_delta": indexed,
		"encode_snapshot": encoded, "decode_snapshot": decoded}
	_write_profiles("wire", profiles)


func _reading(seed_value: int, changed: bool) -> GameplayNetState:
	var reading: GameplayNetState = GameplayNetState.snapshot()
	for offset: int in LOAD:
		var identity: int = LOAD - offset if changed else offset + 1
		if changed and identity % 10 == 0:
			identity += LOAD
		var row: GameplayNetEffectState = GameplayNetEffectState.of(identity, 1 + identity % 7)
		row.stack_count = 1 + (seed_value + identity) % 4
		if changed and identity % 5 == 0:
			row.inhibited = true
		reading.effects.append(row)
	return reading


## Reference intentionally uses a first-match linear lookup and the original
## sequence order. It does not use the candidate's dictionary.
func _linear_delta(previous: GameplayNetState, current: GameplayNetState) -> GameplayNetState:
	var result: GameplayNetState = GameplayNetState.delta()
	for row: GameplayNetEffectState in current.effects:
		var old: GameplayNetEffectState = previous.effect(row.id)
		if not row.same_as(old):
			result.effects.append(row.copied())
	for row: GameplayNetEffectState in previous.effects:
		if current.effect(row.id) == null:
			result.ended_effects.append(row.id)
	return result


func _assert_effect_delta(actual: GameplayNetState, expected: GameplayNetState) -> void:
	assert_eq(actual.ended_effects, expected.ended_effects)
	assert_eq(actual.effects.size(), expected.effects.size())
	var mismatches: int = 0
	for index: int in mini(actual.effects.size(), expected.effects.size()):
		if not actual.effects[index].same_as(expected.effects[index]):
			mismatches += 1
	assert_eq(mismatches, 0)


func test_delta_preserves_first_duplicate_lookup_and_detached_values() -> void:
	var previous: GameplayNetState = GameplayNetState.snapshot()
	var current: GameplayNetState = GameplayNetState.snapshot()
	var first: GameplayNetEffectState = GameplayNetEffectState.of(2, 1)
	var second: GameplayNetEffectState = first.copied()
	second.stack_count = 3
	previous.effects = [first, second]
	current.effects = [second.copied()]
	previous.abilities = [1, 1, 2]
	current.abilities = [3, 3, 2]
	var actual: GameplayNetState = GameplayNetReplication.delta_between(previous, current)
	_assert_effect_delta(actual, _linear_delta(previous, current))
	assert_eq(actual.abilities, [3, 3] as Array[int])
	assert_eq(actual.revoked_abilities, [1, 1] as Array[int])
	assert_eq(actual.effects.size(), 1)
	if not actual.effects.is_empty():
		actual.effects[0].stack_count = 7
		assert_eq(current.effects[0].stack_count, 3)


func test_channel_partition_preserves_unpartitioned_arithmetic_and_order() -> void:
	var linear: GameplayPerfProbe = GameplayPerfProbe.new()
	var indexed: GameplayPerfProbe = GameplayPerfProbe.new()
	for sample: int in SAMPLES + 1:
		var contributions: Array[AttributeModifierContribution] = _contributions(sample)
		var ceiling: int = sample % AttributeAggregateMath.CHANNELS
		var policy: AttributeSet.AggregatorPolicy = AttributeSet.AggregatorPolicy.ALL if sample % 2 == 0 else AttributeSet.AggregatorPolicy.MOST_NEGATIVE
		var started: int = Time.get_ticks_usec()
		var old: AttributeAggregateMath.Composed = _unpartitioned(contributions, ceiling, policy)
		var linear_us: int = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		var actual: AttributeAggregateMath.Composed = AttributeAggregateMath.channel_folded(
			10.0, ATTACK, contributions, ceiling, policy
		)
		var indexed_us: int = Time.get_ticks_usec() - started
		assert_eq(actual.status, old.status)
		assert_eq(actual.value, old.value)
		assert_eq(actual.winning_override_application_order, old.winning_override_application_order)
		assert_eq(actual.winning_override_modifier_index, old.winning_override_modifier_index)
		if sample > 0:
			linear.samples.append(float(linear_us))
			indexed.samples.append(float(indexed_us))
	var profiles: Dictionary[String, GameplayPerfProbe] = {"unpartitioned": linear, "partitioned": indexed}
	_write_profiles("channels", profiles)


func _contributions(seed_value: int) -> Array[AttributeModifierContribution]:
	var rows: Array[AttributeModifierContribution] = []
	for index: int in LOAD:
		var row: AttributeModifierContribution = AttributeModifierContribution.new()
		row.attribute_name = ATTACK
		row.evaluation_channel = (index + seed_value) % AttributeAggregateMath.CHANNELS
		row.application_order = index
		row.modifier_index = index % 3
		row.magnitude = float(index % 9 - 4)
		if index % 11 == 0:
			row.operation = GameplayEffectModifier.Operation.OVERRIDE
		rows.append(row)
	return rows


## Same primitive channel fold, using the prior traversal strategy. Retain
## both the status and the winning override, not just the final number.
func _unpartitioned(
	contributions: Array[AttributeModifierContribution], ceiling: int,
	policy: AttributeSet.AggregatorPolicy
) -> AttributeAggregateMath.Composed:
	var result: AttributeAggregateMath.Composed = AttributeAggregateMath.Composed.new()
	result.value = 10.0
	for channel: int in ceiling + 1:
		var selected: Array[AttributeModifierContribution] = AttributeAggregateMath.surviving(
			result.value, ATTACK, contributions, policy, channel
		)
		var next: AttributeAggregateMath.Composed = AttributeAggregateMath._one_channel(
			result.value, ATTACK, selected, channel
		)
		if not next.is_ok():
			return next
		result.value = next.value
		if next.winning_override_modifier_index >= 0:
			result.winning_override_application_order = next.winning_override_application_order
			result.winning_override_modifier_index = next.winning_override_modifier_index
	return result


func test_high_load_scene_grants_and_retirements_are_measured_separately() -> void:
	var grant: GameplayPerfProbe = GameplayPerfProbe.new()
	var retire: GameplayPerfProbe = GameplayPerfProbe.new()
	var scene: PackedScene = PackedScene.new()
	var authored: GameplayAbility = Probe.build(&"Ability.Profile")
	var packed: Error = scene.pack(authored)
	authored.free()
	assert_eq(packed, OK)
	if packed != OK:
		return
	for sample: int in SAMPLES + 1:
		var subject: ASCFixture = Fixture.create("GrantProfile")
		add_child(subject.owner)
		subject.asc.set_process(false)
		var handles: Array[GameplayAbilityHandle] = []
		var baseline_children: int = subject.asc.get_child_count()
		var started: int = Time.get_ticks_usec()
		for _index: int in LOAD:
			handles.append(subject.asc.give_ability(scene))
		var grant_us: int = Time.get_ticks_usec() - started
		assert_eq(subject.asc.get_ability_specs().size(), LOAD)
		started = Time.get_ticks_usec()
		var removed: int = 0
		for handle: GameplayAbilityHandle in handles:
			if subject.asc.remove_ability_handle(handle):
				removed += 1
		var retire_us: int = Time.get_ticks_usec() - started
		assert_eq(removed, LOAD)
		assert_true(subject.asc.get_ability_specs().is_empty())
		await wait_process_frames(2)
		assert_eq(subject.asc.get_child_count(), baseline_children)
		subject.destroy()
		if sample > 0:
			grant.samples.append(float(grant_us))
			retire.samples.append(float(retire_us))
	var profiles: Dictionary[String, GameplayPerfProbe] = {"grant": grant, "retire": retire}
	_write_profiles("grants", profiles)


func _write_profiles(label_name: String, probes: Dictionary[String, GameplayPerfProbe]) -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var rows: Dictionary = {}
	for named: String in probes:
		var probe: GameplayPerfProbe = probes[named]
		assert_eq(probe.runs(), SAMPLES)
		rows[named] = {"samples_us": probe.samples, "p50_us": probe.at(50.0),
			"p95_us": probe.at(95.0), "p99_us": probe.at(99.0)}
	var file: FileAccess = FileAccess.open(OUT + "/" + label_name + ".json", FileAccess.WRITE)
	assert_not_null(file)
	if file != null:
		file.store_string(JSON.stringify({"load": LOAD, "warmups": 1,
			"cpu": OS.get_processor_name(), "godot": Engine.get_version_info(), "profiles": rows}))
		file.close()


const ClockFactory = preload("res://test/fixtures/test_effect_factory.gd")


## Paired samples on the same runner. The reference keeps the old linear
## membership algorithm and checks duplicate occurrences in exact wire order.
func test_gf05_dense_cue_delta_matches_linear_oracle() -> void:
	var linear: GameplayPerfProbe = GameplayPerfProbe.new()
	var indexed: GameplayPerfProbe = GameplayPerfProbe.new()
	for sample: int in SAMPLES + 1:
		var prior: GameplayNetState = GameplayNetState.snapshot()
		var next: GameplayNetState = GameplayNetState.snapshot()
		for index: int in LOAD:
			prior.cues.append(StringName("Cue.Profile.%d" % ((index + sample) % 800)))
			next.cues.append(StringName("Cue.Profile.%d" % ((index + sample + 200) % 1200)))
		var started: int = Time.get_ticks_usec()
		var expected: GameplayNetState = GameplayNetState.delta()
		for tag: StringName in next.cues:
			if not prior.cues.has(tag):
				expected.cues.append(tag)
		for tag: StringName in prior.cues:
			if not next.cues.has(tag):
				expected.ended_cues.append(tag)
		var linear_us: int = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		var actual: GameplayNetState = GameplayReplicationUseCase.delta_between(prior, next)
		var indexed_us: int = Time.get_ticks_usec() - started
		assert_eq(actual.cues, expected.cues)
		assert_eq(actual.ended_cues, expected.ended_cues)
		if sample > 0:
			linear.samples.append(float(linear_us))
			indexed.samples.append(float(indexed_us))
	var profiles: Dictionary[String, GameplayPerfProbe] = {"linear_cues": linear, "indexed_cues": indexed}
	_write_profiles("cue_delta", profiles)


class ProfileCommandTarget extends GameplayCommandExecutionPort:
	var delivered: Array[int] = []
	func entity_identity() -> int:
		return 917
	func is_available() -> bool:
		return true
	func send_self_event(_tag: StringName, magnitude: float) -> bool:
		delivered.append(int(magnitude))
		return true


func test_gf05_full_command_delivery_profile_checks_exact_ready_order() -> void:
	var ready_probe: GameplayPerfProbe = GameplayPerfProbe.new()
	var delayed_probe: GameplayPerfProbe = GameplayPerfProbe.new()
	for sample: int in SAMPLES + 1:
		var queue: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
		queue.delivery_policy = GameplayAbilityCommandQueue.DeliveryPolicy.READY_FIRST
		var target: ProfileCommandTarget = ProfileCommandTarget.new()
		var early: Array[int] = []
		var late: Array[int] = []
		for index: int in LOAD:
			var deferred: bool = index % 4 == 0
			queue.enqueue_self_event(&"Event.Profile", float(index), 1.0 if deferred else 0.0)
			if deferred:
				late.append(index)
			else:
				early.append(index)
		var started: int = Time.get_ticks_usec()
		for _batch: int in LOAD:
			if queue.flush_to(target) == 0:
				break
		var ready_us: int = Time.get_ticks_usec() - started
		assert_eq(target.delivered, early)
		assert_eq(queue.pending_count(), late.size())
		queue.advance_time(1.0)
		started = Time.get_ticks_usec()
		for _batch: int in LOAD:
			if queue.flush_to(target) == 0:
				break
		var delayed_us: int = Time.get_ticks_usec() - started
		early.append_array(late)
		assert_eq(target.delivered, early)
		assert_eq(queue.pending_count(), 0)
		assert_eq(queue.recent_trace().size(), GameplayAbilityCommandQueue.TRACE_CAPACITY)
		queue.close()
		if sample > 0:
			ready_probe.samples.append(float(ready_us))
			delayed_probe.samples.append(float(delayed_us))
	var profiles: Dictionary[String, GameplayPerfProbe] = {"ready_first": ready_probe, "delayed_release": delayed_probe}
	_write_profiles("command_delivery", profiles)


func test_gf05_mixed_clock_scheduler_profile_preserves_each_lifetime() -> void:
	var time_probe: GameplayPerfProbe = GameplayPerfProbe.new()
	var turn_probe: GameplayPerfProbe = GameplayPerfProbe.new()
	var timed: GameplayEffect = ClockFactory.duration([], 10.0)
	var turns: GameplayEffect = ClockFactory.turn_based([], 10)
	for sample: int in SAMPLES + 1:
		var subject: ASCFixture = Fixture.create("ClockProfile")
		add_child(subject.owner)
		subject.asc.set_process(false)
		for index: int in LOAD:
			ClockFactory.apply(subject.asc, timed if index % 2 == 0 else turns)
		assert_eq(subject.asc.get_active_effects().size(), LOAD)
		var started: int = Time.get_ticks_usec()
		subject.asc.scheduler.advance_time(0.25)
		var time_us: int = Time.get_ticks_usec() - started
		started = Time.get_ticks_usec()
		subject.asc.advance_turn()
		var turn_us: int = Time.get_ticks_usec() - started
		var mismatches: int = 0
		for active: ActiveGameplayEffect in subject.asc.get_active_effects():
			if active.duration_policy() == GameplayEffectTimingState.Policy.DURATION:
				if not is_equal_approx(active.time_remaining, 9.75):
					mismatches += 1
			elif active.spec.remaining_turns != 9:
				mismatches += 1
		assert_eq(mismatches, 0)
		assert_eq(subject.asc.get_active_effects().size(), LOAD)
		subject.destroy()
		if sample > 0:
			time_probe.samples.append(float(time_us))
			turn_probe.samples.append(float(turn_us))
	var profiles: Dictionary[String, GameplayPerfProbe] = {"time_advance": time_probe, "turn_advance": turn_probe}
	_write_profiles("scheduler", profiles)


## Mixed live scheduler and wire workload: 1,000 named effects, 128 ticking
## each sample. One sustained session with an excluded warmup, not independent
## entity setups. Exercise binary delivery and authoritative client readings.
func test_gf05_periodic_replication_session_profile() -> void:
	var subject: ASCFixture = Fixture.create("PeriodicAuthority")
	var mirror: ASCFixture = Fixture.create("PeriodicMirror")
	add_child(subject.owner)
	add_child(mirror.owner)
	subject.asc.set_process(false)
	mirror.asc.set_process(false)
	var registry: GameplayNetRegistry = GameplayNetRegistry.new()
	var ticking: GameplayEffect = ClockFactory.periodic([ClockFactory.add(ATTACK, 1.0)], 1000.0, 0.25)
	var standing: GameplayEffect = ClockFactory.duration([], 1000.0)
	ticking.resource_path = "res://test/gf_profile_periodic.tres"
	standing.resource_path = "res://test/gf_profile_standing.tres"
	for index: int in LOAD:
		ClockFactory.apply(subject.asc, ticking if index < 128 else standing)
	var previous: GameplayNetState = GameplayNetReplication.snapshot_of(subject.asc, registry)
	assert_eq(previous.effects.size(), LOAD)
	assert_true(GameplayNetReplication.apply(previous, mirror.asc))
	var combined: GameplayPerfProbe = GameplayPerfProbe.new()
	var base: float = subject.asc.get_attribute_base(ATTACK)
	for sample: int in SAMPLES + 1:
		var started: int = Time.get_ticks_usec()
		subject.asc.scheduler.advance_time(0.25)
		var current: GameplayNetState = GameplayNetReplication.snapshot_of(subject.asc, registry)
		var change: GameplayNetState = GameplayNetReplication.delta_between(previous, current)
		var message: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_DELTA, GameplayNetEntityId.of(1))
		message.state = change
		message.sequence = sample + 2
		message.baseline_sequence = sample + 1
		var packet: PackedByteArray = GameplayNetCodec.encode(message)
		var restored: GameplayNetMessage = GameplayNetCodec.decode(packet)
		var accepted: bool = restored != null and GameplayNetReplication.apply(restored.state, mirror.asc)
		var elapsed: int = Time.get_ticks_usec() - started
		assert_true(accepted)
		assert_eq(subject.asc.scheduler.last_paid_ticks, 128)
		assert_eq(subject.asc.get_attribute_base(ATTACK), base + float((sample + 1) * 128))
		assert_eq(mirror.asc.get_attribute_current(ATTACK), subject.asc.get_attribute_current(ATTACK))
		assert_eq(current.effects.size(), LOAD)
		previous = current
		if sample > 0:
			combined.samples.append(float(elapsed))
	registry.clear()
	subject.destroy()
	mirror.destroy()
	var profiles: Dictionary[String, GameplayPerfProbe] = {"periodic_wire_session": combined}
	_write_profiles("periodic_replication", profiles)
