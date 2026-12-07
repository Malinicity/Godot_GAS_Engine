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

func test_periodic_ticks_keep_the_admitted_modifier_layout_and_values() -> void:
	var effect: GameplayEffect = Factory.infinite_periodic([Factory.add(&"health", -3.0)], 1.0)
	var active: ActiveGameplayEffect = Factory.apply(fixture.asc, effect)
	assert_not_null(active)
	if active == null:
		return
	var authored: GameplayScalableMagnitude = effect.modifiers[0].magnitude as GameplayScalableMagnitude
	authored.value.value = -50.0
	effect.modifiers.clear()
	fixture.asc.scheduler.advance_time(1.0)
	assert_eq(fixture.base_of(&"health"), 97.0)
	assert_eq(active.spec.modifier_count(), 1)


func test_captured_builtin_modifier_cannot_be_changed_through_a_runtime_read() -> void:
	var effect: GameplayEffect = Factory.infinite([Factory.add(&"attack", 4.0)])
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect)
	var captured: GameplayEffectModifier = spec.lifetime_definition().modifier_at(0)
	var magnitude: GameplayScalableMagnitude = captured.magnitude as GameplayScalableMagnitude
	captured.attribute_name = &"health"
	magnitude.value.value = 999.0
	assert_eq(captured.resolved_attribute_name(), &"attack")
	assert_eq(spec.get_magnitude(0), 4.0)
	var authored: GameplayScalableMagnitude = effect.modifiers[0].magnitude as GameplayScalableMagnitude
	authored.value.value = 8.0
	var next_spec: GameplayEffectSpec = GameplayEffectSpec.new(effect)
	assert_eq(next_spec.get_magnitude(0), 8.0)


func test_stack_join_cannot_change_from_contributions_to_ticks() -> void:
	var effect: GameplayEffect = Factory.stacked(
		Factory.infinite([Factory.add(&"attack", 3.0)]), GameplayEffect.StackingType.AGGREGATE_BY_TARGET
	)
	var first: ActiveGameplayEffect = Factory.apply(fixture.asc, effect)
	effect.period = 1.0
	var second: ActiveGameplayEffect = Factory.apply(fixture.asc, effect)
	assert_not_null(first)
	assert_not_null(second)
	if first == null or second == null:
		return
	assert_not_same(first, second)
	assert_false(first.is_periodic())
	assert_true(second.is_periodic())
	assert_eq(fixture.asc.get_active_effects().size(), 2)


func test_modified_attribute_query_uses_captured_layout() -> void:
	var effect: GameplayEffect = Factory.infinite([Factory.add(&"attack", 4.0)])
	var active: ActiveGameplayEffect = Factory.apply(fixture.asc, effect)
	assert_not_null(active)
	effect.modifiers.clear()
	var query: GameplayEffectQuery = GameplayEffectQuery.new()
	query.modified_attribute = &"attack"
	assert_true(query.matches(active, fixture.asc))


func test_registered_capture_keeps_its_actor_and_attribute_when_authoring_changes() -> void:
	var definition: GameplayAttributeCaptureDefinition = GameplayAttributeCaptureDefinition.new()
	definition.attribute_name = &"health"
	definition.actor = GameplayAttributeCaptureDefinition.Actor.SOURCE
	var spec: GameplayEffectSpec = GameplayEffectSpec.new()
	assert_true(spec.register_capture(definition))
	assert_true(spec.capture_source_attributes(fixture.asc))
	definition.attribute_name = &"attack"
	definition.actor = GameplayAttributeCaptureDefinition.Actor.TARGET
	definition.policy = GameplayAttributeCaptureDefinition.Policy.LIVE
	fixture.set_base(&"health", 70.0)
	var read: AttributeCaptureResult = spec.resolve_capture(definition, fixture.asc, null)
	assert_true(read.is_ok())
	assert_eq(read.value, 100.0)


