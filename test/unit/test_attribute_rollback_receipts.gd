## Cost and prediction use the same exact-value compensation mechanism.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const HEALTH: StringName = &"health"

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
