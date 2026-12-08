## Cost and prediction use the same exact-value compensation mechanism.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const HEALTH: StringName = &"health"
const PREDICTED_TAG: StringName = &"State.PredictionReceipt"

var fixture: ASCFixture = null


func before_each() -> void:
	fixture = Fixture.create("Rollback")
	add_child_autofree(fixture.owner)


func after_each() -> void:
	fixture = null


## Capture the real preimage and the base value committed by the mutation.
func _predict(before_base: float, committed_base: float) -> GameplayPredictionOperation:
	fixture.set_base(HEALTH, before_base)
	var before: GameplayAttributeRollback = GameplayAttributeRollback.capture(fixture.asc, HEALTH)
	fixture.set_base(HEALTH, committed_base)
	return GameplayPredictionOperation.attribute_write(null, before, fixture.base_of(HEALTH))


func test_prediction_compensates_actual_charge_not_requested_delta() -> void:
	var operation: GameplayPredictionOperation = _predict(5.0, 0.0)
	assert_true(operation.reverse(fixture.asc))
	assert_eq(fixture.base_of(HEALTH), 5.0)
	assert_false(operation.reverse(fixture.asc))


func test_prediction_does_not_overwrite_newer_authoritative_value() -> void:
	var operation: GameplayPredictionOperation = _predict(80.0, 70.0)
	fixture.set_base(HEALTH, 60.0)
	assert_false(operation.reverse(fixture.asc))
	assert_eq(fixture.base_of(HEALTH), 60.0)


func test_prediction_refuses_aba_even_when_the_expected_value_returns() -> void:
	var operation: GameplayPredictionOperation = _predict(80.0, 70.0)
	fixture.set_base(HEALTH, 60.0)
	fixture.set_base(HEALTH, 70.0)
	assert_false(operation.reverse(fixture.asc))
	assert_eq(fixture.base_of(HEALTH), 70.0)


func test_equal_authoritative_reading_retires_old_prediction_receipt() -> void:
	var operation: GameplayPredictionOperation = _predict(80.0, 70.0)
	var result: AttributeMutationResult = fixture.asc.apply_replicated_attribute(
		HEALTH, true, 70.0, true, 70.0
	)
	assert_true(result.is_ok())
	assert_false(operation.reverse(fixture.asc))
	assert_eq(fixture.base_of(HEALTH), 70.0)


func test_prediction_owns_its_preimage_instead_of_borrowing_it() -> void:
	fixture.set_base(HEALTH, 80.0)
	var before: GameplayAttributeRollback = GameplayAttributeRollback.capture(fixture.asc, HEALTH)
	fixture.set_base(HEALTH, 70.0)
	var operation: GameplayPredictionOperation = GameplayPredictionOperation.attribute_write(null, before, 70.0)
	before.base_before = 1.0
	before.current_before = 1.0
	before.identity = null
	assert_true(operation.reverse(fixture.asc))
	assert_eq(fixture.base_of(HEALTH), 80.0)


class ReentrantCost extends GameplayAbilityPreparedCustomCost:
	var transaction: GameplayAbilityCostTransaction = null
	var attempts: int = 0
	var nested_result: bool = true
	var succeeds: bool = true

	func rollback() -> bool:
		attempts += 1
		nested_result = transaction.undo()
		return succeeds


func test_cost_compensation_settles_once_and_preserves_failure() -> void:
	var transaction: GameplayAbilityCostTransaction = GameplayAbilityCostTransaction.new()
	var cost: ReentrantCost = ReentrantCost.new()
	cost.transaction = transaction
	cost.committed = true
	cost.succeeds = false
	transaction.committed_custom_costs.append(cost)
	assert_false(transaction.undo())
	assert_false(cost.nested_result)
	assert_false(transaction.undo())
	assert_eq(cost.attempts, 1)
	cost.transaction = null


func test_completed_cost_cannot_be_undone_after_finish() -> void:
	var transaction: GameplayAbilityCostTransaction = GameplayAbilityCostTransaction.new()
	transaction.finish()
	assert_false(transaction.undo())


func test_staged_base_batch_refuses_aba_without_committing_earlier_row() -> void:
	var runtime: GameplayAttributeRuntime = fixture.asc.attributes
	var health_before: float = fixture.base_of(HEALTH)
	var attack: StringName = &"attack"
	var attack_before: float = fixture.base_of(attack)
	var first: AttributeBaseMutation = runtime.stage_base_write(HEALTH, health_before + 1.0)
	var second: AttributeBaseMutation = runtime.stage_base_write(attack, attack_before + 1.0)
	fixture.set_base(attack, attack_before + 2.0)
	fixture.set_base(attack, attack_before)
	var writes: Array[AttributeBaseMutation] = [first, second]
	assert_false(GameplayAttributeWriteJournal.commit_batch(runtime, writes))
	assert_eq(fixture.base_of(HEALTH), health_before)
	assert_eq(fixture.base_of(attack), attack_before)