func test_aoe_copies_share_the_admitted_math_not_later_authoring() -> void:
	var other: ASCFixture = Fixture.create("SecondTarget")
	add_child_autofree(other.owner)
	other.asc.set_process(false)
	var effect: GameplayEffect = Factory.infinite([Factory.add(&"attack", 10.0)])
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect, GameplayEffectContext.new(fixture.owner))
	fixture.set_base(&"attack", 10.0)
	other.set_base(&"attack", 10.0)
	var first: ActiveGameplayEffect = fixture.asc.apply_effect_spec_to_target(spec, fixture.asc)
	var authored: GameplayScalableMagnitude = effect.modifiers[0].magnitude as GameplayScalableMagnitude
	authored.value.value = 80.0
	effect.modifiers.append(Factory.add(&"attack", 100.0))
	var second: ActiveGameplayEffect = fixture.asc.apply_effect_spec_to_target(spec, other.asc)
	assert_not_null(first)
	assert_not_null(second)
	if first == null or second == null:
		return
	assert_same(first.spec.lifetime_definition(), second.spec.lifetime_definition())
	assert_eq(first.spec.modifier_count(), 1)
	assert_eq(second.spec.modifier_count(), 1)
	assert_eq(fixture.current_of(&"attack"), 20.0)
	assert_eq(other.current_of(&"attack"), 20.0)


func test_reentrant_frame_advance_does_not_tick_the_same_effect_twice() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var active: ActiveGameplayEffect = Factory.apply(asc, Factory.duration([], 5.0))
	assert_not_null(active)
	asc.gameplay_event_received.connect(func(_event: GameplayEventData) -> void:
		asc._process(1.0)
	)
	asc.command_queue.enqueue_self_event(&"Event.NestedAdvance")
	asc._process(1.0)
	assert_eq(active.time_remaining, 4.0)


func test_reset_during_command_prevents_old_frame_advancing_new_effects() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var created: Array[ActiveGameplayEffect] = []
	asc.gameplay_event_received.connect(func(_event: GameplayEventData) -> void:
		asc.cleanup()
		created.append(Factory.apply(asc, Factory.duration([], 5.0)))
	)
	asc.command_queue.enqueue_self_event(&"Event.ResetEpoch")
	asc._process(1.0)
	assert_eq(created.size(), 1)
	if created.size() == 1 and created[0] != null:
		assert_eq(created[0].time_remaining, 5.0)
		asc._process(1.0)
		assert_eq(created[0].time_remaining, 4.0)


func test_spec_clock_is_independent_of_later_authoring_edits() -> void:
	var effect: GameplayEffect = Factory.duration([], 5.0)
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect)
	effect.policy = GameplayEffect.DurationPolicy.INSTANT
	var active: ActiveGameplayEffect = fixture.asc.apply_effect_spec(spec)
	assert_not_null(active)
	if active != null:
		assert_eq(active.duration_policy(), GameplayEffectTimingState.Policy.DURATION)
		assert_eq(active.time_remaining, 5.0)
		assert_true(fixture.asc.effects.contains_active(active))


func test_periodic_events_keep_captured_membership() -> void:
	const TICK_EVENT: StringName = &"Event.Lifetime.Tick"
	var effect: GameplayEffect = Factory.infinite_periodic([Factory.add(&"health", -1.0)], 1.0)
	effect.event_tags = [TICK_EVENT]
	var seen: Array[StringName] = []
	fixture.asc.gameplay_event_received.connect(func(event: GameplayEventData) -> void:
		seen.append(event.event_tag)
	)
	var active: ActiveGameplayEffect = Factory.apply(fixture.asc, effect)
	assert_not_null(active)
	effect.event_tags.clear()
	fixture.asc.scheduler.advance_time(1.0)
	assert_eq(seen.count(TICK_EVENT), 2)


func test_removal_chain_keeps_the_admitted_child_identity() -> void:
	var parent: GameplayEffect = Factory.infinite([])
	var component: GameplayEffectAdditionalEffectsComponent = GameplayEffectAdditionalEffectsComponent.new()
	var entry: GameplayEffectConditionalEffect = GameplayEffectConditionalEffect.new()
	entry.effect = Factory.instant([Factory.add(&"health", -7.0)])
	component.on_any_removal = [entry]
	parent.components = [component]
	var active: ActiveGameplayEffect = Factory.apply(fixture.asc, parent)
	assert_not_null(active)
	if active == null:
		return
	entry.effect = Factory.instant([Factory.add(&"health", -30.0)])
	component.on_any_removal.clear()
	fixture.asc.remove_active_effect(active)
	assert_eq(fixture.base_of(&"health"), 93.0)


