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
