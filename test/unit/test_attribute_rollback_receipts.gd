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


func test_prediction_compensates_actual_charge_not_requested_delta() -> void:
	fixture.set_base(HEALTH, 5.0)
	var before: GameplayAttributeRollback = GameplayAttributeRollback.capture(fixture.asc, HEALTH)
	fixture.set_base(HEALTH, 0.0)
	var operation: GameplayPredictionOperation = GameplayPredictionOperation.attribute_write(
		null, before, fixture.base_of(HEALTH)
	)
	assert_true(operation.reverse(fixture.asc))
	assert_eq(fixture.base_of(HEALTH), 5.0)
	assert_false(operation.reverse(fixture.asc))


func test_prediction_does_not_overwrite_newer_authoritative_value() -> void:
	fixture.set_base(HEALTH, 80.0)
	var before: GameplayAttributeRollback = GameplayAttributeRollback.capture(fixture.asc, HEALTH)
	fixture.set_base(HEALTH, 70.0)
	var operation: GameplayPredictionOperation = GameplayPredictionOperation.attribute_write(
		null, before, fixture.base_of(HEALTH)
	)
	fixture.set_base(HEALTH, 60.0)
	assert_false(operation.reverse(fixture.asc))
	assert_eq(fixture.base_of(HEALTH), 60.0)
