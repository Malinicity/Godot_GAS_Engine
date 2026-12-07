## Lifetime receipts remain stable when their authoring changes.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const Factory = preload("res://test/fixtures/test_effect_factory.gd")
const REQUIRED: StringName = &"Status.Lifetime.Required"
const GRANTED: StringName = &"Status.Lifetime.Granted"

var fixture: ASCFixture = null


func before_each() -> void:
	fixture = Fixture.create("Lifetime")
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)


func after_each() -> void:
	fixture = null


func test_ongoing_requirement_remains_the_captured_query() -> void:
	var definition: GameplayEffect = Factory.with_ongoing_requirement(Factory.infinite([]), [REQUIRED])
	fixture.asc.add_tag(REQUIRED)
	var active: ActiveGameplayEffect = Factory.apply(fixture.asc, definition)
	assert_not_null(active)
	definition.get_ongoing_query().root = null
	fixture.asc.remove_tag(REQUIRED)
	assert_true(active.inhibited, "the indexed requirement is still the one evaluated")
	fixture.asc.add_tag(REQUIRED)
	assert_false(active.inhibited)


func test_stack_limit_and_expiration_remain_the_original_rules() -> void:
	var definition: GameplayEffect = Factory.stacked(Factory.duration([], 2.0), GameplayEffect.StackingType.AGGREGATE_BY_TARGET, 1)
	var first: ActiveGameplayEffect = Factory.apply(fixture.asc, definition)
	definition.stack_limit_count = 9
	definition.stack_expiration_policy = GameplayEffect.StackExpirationPolicy.REFRESH_DURATION
	var joined: ActiveGameplayEffect = Factory.apply(fixture.asc, definition)
	assert_same(first, joined)
	assert_eq(first.stack_count, 1)
	fixture.asc.scheduler.advance_time(2.0)
	assert_eq(fixture.asc.get_active_effects().size(), 0)


func test_purge_of_own_stack_creates_a_fresh_registered_row() -> void:
	var definition: GameplayEffect = Factory.stacked(Factory.granting(Factory.infinite([]), [GRANTED]), GameplayEffect.StackingType.AGGREGATE_BY_TARGET)
	var remover: GameplayEffectRemoveOtherEffectsComponent = GameplayEffectRemoveOtherEffectsComponent.new()
	remover.query = GameplayEffectQuery.new()
	remover.query.effect_definition = definition
	definition.components.append(remover)
	var first: ActiveGameplayEffect = Factory.apply(fixture.asc, definition)
	var next_effect: ActiveGameplayEffect = Factory.apply(fixture.asc, definition)
	assert_not_null(next_effect)
	assert_not_same(first, next_effect)
	assert_false(fixture.asc.effects.contains_active(first))
	assert_true(fixture.asc.effects.contains_active(next_effect))
	assert_eq(fixture.asc.get_active_effects().size(), 1)
	assert_eq(fixture.asc.tags.count_exact(GRANTED), 1)
	# Remove the authored self-reference so this regression creates no resource cycle.
	remover.query.effect_definition = null


func test_immunity_preserves_original_filter_identity() -> void:
	var incoming: GameplayEffect = Factory.instant([Factory.add(&"health", -5.0)])
	var guard: GameplayEffect = Factory.infinite([])
	var immunity: GameplayEffectImmunityComponent = GameplayEffectImmunityComponent.new()
	immunity.incoming_effect_query = GameplayEffectQuery.new()
	immunity.incoming_effect_query.effect_definition = incoming
	guard.components = [immunity]
	var active: ActiveGameplayEffect = Factory.apply(fixture.asc, guard)
	assert_not_null(active)
	immunity.incoming_effect_query.effect_definition = Factory.instant([])
	assert_null(Factory.apply(fixture.asc, incoming))
	assert_eq(fixture.base_of(&"health"), 100.0)