func test_chance_and_target_requirements_are_captured_before_application() -> void:
	var effect: GameplayEffect = Factory.infinite([])
	var chance: GameplayEffectChanceToApplyComponent = GameplayEffectChanceToApplyComponent.new()
	var requirements: GameplayEffectTargetTagRequirementsComponent = GameplayEffectTargetTagRequirementsComponent.new()
	var query: GameplayTagQuery = GameplayTagQuery.new()
	query.root = GameplayTagQueryExpression.new()
	query.root.tags = [REQUIRED]
	requirements.application_query = query
	effect.components = [chance, requirements]
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect)
	chance.chance = 0.0
	query.root = null
	assert_null(fixture.asc.apply_effect_spec(spec), "original requirement still denies")
	fixture.asc.add_tag(REQUIRED)
	assert_not_null(fixture.asc.apply_effect_spec(spec), "original chance still allows")
	assert_null(Factory.apply(fixture.asc, effect), "new spec observes authored chance")


func test_component_slot_read_cannot_change_captured_chance() -> void:
	var effect: GameplayEffect = Factory.infinite([])
	var chance: GameplayEffectChanceToApplyComponent = GameplayEffectChanceToApplyComponent.new()
	effect.components = [chance]
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect)
	var exposed: GameplayEffectChanceToApplyComponent = spec.lifetime_definition().component_slots()[0] as GameplayEffectChanceToApplyComponent
	exposed.chance = 0.0
	assert_not_null(fixture.asc.apply_effect_spec(spec))
	assert_eq(chance.chance, 1.0)


func test_stack_with_a_changed_ongoing_predicate_has_independent_receipts() -> void:
	var effect: GameplayEffect = Factory.stacked(
		Factory.with_ongoing_requirement(Factory.infinite([]), [REQUIRED]),
		GameplayEffect.StackingType.AGGREGATE_BY_TARGET
	)
	fixture.asc.add_tag(REQUIRED)
	var first: ActiveGameplayEffect = Factory.apply(fixture.asc, effect)
	var same: ActiveGameplayEffect = Factory.apply(fixture.asc, effect)
	assert_same(first, same)
	effect.get_ongoing_query().root = null
	var second: ActiveGameplayEffect = Factory.apply(fixture.asc, effect)
	assert_not_null(second)
	assert_not_same(first, second)
	fixture.asc.remove_tag(REQUIRED)
	assert_true(first.inhibited)
	assert_false(second.inhibited)


func test_cyclic_query_snapshot_fails_closed_without_retaining_a_cycle() -> void:
	var query: GameplayTagQuery = GameplayTagQuery.new()
	var root: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
	root.operator = GameplayTagQueryExpression.Operator.NONE
	root.expressions.append(root)
	query.root = root
	var captured: GameplayTagQuery = query.detached_definition()
	root.expressions.clear()
	assert_false(captured.is_empty())
	assert_false(captured.matches_tags([]))
	assert_eq(captured.validate().status, GameplayTagQueryValidationResult.Status.CYCLIC_EXPRESSION)
	assert_true(captured.root.expressions.is_empty())
	assert_true(query.matches_tags([]))


func test_cleanup_refuses_new_gameplay_but_publishes_removal() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var effect: GameplayEffect = Factory.infinite([])
	var removed: Array[ActiveGameplayEffect] = []
	var admissions: Array[bool] = []
	assert_not_null(Factory.apply(asc, effect))
	asc.active_effect_removed.connect(func(row: ActiveGameplayEffect) -> void:
		removed.append(row)
		admissions.append(asc.apply_effect_spec_result(GameplayEffectSpec.new(effect)).is_ok())
		var event: GameplayEventData = GameplayEventData.new()
		event.event_tag = &"Event.ResetAdmission"
		admissions.append(asc.try_send_gameplay_event(event))
	)
	asc.cleanup()
	assert_eq(removed.size(), 1)
	assert_eq(admissions, [false, false] as Array[bool])
	assert_true(asc.get_active_effects().is_empty())
	assert_true(asc.can_accept_gameplay())
	assert_not_null(Factory.apply(asc, effect))


func test_recursive_scheduler_turn_does_not_consume_an_extra_turn() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var effect: GameplayEffect = Factory.turn_based([], 3, 1.0)
	effect.event_tags = [&"Event.RecursiveTurn"]
	var active: ActiveGameplayEffect = Factory.apply(asc, effect)
	assert_not_null(active)
	if active == null:
		return
	asc.gameplay_event_received.connect(func(_event: GameplayEventData) -> void:
		asc.scheduler.advance_turn()
	)
	asc.advance_turn()
	assert_eq(active.spec.remaining_turns, 2)
	assert_eq(active.completed_ticks, 1)


