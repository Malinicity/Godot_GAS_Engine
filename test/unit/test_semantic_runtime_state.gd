## Semantic grant, timing and command boundary tests.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


class TimedRow extends GameplayEffectTimingState:
	var policy: GameplayEffectTimingState.Policy = GameplayEffectTimingState.Policy.INSTANT
	var turns: int = 0

	func duration_policy() -> GameplayEffectTimingState.Policy:
		return policy

	func turns_remaining() -> int:
		return turns


func test_semantic_grant_registry_accepts_non_native_grants() -> void:
	var registry: GameplayAbilityGrantRegistry = GameplayAbilityGrantRegistry.new()
	registry.bind_owner(15)
	var first: GameplayAbilityGrantState = GameplayAbilityGrantState.new()
	first.handle = registry.issue_handle()
	first.input_id = 3
	assert_true(registry.register(first))
	assert_same(registry.resolve(first.handle), first)
	var duplicate: GameplayAbilityGrantState = GameplayAbilityGrantState.new()
	duplicate.handle = first.handle
	assert_false(registry.register(duplicate))
	registry.forget(duplicate)
	assert_true(registry.contains(first))
	var snapshot: Array[GameplayAbilityGrantState] = registry.snapshot()
	snapshot.clear()
	assert_eq(registry.snapshot().size(), 1)
	registry.forget(first)
	assert_null(registry.resolve(first.handle))
	assert_gt(registry.issue_handle().id, first.handle.id)


func test_timing_queries_distinguish_infinite_seconds_turns_and_detached() -> void:
	var tag: StringName = &"State.Cooldown"
	var seconds: TimedRow = TimedRow.new()
	seconds.policy = GameplayEffectTimingState.Policy.DURATION
	seconds.granted_tags = [tag]
	seconds.time_remaining = 8.0
	var turns: TimedRow = TimedRow.new()
	turns.policy = GameplayEffectTimingState.Policy.TURN_BASED
	turns.granted_tags = [tag]
	turns.turns = 3
	var forever: TimedRow = TimedRow.new()
	forever.policy = GameplayEffectTimingState.Policy.INFINITE
	forever.granted_tags = [tag]
	forever.state_attached = false
	var rows: Array[GameplayEffectTimingState] = [seconds, turns, forever]
	assert_eq(GameplayEffectTimingQueries.tag_duration_remaining(tag, rows), 8.0)
	assert_eq(GameplayEffectTimingQueries.tag_turns_remaining(tag, rows), 3)
	forever.state_attached = true
	assert_true(is_inf(GameplayEffectTimingQueries.tag_duration_remaining(tag, rows)))
	turns.state_attached = false
	assert_eq(GameplayEffectTimingQueries.tag_turns_remaining(tag, rows), 0)
	assert_eq(GameplayEffectTimingQueries.tag_duration_remaining(&"State.Other", rows), 0.0)


func test_native_rows_share_semantic_fields_without_copying_state() -> void:
	var spec: GameplayAbilitySpec = GameplayAbilitySpec.new()
	var row: GameplayAbilityGrantState = spec
	row.active_count = 2
	assert_eq(spec.active_count, 2)
	spec.pending_remove = true
	assert_true(row.pending_remove)
	var effect: ActiveGameplayEffect = ActiveGameplayEffect.new()
	var timing: GameplayEffectTimingState = effect
	timing.time_remaining = 4.0
	assert_eq(effect.time_remaining, 4.0)
	effect.state_attached = false
	assert_false(timing.state_attached)


func test_removal_reason_ordinals_are_unchanged() -> void:
	assert_eq(int(ActiveGameplayEffect.RemovalReason.NATURAL_EXPIRATION), 0)
	assert_eq(int(ActiveGameplayEffect.RemovalReason.EXPLICIT), 1)
	assert_eq(int(ActiveGameplayEffect.RemovalReason.CLEANSE), 2)
	assert_eq(int(ActiveGameplayEffect.RemovalReason.SOURCE_REMOVED), 3)
	assert_eq(int(ActiveGameplayEffect.RemovalReason.STACK_OVERFLOW), 4)
	assert_eq(int(ActiveGameplayEffect.RemovalReason.ASC_CLEANUP), 5)
	assert_eq(int(ActiveGameplayEffect.RemovalReason.GRANT_FINALIZATION_FAILED), 6)


## Independent ordered array oracle for interleaved grant, remove and regrant.
func test_grant_registry_order_survives_middle_removals_and_reinsertions() -> void:
	var registry: GameplayAbilityGrantRegistry = GameplayAbilityGrantRegistry.new()
	registry.bind_owner(19)
	var expected: Array[GameplayAbilityGrantState] = []
	for index: int in 128:
		var row: GameplayAbilityGrantState = GameplayAbilityGrantState.new()
		row.handle = registry.issue_handle()
		assert_true(registry.register(row))
		expected.append(row)
		if index % 3 == 0 and expected.size() > 2:
			var removed: GameplayAbilityGrantState = expected.pop_at(1)
			registry.forget(removed)
			assert_false(registry.contains(removed))
			var retired: GameplayAbilityHandle = removed.handle
			assert_null(registry.resolve(retired))
			removed.handle = registry.issue_handle()
			assert_true(registry.register(removed))
			assert_null(registry.resolve(retired))
			expected.append(removed)
		assert_eq(registry.snapshot(), expected)
		var detached: Array[GameplayAbilityGrantState] = registry.snapshot()
		detached.clear()
		assert_eq(registry.snapshot(), expected)
	registry.clear()
	assert_true(registry.snapshot().is_empty())
	for row: GameplayAbilityGrantState in expected:
		assert_false(registry.contains(row))
		assert_null(registry.resolve(row.handle))


## The public Node source describes a scene object without deriving grant
## identity from its mutable name. A dead source is a harmless empty reading.
func test_node_grant_source_reports_live_name_and_survives_retirement() -> void:
	var source: GameplayAbilityNodeSource = GameplayAbilityNodeSource.new()
	assert_eq(source.source_id(), &"")
	var owner: Node = Node.new()
	owner.name = &"SourceProbe"
	source.node = owner
	assert_eq(source.source_id(), &"SourceProbe")
	owner.name = &"RenamedProbe"
	assert_eq(source.source_id(), &"RenamedProbe")
	owner.free()
	assert_eq(source.source_id(), &"")
