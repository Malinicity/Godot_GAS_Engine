## Membership and requirement indexing without native effect definitions.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


class Row extends GameplayEffectIndexedRow:
	var key: String = ""
	var required: Array[StringName] = []
	var configured: bool = false
	var immune: bool = false

	func stack_identity() -> String:
		return key

	func grants_immunity() -> bool:
		return immune

	func requirement_tags() -> Array[StringName]:
		return required.duplicate()

	func has_requirements() -> bool:
		return configured


func test_membership_and_index_restore_order_and_exact_filing() -> void:
	var membership: GameplayEffectMembership = GameplayEffectMembership.new()
	var first: Row = Row.new()
	first.application_order = 1
	first.key = "stack"
	first.configured = true
	first.required = [&"State"]
	first.immune = true
	var second: Row = Row.new()
	second.application_order = 2
	second.key = "stack"
	second.configured = true
	membership.append(first)
	membership.append(second)
	assert_eq(membership.index.filed_count(), 2)
	assert_eq(membership.index.requirement_rows(&"State.Stunned").size(), 2)
	assert_eq(membership.index.immunity_rows().size(), 1)
	var at: int = membership.extract(first)
	assert_eq(at, 0)
	assert_eq(membership.index.filed_count(), 1)
	membership.restore(first, at)
	assert_same(membership.rows_snapshot()[0], first)
	assert_same(membership.index.stack_rows("stack")[0], first)
	first.key = "changed"
	membership.index.refresh(first)
	assert_eq(membership.index.stack_rows("stack").size(), 1)
	assert_same(membership.index.stack_rows("changed")[0], first)
	membership.clear()
	assert_eq(membership.index.filed_count(), 0)
	assert_eq(membership.size(), 0)


func test_requirement_expressions_deduplicate_and_keep_empty_queries_configured() -> void:
	var ongoing: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
	var removal: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
	ongoing.tags = [&"State.A", &"State.B"]
	removal.tags = [&"State.B", &"State.C"]
	var expected: Array[StringName] = [&"State.A", &"State.B", &"State.C"]
	assert_eq(GameplayEffectRequirementDependencies.of(ongoing, removal), expected)
	assert_true(GameplayEffectRequirementDependencies.has_requirements(ongoing, null))
	assert_false(GameplayEffectRequirementDependencies.has_requirements(null, null))
	ongoing.tags.clear()
	assert_true(GameplayEffectRequirementDependencies.has_requirements(ongoing, null))
	assert_true(GameplayEffectRequirementDependencies.tags_in(ongoing).is_empty())


func test_stack_keys_distinguish_source_only_when_policy_requires_it() -> void:
	assert_eq(
		GameplayEffectIndexedRow.stack_key(9, 2, false, 1),
		GameplayEffectIndexedRow.stack_key(9, 2, false, 2)
	)
	assert_ne(
		GameplayEffectIndexedRow.stack_key(9, 1, true, 1),
		GameplayEffectIndexedRow.stack_key(9, 1, true, 2)
	)
	assert_eq(GameplayEffectIndexedRow.stack_key(0, 1, true, 1), "")



func test_membership_rejects_duplicate_rows_and_protects_ordered_storage() -> void:
	var membership: GameplayEffectMembership = GameplayEffectMembership.new()
	var row: Row = Row.new()
	row.key = "one"
	var original: GameplayEffectMembershipIndex = membership.index
	membership.append(null)
	membership.append(row)
	membership.append(row)
	membership.restore(row, 0)
	var exposed: Array[GameplayEffectIndexedRow] = membership.rows_view()
	exposed.clear()
	membership.index = GameplayEffectMembershipIndex.new()
	assert_same(membership.index, original)
	assert_eq(membership.size(), 1)
	assert_eq(original.filed_count(), 1)
	membership.erase(Row.new())
	assert_eq(original.filed_count(), 1)
	membership.erase(row)
	assert_eq(membership.size(), 0)
	assert_eq(original.filed_count(), 0)


func test_membership_model_preserves_index_after_duplicate_and_restore_attempts() -> void:
	var membership: GameplayEffectMembership = GameplayEffectMembership.new()
	var expected: Array[GameplayEffectIndexedRow] = []
	var pool: Array[GameplayEffectIndexedRow] = []
	for index: int in 8:
		var row: Row = Row.new()
		row.key = "model"
		row.application_order = index
		pool.append(row)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 120407
	for step: int in 128:
		var row: GameplayEffectIndexedRow = pool[rng.randi_range(0, pool.size() - 1)]
		match rng.randi_range(0, 2):
			0:
				membership.append(row)
				if not expected.has(row):
					expected.append(row)
			1:
				membership.erase(row)
				expected.erase(row)
			2:
				var at: int = membership.extract(row)
				assert_eq(at, expected.find(row), "extract at step %d" % step)
				if at >= 0:
					expected.remove_at(at)
					membership.restore(row, at)
					expected.insert(at, row)
		for candidate: GameplayEffectIndexedRow in pool:
			assert_eq(membership.contains(candidate), expected.has(candidate), "membership at step %d" % step)
		assert_eq(membership.rows_snapshot(), expected, "order at step %d" % step)
		assert_eq(membership.index.filed_count(), expected.size())
		assert_eq(membership.index.stack_rows("model").size(), expected.size())