func test_reset_during_multiple_turns_stops_the_old_generation() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var effect: GameplayEffect = Factory.turn_based([], 3, 1.0)
	effect.event_tags = [&"Event.TurnReset"]
	var created: Array[ActiveGameplayEffect] = []
	assert_not_null(Factory.apply(asc, effect))
	asc.gameplay_event_received.connect(func(_event: GameplayEventData) -> void:
		asc.cleanup()
		created.append(Factory.apply(asc, Factory.turn_based([], 5)))
	)
	asc.advance_turn(3)
	assert_eq(created.size(), 1)
	if created.size() == 1 and created[0] != null:
		assert_eq(created[0].spec.remaining_turns, 5)
		asc.advance_turn()
		assert_eq(created[0].spec.remaining_turns, 4)


## Adversarial extension: math must be pure, but retired ownership must
## remain retired even if a custom calculation violates that contract.
class ReentrantExecution extends GameplayExecutionCalculation:
	var callback: Callable

	func execute(_spec: GameplayEffectSpec, _target: AbilitySystemComponent) -> Dictionary[StringName, float]:
		if callback.is_valid():
			callback.call()
		return {}


func test_reset_during_provisional_purge_cannot_restore_old_effects() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var old: GameplayEffect = Factory.granting(Factory.infinite([Factory.add(&"attack", 9.0)]), [GRANTED])
	assert_not_null(Factory.apply(asc, old))
	var base: float = fixture.base_of(&"attack")
	var execution: ReentrantExecution = ReentrantExecution.new()
	execution.callback = asc.cleanup
	var incoming: GameplayEffect = Factory.removing_effects_with_tags(Factory.instant([]), [GRANTED])
	incoming.executions = [execution]
	var result: GameplayEffectApplicationResult = Factory.apply_result(asc, incoming)
	assert_false(result.is_ok())
	assert_eq(asc.effects.active_count(), 0)
	assert_false(asc.has_tag(GRANTED))
	assert_eq(fixture.current_of(&"attack"), base)
	assert_eq(asc.attributes.contribution_count(), 0)
	assert_not_null(Factory.apply(asc, Factory.infinite([])))


func test_nested_application_reserves_a_distinct_contribution_order() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var nested: Array[ActiveGameplayEffect] = []
	var execution: ReentrantExecution = ReentrantExecution.new()
	execution.callback = func() -> void:
		nested.append(Factory.apply(asc, Factory.infinite([Factory.add(&"attack", 2.0)])))
	var outer: GameplayEffect = Factory.infinite([Factory.add(&"attack", 3.0)])
	outer.executions = [execution]
	var active: ActiveGameplayEffect = Factory.apply(asc, outer)
	assert_not_null(active)
	assert_eq(nested.size(), 1)
	if active == null or nested.size() != 1 or nested[0] == null:
		return
	assert_ne(active.application_order, nested[0].application_order)
	var base: float = fixture.base_of(&"attack")
	asc.remove_active_effect(active)
	assert_eq(fixture.current_of(&"attack"), base + 2.0)
	asc.remove_active_effect(nested[0])
	assert_eq(fixture.current_of(&"attack"), base)

func test_reset_from_added_callback_stops_old_application_outputs() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var effect: GameplayEffect = Factory.infinite([])
	effect.event_tags = [&"Event.Lifetime.Retired"]
	var received: Array[GameplayEventData] = []
	asc.gameplay_event_received.connect(func(event: GameplayEventData) -> void:
		received.append(event)
	)
	asc.active_effect_added.connect(func(_row: ActiveGameplayEffect) -> void:
		asc.cleanup()
	)
	Factory.apply(asc, effect)
	assert_eq(asc.effects.active_count(), 0)
	assert_true(received.is_empty())
	assert_true(asc.can_accept_gameplay())


func test_reset_from_first_effect_event_stops_later_events() -> void:
	var asc: AbilitySystemComponent = fixture.asc
	var effect: GameplayEffect = Factory.instant([])
	effect.event_tags = [&"Event.Lifetime.First", &"Event.Lifetime.Second"]
	var seen: Array[StringName] = []
	asc.gameplay_event_received.connect(func(event: GameplayEventData) -> void:
		seen.append(event.event_tag)
		asc.cleanup()
	)
	Factory.apply(asc, effect)
	assert_eq(seen.size(), 1)
	assert_true(asc.can_accept_gameplay())
