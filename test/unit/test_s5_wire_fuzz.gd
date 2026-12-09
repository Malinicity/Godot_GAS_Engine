## Reproducible bounded adversarial corpus. Shrink failures without changing the predicate.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const CASES: int = 128
const FUZZ_SEEDS: Array[int] = [91271, 190713, 20261208, 70481]
const HEALTH: StringName = &"health"


func _sample(sequence: int) -> PackedByteArray:
	var message: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_SNAPSHOT, GameplayNetEntityId.of(9))
	message.sequence = sequence
	message.state = GameplayNetState.snapshot()
	message.state.attributes[HEALTH] = 73.0
	return GameplayNetCodec.encode(message)


func _invariant(packet: PackedByteArray) -> bool:
	var first: GameplayNetMessage = GameplayNetCodec.decode(packet)
	if first == null:
		return GameplayNetCodec.last_refusal != &""
	if not first.is_complete():
		return false
	if first.state != null and not first.state.fits_limits():
		return false
	var encoded: PackedByteArray = GameplayNetCodec.encode(first)
	if encoded.is_empty():
		return false
	var second: GameplayNetMessage = GameplayNetCodec.decode(encoded)
	return second != null and second.kind == first.kind and second.entity.same_as(first.entity) and second.sequence == first.sequence and GameplayNetCodec.encode(second) == encoded


func _shrink(packet: PackedByteArray) -> PackedByteArray:
	var smallest: PackedByteArray = packet.duplicate()
	var budget: int = 128
	var width: int = maxi(1, smallest.size() >> 1)
	while budget > 0 and width > 0:
		var changed: bool = false
		var offset: int = 0
		while offset < smallest.size() and budget > 0:
			var candidate: PackedByteArray = smallest.slice(0, offset)
			candidate.append_array(smallest.slice(mini(smallest.size(), offset + width)))
			budget -= 1
			if not _invariant(candidate):
				smallest = candidate
				changed = true
			else:
				offset += width
		if not changed:
			width >>= 1
	return smallest


func test_seeded_wire_mutations_are_refused_or_round_trip() -> void:
	for seed: int in FUZZ_SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed
		for step: int in CASES:
			var packet: PackedByteArray = _sample(step + 1)
			assert_false(packet.is_empty())
			if packet.is_empty():
				return
			match rng.randi_range(0, 3):
				0:
					packet.resize(rng.randi_range(0, packet.size()))
				1:
					var index: int = rng.randi_range(0, packet.size() - 1)
					packet[index] ^= 1 << rng.randi_range(0, 7)
				2:
					packet.append(rng.randi_range(0, 255))
				3:
					packet[0] = GameplayNetCodec.SCHEMA_VERSION + 1
			if not _invariant(packet):
				var minimal: PackedByteArray = _shrink(packet)
				fail_test("seed=%d step=%d original=%s reduced=%s" % [seed, step, packet.hex_encode(), minimal.hex_encode()])
				return
			assert_true(true, "seed=%d step=%d" % [seed, step])


func test_nonfinite_and_float32_overflow_never_enter_state_or_wire() -> void:
	var invalid: Array[float] = [NAN, INF, -INF, 1.0e100]
	for value: float in invalid:
		var state: GameplayNetState = GameplayNetState.snapshot()
		state.attributes[HEALTH] = value
		assert_false(state.fits_limits())
		var message: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.STATE_SNAPSHOT, GameplayNetEntityId.of(9))
		message.state = state
		assert_true(GameplayNetCodec.encode(message).is_empty())
	var oversized: PackedByteArray = PackedByteArray()
	oversized.resize(GameplayNetBitWriter.MAX_BYTES + 1)
	assert_null(GameplayNetCodec.decode(oversized))
	var writer: GameplayNetBitWriter = GameplayNetBitWriter.new()
	writer.write_float64(NAN)
	assert_true(writer.finish().is_empty())