func test_staged_base_batch_refuses_nonfinite_second_write() -> void:
	var runtime: GameplayAttributeRuntime = fixture.asc.attributes
	var before: float = fixture.base_of(HEALTH)
	var first: AttributeBaseMutation = runtime.stage_base_write(HEALTH, before + 1.0)
	var second: AttributeBaseMutation = runtime.stage_base_write(&"attack", 3.0)
	second.committed_base_value = INF
	var writes: Array[AttributeBaseMutation] = [first, second]
	assert_false(GameplayAttributeWriteJournal.commit_batch(runtime, writes))
	assert_eq(fixture.base_of(HEALTH), before)


func test_staged_base_batch_commits_two_current_storage_rows() -> void:
	var runtime: GameplayAttributeRuntime = fixture.asc.attributes
	var writes: Array[AttributeBaseMutation] = [
		runtime.stage_base_write(HEALTH, 25.0),
		runtime.stage_base_write(&"attack", 12.0),
	]
	assert_true(GameplayAttributeWriteJournal.commit_batch(runtime, writes))
	assert_eq(fixture.base_of(HEALTH), 25.0)
	assert_eq(fixture.base_of(&"attack"), 12.0)


## Each test receives fresh storage from before_each; share only preparation.
func _predict_tag() -> GameplayPredictionOperation:
	fixture.asc.add_tag(PREDICTED_TAG)
	var operation: GameplayPredictionOperation = GameplayPredictionOperation.tag_write(
		null, fixture.asc.tags, PREDICTED_TAG, 0, 1
	)
	assert_not_null(operation)
	return operation


func test_guarded_tag_prediction_refuses_aba() -> void:
	var operation: GameplayPredictionOperation = _predict_tag()
	fixture.asc.remove_tag(PREDICTED_TAG)
	fixture.asc.add_tag(PREDICTED_TAG)
	assert_false(operation.reverse(fixture.asc))
	assert_eq(fixture.asc.tags.count_exact(PREDICTED_TAG), 1)


func test_guarded_tag_prediction_refuses_equal_authoritative_reading() -> void:
	var operation: GameplayPredictionOperation = _predict_tag()
	var state: GameplayNetState = GameplayNetState.delta()
	state.tags[PREDICTED_TAG] = 1
	assert_true(GameplayNetReplication.apply(state, fixture.asc))
	assert_false(operation.reverse(fixture.asc))
	assert_eq(fixture.asc.tags.count_exact(PREDICTED_TAG), 1)


func test_guarded_tag_prediction_reverses_owned_write_once() -> void:
	var operation: GameplayPredictionOperation = _predict_tag()
	var other: ASCFixture = Fixture.create("OtherRollback")
	add_child_autofree(other.owner)
	other.asc.add_tag(PREDICTED_TAG)
	assert_eq(other.asc.tags.revision(), fixture.asc.tags.revision())
	assert_false(operation.reverse(other.asc), "equal count and revision on foreign storage do not confer ownership")
	assert_eq(other.asc.tags.count_exact(PREDICTED_TAG), 1)
	assert_true(operation.reverse(fixture.asc))
	assert_false(operation.reverse(fixture.asc))
	assert_eq(fixture.asc.tags.count_exact(PREDICTED_TAG), 0)


func test_legacy_prediction_cannot_overwrite_a_new_authoritative_base_or_tag() -> void:
	var legacy: GameplayPredictionOperation = GameplayPredictionOperation.attribute_delta(null, HEALTH, -10.0)
	fixture.set_base(HEALTH, 45.0)
	fixture.asc.add_tag(PREDICTED_TAG)
	var old_tag: GameplayPredictionOperation = GameplayPredictionOperation.tag(null, PREDICTED_TAG, 0, 1)
	assert_false(legacy.reverse(fixture.asc))
	assert_false(old_tag.reverse(fixture.asc))
	assert_eq(fixture.base_of(HEALTH), 45.0)
	assert_eq(fixture.asc.tags.count_exact(PREDICTED_TAG), 1)


func test_guarded_tag_chain_rebases_only_its_adjacent_receipts() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	var key: GameplayPredictionKey = journal.next_key(2)
	journal.record(GameplayPredictionOperation.predict_tag(key, fixture.asc, PREDICTED_TAG, 1))
	journal.record(GameplayPredictionOperation.predict_tag(key, fixture.asc, PREDICTED_TAG, 3))
	assert_eq(journal.reject(key, fixture.asc), 2)
	assert_eq(fixture.asc.tags.count_exact(PREDICTED_TAG), 0)


func test_three_adjacent_owned_predictions_reverse_without_losing_revision_chain() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	var key: GameplayPredictionKey = journal.next_key(2)
	fixture.set_base(HEALTH, 90.0)
	for value: float in [80.0, 70.0, 60.0]:
		journal.record(GameplayPredictionOperation.predict_base(key, fixture.asc, HEALTH, value))
	var result: GameplayPredictionRejection = journal.reject_detailed(key, fixture.asc)
	assert_eq(result.reversed_count, 3)
	assert_false(result.requires_reconciliation())
	assert_eq(fixture.base_of(HEALTH), 90.0)