## Measure the previous linear predicate and the current identity index on
## identical objects, in one process. Never fail on wall-clock variance.
func test_membership_lookup_baseline_and_index_have_identical_answers() -> void:
	var results: Array[Dictionary] = []
	for scale: int in [10, 100, 1000, 10000]:
		results.append(_membership_comparison(scale))
	var directory: String = "res://artifacts/gates/full"
	DirAccess.make_dir_recursive_absolute(directory)
	var file: FileAccess = FileAccess.open(directory + "/s6-membership-comparison.json", FileAccess.WRITE)
	assert_not_null(file)
	if file == null:
		return
	var report: Dictionary = {
		"godot": Engine.get_version_info(),
		"processor": OS.get_processor_name(),
		"runs_per_scale": 101,
		"lookups_per_run": 32,
		"results": results,
	}
	file.store_string(JSON.stringify(report, "\t"))
	file.close()


func _membership_comparison(scale: int) -> Dictionary:
	var membership: GameplayEffectMembership = GameplayEffectMembership.new()
	var absent: Row = Row.new()
	var present: Row = null
	for index: int in scale:
		present = Row.new()
		present.key = str(index)
		membership.append(present)
	var linear: Array[GameplayEffectIndexedRow] = membership.rows_snapshot()
	assert_eq(membership.contains(present), linear.has(present))
	assert_eq(membership.contains(absent), linear.has(absent))
	var scan: Callable = func() -> void:
		for _sample: int in 16:
			linear.has(present)
			linear.has(absent)
	var indexed: Callable = func() -> void:
		for _sample: int in 16:
			membership.contains(present)
			membership.contains(absent)
	scan.call()
	indexed.call()
	var baseline: GameplayPerfProbe = GameplayPerfProbe.measure(scan, 101)
	var candidate: GameplayPerfProbe = GameplayPerfProbe.measure(indexed, 101)
	var result: Dictionary = {
		"scale": scale,
		"linear_us": baseline.samples,
		"indexed_us": candidate.samples,
		"linear_p99_us": baseline.at(99.0),
		"indexed_p99_us": candidate.at(99.0),
	}
	membership.clear()
	assert_false(membership.contains(present))
	assert_eq(membership.index.filed_count(), 0)
	return result


func test_overlapping_requirement_buckets_keep_first_encounter_order() -> void:
	var membership: GameplayEffectMembership = GameplayEffectMembership.new()
	var shared: Row = Row.new()
	shared.key = "shared"
	shared.configured = true
	shared.required = [&"State", &"State.Stunned"]
	var unindexed: Row = Row.new()
	unindexed.configured = true
	var parent_only: Row = Row.new()
	parent_only.configured = true
	parent_only.required = [&"State"]
	membership.append(shared)
	membership.append(unindexed)
	membership.append(parent_only)
	var reading: Array[GameplayEffectIndexedRow] = membership.index.requirement_rows(&"State.Stunned")
	assert_eq(reading.size(), 3)
	assert_same(reading[0], unindexed)
	assert_same(reading[1], shared)
	assert_same(reading[2], parent_only)
	reading.clear()
	assert_eq(membership.index.requirement_rows(&"State.Stunned").size(), 3)
	membership.erase(shared)
	assert_eq(membership.index.requirement_rows(&"State.Stunned").size(), 2)
	membership.clear()
	assert_true(membership.index.requirement_rows(&"State.Stunned").is_empty())


func test_fresh_unfiled_rows_cannot_disturb_auxiliary_buckets() -> void:
	var index: GameplayEffectMembershipIndex = GameplayEffectMembershipIndex.new()
	var immune: Row = Row.new()
	immune.configured = true
	immune.immune = true
	index.add(immune)
	var fresh: Row = Row.new()
	index.drop(fresh)
	assert_eq(index.filed_count(), 1)
	assert_same(index.immunity_rows()[0], immune)
	assert_same(index.requirement_rows(&"State")[0], immune)
	immune.immune = false
	immune.configured = false
	index.refresh(immune)
	assert_eq(index.filed_count(), 1)
	assert_true(index.immunity_rows().is_empty())
	assert_true(index.requirement_rows(&"State").is_empty())
	index.drop(immune)
	index.drop(immune)
	assert_eq(index.filed_count(), 0)
