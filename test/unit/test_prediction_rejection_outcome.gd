## Detailed prediction compensation without a scene.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


class Target extends GameplayPredictionReversalPort:
	var journal: GameplayPredictionJournal = null
	var key: GameplayPredictionKey = null
	var writes: int = 0
	var held: int = 2

	func is_available() -> bool:
		return true

	func reverse_delta(name: StringName, _delta: float) -> bool:
		writes += 1
		if journal != null:
			journal.reject_with(key, self)
		return name == &"Mana"

	func tag_count(_tag: StringName) -> int:
		return held

	func remove_tag(_tag: StringName) -> void:
		pass


func test_rejection_reports_failed_reversal_without_replaying_it() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	var target: Target = Target.new()
	var key: GameplayPredictionKey = journal.next_key(2)
	assert_true(journal.open_window(key))
	var child: GameplayPredictionKey = journal.next_key_in_window(2)
	assert_true(journal.open_window(child))
	journal.record(GameplayPredictionOperation.attribute_delta(key, &"Mana", -3.0))
	journal.record(GameplayPredictionOperation.attribute_delta(child, &"Missing", -1.0))
	journal.record(GameplayPredictionOperation.cue(child, &"Cue.OneShot"))
	target.journal = journal
	target.key = key
	var outcome: GameplayPredictionRejection = journal.reject_detailed_with(key, target)
	assert_eq(outcome.reversed_count, 1)
	assert_eq(outcome.no_change_count, 1)
	assert_eq(outcome.unresolved_count, 1)
	assert_true(outcome.requires_reconciliation())
	assert_eq(target.writes, 2)
	assert_null(journal.current_window())
	assert_true(journal.is_empty())
	outcome.unresolved_count = 0
	assert_true(outcome.requires_reconciliation())
	assert_eq(journal.reject_with(key, target), 0)
	assert_eq(target.writes, 2)
	target.journal = null


func test_tag_reversal_that_does_not_change_count_is_unresolved() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	var target: Target = Target.new()
	var key: GameplayPredictionKey = journal.next_key(2)
	journal.record(GameplayPredictionOperation.tag(key, &"State.Probe", 1, 2))
	var result: GameplayPredictionRejection = journal.reject_detailed_with(key, target)
	assert_eq(result.reversed_count, 0)
	assert_eq(result.unresolved_count, 1)
	assert_true(result.requires_reconciliation())
	assert_eq(target.held, 2)


func test_accept_closes_descendant_windows_but_leaves_unrelated_window() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	var root: GameplayPredictionKey = journal.next_key(2)
	assert_true(journal.open_window(root))
	var child: GameplayPredictionKey = journal.next_key_in_window(2)
	assert_true(journal.open_window(child))
	var separate: GameplayPredictionKey = journal.next_key(2)
	assert_true(journal.open_window(separate))
	journal.record(GameplayPredictionOperation.attribute_delta(child, &"Mana", -3.0))
	assert_eq(journal.accept(root), 1)
	assert_eq(journal.current_window(), separate)
	assert_false(journal.close_window(child))
	assert_true(journal.close_window(separate))
	assert_null(journal.current_window())


class RoutedTarget extends GameplayPredictionReversalPort:
	var identity: int = 0
	var writes: int = 0
	var replace: Callable = Callable()

	func target_identity() -> int:
		return identity

	func is_available() -> bool:
		return true

	func reverse_delta(_name: StringName, _delta: float) -> bool:
		writes += 1
		if replace.is_valid():
			replace.call()
		return true


class RoutedExchange extends GameplayNetExchangePort:
	var targets: Dictionary[int, GameplayPredictionReversalPort] = {}

	func resolve_prediction_target(id: GameplayNetEntityId) -> GameplayPredictionReversalPort:
		return targets.get(id.value)


func test_nested_rejection_does_not_compensate_a_replacement_entity() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	var exchange: RoutedExchange = RoutedExchange.new()
	var first: RoutedTarget = RoutedTarget.new()
	var child_target: RoutedTarget = RoutedTarget.new()
	var replacement: RoutedTarget = RoutedTarget.new()
	first.identity = 101
	child_target.identity = 102
	replacement.identity = 103
	exchange.targets[1] = first
	exchange.targets[2] = child_target
	child_target.replace = func() -> void:
		exchange.targets[1] = replacement
	var root: GameplayPredictionKey = journal.next_key(2)
	journal.open_window(root, GameplayNetEntityId.of(1))
	var child: GameplayPredictionKey = journal.next_key_in_window(2)
	journal.open_window(child, GameplayNetEntityId.of(2))
	journal.record(GameplayPredictionOperation.cost(root, &"Mana", 1.0))
	journal.record(GameplayPredictionOperation.cost(child, &"Mana", 1.0))
	var result: GameplayPredictionRejection = journal.reject_routed(root, GameplayNetEntityId.of(1), exchange)
	assert_eq(result.reversed_count, 1)
	assert_eq(result.unresolved_count, 1)
	assert_eq(first.writes, 0)
	assert_eq(replacement.writes, 0)
	assert_true(result.unresolved_entities().is_empty(), "replacement must not inherit the old debt")
	child_target.replace = Callable()