func test_independent_predicted_write_is_not_absorbed_into_an_older_rejection() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	fixture.set_base(HEALTH, 90.0)
	var first: GameplayPredictionKey = journal.next_key(2)
	var second: GameplayPredictionKey = journal.next_key(2)
	journal.record(GameplayPredictionOperation.predict_cost(first, fixture.asc, HEALTH, 10.0))
	journal.record(GameplayPredictionOperation.predict_cost(second, fixture.asc, HEALTH, 10.0))
	var result: GameplayPredictionRejection = journal.reject_detailed(first, fixture.asc)
	assert_true(result.requires_reconciliation())
	assert_eq(journal.size(), 1)
	assert_eq(fixture.base_of(HEALTH), 70.0)


func test_superseded_attribute_signal_does_not_run_its_stale_dependency_hook() -> void:
	var maximum: StringName = &"max_health"
	fixture.asc.attribute_changed.connect(func(name: StringName, _old: float, value: float, _spec: GameplayEffectSpec) -> void:
		if name == maximum and value == 50.0:
			fixture.set_base(maximum, 100.0)
	)
	fixture.set_base(maximum, 50.0)
	assert_eq(fixture.base_of(maximum), 100.0)
	assert_eq(fixture.base_of(HEALTH), 100.0, "superseded maximum must not trim durable health")


## The dependency contract is declarative, not a postpublication repair.
func test_declared_bounds_settle_transitive_bases_and_currents_before_first_signal() -> void:
	var planned: TransactionalAttributeSet = TransactionalAttributeSet.new()
	fixture.asc.attributes.set_attribute_sets([planned] as Array[AttributeSet], false)
	var seen: Array[bool] = []
	fixture.asc.attribute_changed.connect(func(_name: StringName, _old: float, _new: float, _spec: GameplayEffectSpec) -> void:
		seen.append(planned.health.base_value == 30.0 and planned.health.current_value == 30.0 and planned.mana.base_value == 30.0 and planned.mana.current_value == 30.0)
	)
	assert_true(fixture.asc.set_attribute_base(&"max_health", 30.0).is_ok())
	assert_eq(seen.size(), 3)
	assert_false(seen.has(false))


class CyclicBoundsSet extends TransactionalAttributeSet:
	func dependent_upper_bounds() -> Dictionary[StringName, StringName]:
		return {HEALTH: MANA, MANA: HEALTH}


func test_declared_dependency_cycle_refuses_before_any_base_write() -> void:
	var planned: CyclicBoundsSet = CyclicBoundsSet.new()
	fixture.asc.attributes.set_attribute_sets([planned] as Array[AttributeSet], false)
	var before: float = planned.health.base_value
	assert_false(fixture.asc.set_attribute_base(HEALTH, 20.0).is_ok())
	assert_eq(planned.health.base_value, before)


class ImpureClampSet extends TestAttributeSet:
	var inject: bool = false

	func pre_attribute_base_change(name: StringName, proposed: float) -> float:
		if inject and name == HEALTH:
			mana.base_value -= 1.0
		return super.pre_attribute_base_change(name, proposed)


func test_impure_base_clamp_refuses_the_staged_write_without_rewinding_sibling() -> void:
	var changed: ImpureClampSet = ImpureClampSet.new()
	fixture.asc.attributes.set_attribute_sets([changed] as Array[AttributeSet], false)
	changed.inject = true
	var result: AttributeMutationResult = fixture.asc.set_attribute_base(HEALTH, 70.0)
	assert_false(result.is_ok())
	assert_eq(changed.health.base_value, 100.0)
	assert_eq(changed.mana.base_value, 49.0)


func test_prediction_with_implicit_sibling_debit_demands_authoritative_recovery() -> void:
	var planned: TransactionalAttributeSet = TransactionalAttributeSet.new()
	fixture.asc.attributes.set_attribute_sets([planned] as Array[AttributeSet], false)
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	var key: GameplayPredictionKey = journal.next_key(2)
	journal.record(GameplayPredictionOperation.predict_base(key, fixture.asc, &"max_health", 30.0))
	var outcome: GameplayPredictionRejection = journal.reject_detailed(key, fixture.asc)
	assert_true(outcome.requires_reconciliation())
	assert_eq(planned.max_health.base_value, 30.0)
	assert_eq(planned.health.base_value, 30.0)


func test_compact_fence_detects_equal_value_aba_and_replaced_storage() -> void:
	var runtime: GameplayAttributeRuntime = fixture.asc.attributes
	var fence: GameplayAttributeWriteFence = GameplayAttributeWriteFence.capture(runtime)
	assert_true(fence.unchanged(runtime))
	var held: AttributeData = runtime.find(HEALTH)
	held.base_value = held.base_value
	assert_false(fence.unchanged(runtime))
	assert_true(fence.only_base_changed(runtime, HEALTH))
	fence = GameplayAttributeWriteFence.capture(runtime)
	var declared: TestAttributeSet = runtime.find_set(HEALTH) as TestAttributeSet
	declared.health = AttributeData.new(held.base_value)
	assert_false(fence.unchanged(runtime))
	assert_false(fence.only_base_changed(runtime, HEALTH))
