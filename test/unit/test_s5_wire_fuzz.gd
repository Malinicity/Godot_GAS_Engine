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
	return second != null and second.kind == first.kind and second.entity.same_as(first.entity) and second.sequence == first.sequence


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
