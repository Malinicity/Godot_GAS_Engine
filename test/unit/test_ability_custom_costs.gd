## Three ways to price an ability, and one promise that covers all of them.
##
## The promise is F5's and it does not bend: a commit takes everything or
## nothing. What F6.1.6 adds is two more ways for a cost to arrive - an authored
## gameplay effect, and a cost this engine cannot price at all - without giving
## up the part that made the promise keepable.
##
## The state that must be unreachable is "a custom cost paid and the engine no
## longer holds the object that knows how to put it back". Every test here is
## about the order that keeps it unreachable.
##
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const Factory = preload("res://test/fixtures/test_effect_factory.gd")
const Probe = preload("res://test/fixtures/probe_ability.gd")
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")

const HEALTH: StringName = &"health"
const PROBE_TAG: StringName = &"Ability.Priced"
const TOLERANCE: float = 0.0001

var fixture: ASCFixture = null
var asc: AbilitySystemComponent = null

func before_each() -> void:
	fixture = Fixture.create("Payer")
	add_child_autofree(fixture.owner)
	asc = fixture.asc
	asc.set_process(false)
	RecordingCustomCost.ledger = []


func after_each() -> void:
	fixture = null
	asc = null


#region Getting there
func _cost(label: StringName) -> RecordingCustomCost:
	var cost: RecordingCustomCost = RecordingCustomCost.new()
	cost.label = label
	return cost


## An instant, silent charge - which is the only shape the commit contract will
## accept as a cost, because it is the only one it can take back.
func _reversible_charge(amount: float) -> GameplayEffect:
	return Factory.instant(
		[Factory.add(HEALTH, -amount)] as Array[GameplayEffectModifier]
	)


func _granted(configure: Callable) -> ProbeAbility:
	var probe: ProbeAbility = Probe.build(PROBE_TAG)
	probe.commits = true
	configure.call(probe)
	var spec: GameplayAbilitySpec = AbilityFactory.give(asc, probe)
	return spec.per_actor_instance as ProbeAbility


func _commit(ability: ProbeAbility) -> AbilityCommitResult:
	return ability.commit_ability()
#endregion


#region A cost authored as an effect
func test_a_reversible_cost_effect_can_be_used_as_an_ability_cost() -> void:
	var before: float = asc.get_attribute_current(HEALTH)
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.cost_effect = _reversible_charge(10.0)
	)

	var done: AbilityCommitResult = _commit(ability)

	assert_eq(done.status, AbilityCommitResult.Status.SUCCESS, "it paid")
	assert_almost_eq(
		asc.get_attribute_current(HEALTH), before - 10.0, TOLERANCE, "and the charge landed"
	)


## An effect with a duration is not a charge: it is a thing that stays, and
## nothing about taking it back is defined. Refused before anything is charged.
func test_an_irreversible_cost_effect_is_rejected_at_definition_validation() -> void:
	var before: float = asc.get_attribute_current(HEALTH)
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.cost_effect = Factory.duration(
			[Factory.add(HEALTH, -10.0)] as Array[GameplayEffectModifier], 5.0
		)
	)

	var done: AbilityCommitResult = _commit(ability)

	assert_eq(
		done.status,
		AbilityCommitResult.Status.INVALID_COST_DEFINITION,
		"refused as a definition mistake"
	)
	assert_almost_eq(
		asc.get_attribute_current(HEALTH), before, TOLERANCE, "and nothing was taken"
	)
#endregion


#region Costs this engine cannot price
func test_a_custom_cost_that_says_no_refuses_before_anything_is_prepared() -> void:
	var refusing: RecordingCustomCost = _cost(&"ammo")
	refusing.payable = false
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.custom_costs = [refusing] as Array[GameplayAbilityCustomCost]
	)

	var done: AbilityCommitResult = _commit(ability)

	assert_eq(
		done.status, AbilityCommitResult.Status.INSUFFICIENT_RESOURCES, "it could not be paid"
	)
	assert_false(RecordingCustomCost.ledger.has(&"prepare:ammo"), "and it was never asked to work out what")


## A cost that cannot be prepared stops the commit while nothing has been taken,
## including by the costs declared before it.
func test_a_custom_cost_is_not_committed_when_any_other_preflight_fails() -> void:
	var first: RecordingCustomCost = _cost(&"first")
	var second: RecordingCustomCost = _cost(&"second")
	second.preparable = false
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.custom_costs = [first, second] as Array[GameplayAbilityCustomCost]
	)

	var done: AbilityCommitResult = _commit(ability)

	assert_false(done.is_ok(), "the commit was refused")
	assert_true(RecordingCustomCost.ledger.has(&"prepare:first"), "the first was prepared")
	assert_false(RecordingCustomCost.ledger.has(&"commit:first"), "and never asked to take anything")
	assert_false(RecordingCustomCost.ledger.has(&"rollback:first"), "so there was nothing to put back")


