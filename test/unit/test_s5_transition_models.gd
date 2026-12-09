## Independent value models: compare after each generated transition, not just at the end.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const SEEDS: Array[int] = [190713, 51293, 20261208, 99173]
const STEPS: int = 128
const FAMILY: StringName = &"Model"
const TAGS: Array[StringName] = [&"Model.Fire", &"Model.Fire.Hot", &"Model.Ice", &"Model"]


func test_hierarchical_tag_counts_against_multiset() -> void:
	for seed: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed
		var runtime: GameplayTagRuntime = GameplayTagRuntime.new()
		var model: Dictionary[StringName, int] = {}
		for step: int in STEPS:
			var tag: StringName = TAGS[rng.randi_range(0, TAGS.size() - 1)]
			var count: int = model.get(tag, 0)
			match rng.randi_range(0, 3):
				0:
					runtime.add(tag)
					model[tag] = count + 1
				1:
					runtime.remove(tag)
					model[tag] = maxi(0, count - 1)
				2:
					runtime.clear(tag)
					model[tag] = 0
				3:
					runtime.clear_all()
					model.clear()
			for query: StringName in TAGS:
				var total: int = 0
				for held: StringName in model:
					if held == query or String(held).begins_with(String(query) + "."):
						total += model[held]
				var expected_exact: int = model.get(query, 0)
				assert_eq(runtime.count_exact(query), expected_exact, "seed=%d step=%d exact=%s" % [seed, step, query])
				assert_eq(runtime.count(query), total, "seed=%d step=%d family=%s" % [seed, step, query])


func test_replication_merge_against_independent_map() -> void:
	for seed: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed
		var actual: GameplayNetState = GameplayNetState.snapshot()
		var tags: Dictionary[StringName, int] = {}
		var attributes: Dictionary[StringName, float] = {}
		for step: int in STEPS:
			var change: GameplayNetState = GameplayNetState.delta()
			var name: StringName = TAGS[rng.randi_range(0, TAGS.size() - 1)]
			if rng.randi_range(0, 1) == 0:
				change.removed_tags.append(name)
				tags.erase(name)
			else:
				var value: int = rng.randi_range(1, 12)
				change.tags[name] = value
				tags[name] = value
			var base: float = float(rng.randi_range(-100, 100))
			change.attributes[name] = base
			attributes[name] = base
			actual = GameplayNetState.merge_readings(actual, change)
			assert_eq(actual.tags, tags, "seed=%d step=%d tags" % [seed, step])
			assert_eq(actual.attributes, attributes, "seed=%d step=%d attributes" % [seed, step])
			assert_true(actual.fits_limits())
			change.tags.clear()
			change.attributes.clear()
			assert_eq(actual.tags, tags, "merge must own its data")


func _request(key: int) -> GameplayNetMessage:
	var request: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.ACTIVATION_REQUEST, GameplayNetEntityId.of(3))
	request.definition = GameplayNetDefinitionId.from_wire(7)
	request.prediction_key = GameplayPredictionKey.of(2, key)
	return request


func test_intent_expiry_and_consumption_against_deadline_model() -> void:
	for seed: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed
		var actual: GameplayNetPendingIntents = GameplayNetPendingIntents.new()
		var deadlines: Dictionary[int, int] = {}
		var now: int = 0
		for step: int in STEPS:
			now += rng.randi_range(0, 900)
			var key: int = rng.randi_range(1, 32)
			var request: GameplayNetMessage = _request(key)
			match rng.randi_range(0, 3):
				0:
					assert_true(actual.admit(request, 2, now))
					if not deadlines.has(key):
						deadlines[key] = now + 10000
				1:
					assert_eq(actual.consume_answer(request), deadlines.has(key))
					deadlines.erase(key)
				2:
					var expected: Array[int] = []
					for expired_key: int in deadlines.keys():
						if deadlines[expired_key] <= now:
							expected.append(expired_key)
							deadlines.erase(expired_key)
					var observed: Array[int] = []
					for intent: GameplayNetPendingIntents.Intent in actual.expired(now):
						observed.append(intent.key)
					expected.sort()
					observed.sort()
					assert_eq(observed, expected, "seed=%d step=%d expiry" % [seed, step])
				3:
					assert_eq(actual.drain().size(), deadlines.size())
					deadlines.clear()
			assert_eq(actual.size(), deadlines.size(), "seed=%d step=%d" % [seed, step])