## Every declared wire kind gets a complete seed, including the typed bodies.
func _family_sample(kind: GameplayNetMessage.Kind, sequence: int) -> GameplayNetMessage:
	var entity: GameplayNetEntityId = GameplayNetEntityId.of(9)
	var message: GameplayNetMessage = GameplayNetMessage.of(kind, entity)
	message.sequence = sequence
	match kind:
		GameplayNetMessage.Kind.GRANT, GameplayNetMessage.Kind.REVOKE, GameplayNetMessage.Kind.INPUT_PRESSED, GameplayNetMessage.Kind.INPUT_RELEASED:
			message.definition = GameplayNetDefinitionId.from_wire(7)
			message.input_id = 3
		GameplayNetMessage.Kind.ACTIVATION_REQUEST:
			message.definition = GameplayNetDefinitionId.from_wire(7)
			message.prediction_key = GameplayPredictionKey.of(2, 11)
		GameplayNetMessage.Kind.ACTIVATION_CONFIRM, GameplayNetMessage.Kind.ACTIVATION_REJECT, GameplayNetMessage.Kind.ACTIVATION_FINISHED, GameplayNetMessage.Kind.ACTIVATION_CANCELLED:
			message.definition = GameplayNetDefinitionId.from_wire(7)
			message.activation = GameplayNetActivationId.of(entity, 4)
			message.prediction_key = GameplayPredictionKey.of(2, 11)
		GameplayNetMessage.Kind.STATE_SNAPSHOT:
			message.state = GameplayNetState.snapshot()
			message.state.attributes[HEALTH] = 73.0
		GameplayNetMessage.Kind.STATE_DELTA:
			message.state = GameplayNetState.delta()
			message.state.removed_tags.append(&"Model.Old")
			message.baseline_sequence = 1
		GameplayNetMessage.Kind.CUE:
			message.cue = GameplayCueWire.new()
			message.cue.cue_tag = &"Cue.Fuzz"
		GameplayNetMessage.Kind.TARGET_DATA:
			message.aim = GameplayNetAim.new()
			var hit: GameplayNetAim.Hit = GameplayNetAim.Hit.new()
			hit.entity = 7
			hit.has_position = true
			hit.position_3d = Vector3(1.0, 2.0, 3.0)
			message.aim.hits.append(hit)
			message.activation = GameplayNetActivationId.of(entity, 4)
			message.prediction_key = GameplayPredictionKey.of(2, 11)
		GameplayNetMessage.Kind.GAMEPLAY_EVENT:
			message.event = GameplayEventWire.new()
			message.event.event_tag = &"Event.Fuzz"
			message.event.magnitude = 3.0
		GameplayNetMessage.Kind.BATCH:
			message.batch = GameplayNetBatch.new()
			var member: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.GENERIC_CONFIRM, entity)
			member.sequence = sequence + 1
			message.batch.messages.append(member)
		GameplayNetMessage.Kind.STATE_RESYNC:
			message.resync_ticket = 5
	return message


func test_every_wire_kind_has_reproducible_adversarial_coverage() -> void:
	for raw: int in GameplayNetMessage.Kind.values():
		var kind: GameplayNetMessage.Kind = raw as GameplayNetMessage.Kind
		var original: PackedByteArray = GameplayNetCodec.encode(_family_sample(kind, 19))
		assert_false(original.is_empty(), "kind=%d" % raw)
		if original.is_empty():
			continue
		var decoded: GameplayNetMessage = GameplayNetCodec.decode(original)
		assert_not_null(decoded, "kind=%d" % raw)
		if decoded == null:
			continue
		assert_eq(decoded.kind, kind)
		assert_eq(GameplayNetCodec.encode(decoded), original, "canonical seed")
		for seed: int in FUZZ_SEEDS:
			_fuzz_family(original, seed, raw)