## The interesting failure: two costs took something, the third refused. What
## was taken goes back newest first, because a cost can depend on one declared
## before it.
func test_custom_costs_roll_back_in_reverse_order() -> void:
	var first: RecordingCustomCost = _cost(&"first")
	var second: RecordingCustomCost = _cost(&"second")
	var third: RecordingCustomCost = _cost(&"third")
	third.commits = false
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.custom_costs = [first, second, third] as Array[GameplayAbilityCustomCost]
	)

	var done: AbilityCommitResult = _commit(ability)

	assert_false(done.is_ok(), "the third refused")
	assert_eq(
		RecordingCustomCost.rollbacks(),
		[&"rollback:second", &"rollback:first"] as Array[StringName],
		"newest first, and the one that never took anything is not among them"
	)


## Everything, not only the custom half: the attribute charge and the cooldown
## go back too, or the ability paid for something it did not do.
func test_a_failure_after_custom_cost_commit_restores_the_exact_previous_state() -> void:
	var before: float = asc.get_attribute_current(HEALTH)
	var failing: RecordingCustomCost = _cost(&"ammo")
	failing.commits = false
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.cost_effect = _reversible_charge(10.0)
		p.cooldown_effect = Factory.granting(
			Factory.duration([] as Array[GameplayEffectModifier], 5.0),
			[&"Cooldown.Priced"] as Array[StringName]
		)
		p.custom_costs = [failing] as Array[GameplayAbilityCustomCost]
	)

	var done: AbilityCommitResult = _commit(ability)

	assert_false(done.is_ok(), "it did not go through")
	assert_almost_eq(
		asc.get_attribute_current(HEALTH), before, TOLERANCE, "the charge went back"
	)
	assert_false(asc.has_tag(&"Cooldown.Priced"), "and so did the cooldown")


## A cost the journal cannot reverse is not something a client may guess at.
func test_custom_costs_are_not_predicted_without_an_explicit_prediction_kind() -> void:
	assert_eq(
		_cost(&"ammo").prediction_kind(),
		GameplayPredictionOperation.Kind.NONE,
		"nothing is promised about an inventory across a wire"
	)
#endregion