func _fuzz_family(original: PackedByteArray, seed: int, kind: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed + kind
	for step: int in CASES:
		var packet: PackedByteArray = original.duplicate()
		match step % 4:
			0:
				packet.resize(rng.randi_range(0, packet.size() - 1))
			1:
				var index: int = rng.randi_range(0, packet.size() - 1)
				packet[index] ^= 1 << rng.randi_range(0, 7)
			2:
				packet.append(rng.randi_range(0, 255))
			3:
				packet[0] = GameplayNetCodec.SCHEMA_VERSION + 1
		if not _invariant(packet):
			fail_test("kind=%d seed=%d step=%d original=%s reduced=%s" % [kind, seed, step, packet.hex_encode(), _shrink(packet).hex_encode()])
			return
		assert_true(true, "kind=%d seed=%d step=%d" % [kind, seed, step])

## Deterministic allocation-admission refusals; no actual host OOM is induced.
func test_wire_allocation_boundaries_refuse_overflow_without_poisoning_next_packet() -> void:
	var batch: GameplayNetMessage = _family_sample(GameplayNetMessage.Kind.BATCH, 19)
	var member: GameplayNetMessage = batch.batch.messages[0]
	for _slot: int in GameplayNetBatch.MAX_MESSAGES:
		batch.batch.messages.append(member)
	assert_true(GameplayNetCodec.encode(batch).is_empty())
	var target: GameplayNetMessage = _family_sample(GameplayNetMessage.Kind.TARGET_DATA, 19)
	var hit: GameplayNetAim.Hit = target.aim.hits[0]
	for _slot: int in GameplayNetAim.MOST_HITS:
		target.aim.hits.append(hit)
	assert_true(GameplayNetCodec.encode(target).is_empty())
	var payload: GameplayNetMessage = _family_sample(GameplayNetMessage.Kind.GENERIC_CONFIRM, 19)
	var oversized: Array = []
	oversized.resize(GameplayNetPayloadSerializer.MOST_ENTRIES + 1)
	payload.payload = {&"list": oversized}
	assert_true(GameplayNetCodec.encode(payload).is_empty())
	var nested: Variant = 1
	for _level: int in GameplayNetPayloadSerializer.MOST_DEPTH + 2:
		nested = [nested]
	payload.payload = {&"nested": nested}
	assert_true(GameplayNetCodec.encode(payload).is_empty())
	payload.payload = {&"text": "x".repeat(GameplayNetPayloadSerializer.MOST_TEXT_BYTES + 1)}
	assert_true(GameplayNetCodec.encode(payload).is_empty())
	payload.payload.clear()
	assert_not_null(GameplayNetCodec.decode(GameplayNetCodec.encode(payload)))

## Exact minimized S5 counterexamples: BATCH members with required bodies
## missing. Reject the whole packet in both atomic and non-atomic modes.
func test_incomplete_batch_members_are_refused_at_decode() -> void:
	var packets: Array[String] = [
		"04004e02c3640092404001", "04004e02c364c092404001",
		"04004e02c3440092404001", "04004e02c344c092404001",
	]
	for sample: String in packets:
		assert_null(GameplayNetCodec.decode(sample.hex_decode()), sample)
		assert_eq(GameplayNetCodec.last_refusal, GameplayNetCodec.REASON_MALFORMED, sample)


func test_complete_batch_members_still_round_trip_in_both_modes() -> void:
	for atomic: bool in [true, false]:
		var batch: GameplayNetMessage = _family_sample(GameplayNetMessage.Kind.BATCH, 19)
		batch.batch.atomic = atomic
		batch.batch.messages.append(_family_sample(GameplayNetMessage.Kind.TARGET_DATA, 21))
		batch.batch.messages.append(_family_sample(GameplayNetMessage.Kind.GAMEPLAY_EVENT, 22))
		var packet: PackedByteArray = GameplayNetCodec.encode(batch)
		assert_false(packet.is_empty())
		var decoded: GameplayNetMessage = GameplayNetCodec.decode(packet)
		assert_not_null(decoded)
		if decoded == null:
			continue
		assert_eq(decoded.batch.atomic, atomic)
		assert_eq(decoded.batch.messages.size(), 3)
		assert_eq(GameplayNetCodec.encode(decoded), packet)