func test_failed_custom_cost_restores_the_actual_clamped_charge() -> void:
	fixture.set_base(HEALTH, 5.0)
	var failing: RecordingCustomCost = _cost(&"unpaid")
	failing.commits = false
	var ability: ProbeAbility = _granted(func(probe: ProbeAbility) -> void:
		probe.cost_effect = _reversible_charge(10.0)
		probe.custom_costs = [failing] as Array[GameplayAbilityCustomCost]
	)
	var result: AbilityCommitResult = _commit(ability)
	assert_eq(result.status, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
	assert_eq(fixture.base_of(HEALTH), 5.0)
	assert_eq(fixture.current_of(HEALTH), 5.0)


func test_failed_cost_does_not_rewind_an_unrelated_listener_write() -> void:
	var failing: RecordingCustomCost = _cost(&"unpaid")
	failing.commits = false
	var ability: ProbeAbility = _granted(func(probe: ProbeAbility) -> void:
		probe.cost_effect = _reversible_charge(10.0)
		probe.custom_costs = [failing] as Array[GameplayAbilityCustomCost]
	)
	var health_before: float = fixture.base_of(HEALTH)
	var mana_before: float = fixture.base_of(&"mana")
	asc.gameplay_effect_application_finished.connect(
		func(result: GameplayEffectApplicationResult) -> void:
			if result.is_ok() and result.spec != null and result.spec.effect_def.policy == GameplayEffect.DurationPolicy.INSTANT:
				fixture.set_base(&"mana", mana_before - 1.0),
		CONNECT_ONE_SHOT
	)
	assert_eq(_commit(ability).status, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
	assert_eq(fixture.base_of(HEALTH), health_before)
	assert_eq(fixture.base_of(&"mana"), mana_before - 1.0)


func test_failed_cost_reports_conflict_instead_of_overwriting_a_new_health_write() -> void:
	var failing: RecordingCustomCost = _cost(&"unpaid")
	failing.commits = false
	var ability: ProbeAbility = _granted(func(probe: ProbeAbility) -> void:
		probe.cost_effect = _reversible_charge(10.0)
		probe.custom_costs = [failing] as Array[GameplayAbilityCustomCost]
	)
	asc.gameplay_effect_application_finished.connect(
		func(_result: GameplayEffectApplicationResult) -> void:
			fixture.set_base(HEALTH, 23.0),
		CONNECT_ONE_SHOT
	)
	assert_eq(_commit(ability).status, AbilityCommitResult.Status.ROLLBACK_FAILED)
	assert_eq(fixture.base_of(HEALTH), 23.0)


func test_dirty_custom_refusal_compensates_itself_before_earlier_costs() -> void:
	var first: RecordingCustomCost = _cost(&"first")
	var dirty: RecordingCustomCost = _cost(&"dirty")
	dirty.refuses_after_mutation = true
	var ability: ProbeAbility = _granted(func(probe: ProbeAbility) -> void:
		probe.cost_effect = _reversible_charge(7.0)
		probe.custom_costs = [first, dirty] as Array[GameplayAbilityCustomCost]
	)
	var before: float = fixture.base_of(HEALTH)
	assert_eq(_commit(ability).status, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
	assert_eq(RecordingCustomCost.rollbacks(), [&"rollback:dirty", &"rollback:first"] as Array[StringName])
	assert_eq(fixture.base_of(HEALTH), before)


## The one-shot receipt is an explicit capability, not a slot on the ASC.
func test_owned_charge_receipt_cannot_be_consumed_by_a_matching_ordinary_application() -> void:
	var journal: GameplayAttributeWriteJournal = GameplayAttributeWriteJournal.new()
	var effect: GameplayEffect = _reversible_charge(4.0)
	var receipt: GameplayOwnedCharge = GameplayOwnedCharge.new(effect, 1.0, journal)
	var before: float = fixture.base_of(HEALTH)
	assert_not_null(asc.apply_gameplay_effect(effect, asc))
	var spec: GameplayEffectSpec = receipt.consume(asc)
	assert_not_null(spec)
	assert_null(receipt.consume(asc))
	assert_true(asc.apply_effect_spec_result(spec).is_ok())
	assert_true(journal.compensate(asc))
	assert_eq(fixture.base_of(HEALTH), before - 4.0, "the ordinary debit was never owned")


class DependentChargeSet extends TestAttributeSet:
	var receipt: GameplayEffectExecuteData = null
	var admitted: bool = false
	var missing_dependency: bool = false

	func post_gameplay_effect_execute(data: GameplayEffectExecuteData) -> void:
		if data.attribute_name != HEALTH:
			return
		receipt = data
		admitted = data.write_owned_dependency(&"missing" if missing_dependency else MANA, mana.base_value - 3.0)


func _dependent_charge_set() -> DependentChargeSet:
	var attributes: DependentChargeSet = DependentChargeSet.new()
	asc.attributes.set_attribute_sets([attributes] as Array[AttributeSet], false)
	return attributes


func test_explicit_dependent_debit_is_compensated_with_its_originating_cost() -> void:
	var attributes: DependentChargeSet = _dependent_charge_set()
	var refusing: RecordingCustomCost = _cost(&"dependent")
	refusing.commits = false
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.cost_effect = _reversible_charge(10.0)
		p.custom_costs = [refusing] as Array[GameplayAbilityCustomCost]
	)
	var before: float = fixture.base_of(&"mana")
	assert_eq(_commit(ability).status, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
	assert_true(attributes.admitted)
	assert_eq(fixture.base_of(HEALTH), 100.0)
	assert_eq(fixture.base_of(&"mana"), before)
	assert_not_null(attributes.receipt)
	if attributes.receipt != null:
		assert_false(attributes.receipt.write_owned_dependency(&"mana", 1.0), "closed hook cannot reuse debit capability")
	attributes.receipt = null


func test_refused_dependent_debit_does_not_leave_originating_charge() -> void:
	var attributes: DependentChargeSet = _dependent_charge_set()
	attributes.missing_dependency = true
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.cost_effect = _reversible_charge(10.0)
	)
	assert_eq(_commit(ability).status, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
	assert_false(attributes.admitted)
	assert_eq(fixture.base_of(HEALTH), 100.0)
	attributes.receipt = null


func test_declared_implicit_debits_join_the_cost_journal() -> void:
	var planned: TransactionalAttributeSet = TransactionalAttributeSet.new()
	asc.attributes.set_attribute_sets([planned] as Array[AttributeSet], false)
	var failing: RecordingCustomCost = _cost(&"bounded")
	failing.commits = false
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.cost_effect = Factory.instant([Factory.add(&"max_health", -60.0)])
		p.custom_costs = [failing] as Array[GameplayAbilityCustomCost]
	)
	assert_eq(_commit(ability).status, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
	assert_eq(planned.max_health.base_value, 100.0)
	assert_eq(planned.health.base_value, 100.0)
	assert_eq(planned.health.current_value, 100.0)
	assert_eq(planned.mana.base_value, 50.0)


class UnownedHookSet extends TestAttributeSet:
	func post_gameplay_effect_execute(data: GameplayEffectExecuteData) -> void:
		if data.attribute_name == HEALTH:
			mana.base_value -= 3.0


func test_unauthorized_post_execute_base_write_refuses_cost_without_adopting_it() -> void:
	var changed: UnownedHookSet = UnownedHookSet.new()
	asc.attributes.set_attribute_sets([changed] as Array[AttributeSet], false)
	var ability: ProbeAbility = _granted(func(p: ProbeAbility) -> void:
		p.cost_effect = _reversible_charge(10.0)
	)
	assert_eq(_commit(ability).status, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
	assert_eq(changed.health.base_value, 100.0)
	assert_eq(changed.mana.base_value, 47.0, "unowned writes are detected but not blindly compensated")
