## Product-level regressions for GF-01 through GF-04.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")
const CueManagerScript = preload("res://addons/GAS_Engine/managers/gameplay_cue_manager.gd")
const POLICY = GameplayAbilityGrantState.PolicyMembership


func test_retirement_and_rollback_keep_distinct_order_contracts() -> void:
	var membership: GameplayEffectMembership = GameplayEffectMembership.new()
	var first: GameplayEffectIndexedRow = GameplayEffectIndexedRow.new()
	var second: GameplayEffectIndexedRow = GameplayEffectIndexedRow.new()
	var third: GameplayEffectIndexedRow = GameplayEffectIndexedRow.new()
	membership.append(first)
	membership.append(second)
	membership.append(third)
	var position: int = membership.extract(second)
	membership.erase(first)
	membership.restore(second, position)
	assert_eq(membership.rows_snapshot(), [third, second] as Array[GameplayEffectIndexedRow])
	assert_eq(membership.index.filed_count(), 2)
	membership.erase(third)
	assert_eq(membership.rows_snapshot(), [second] as Array[GameplayEffectIndexedRow])
	assert_eq(membership.index.filed_count(), 1)
	membership.clear()


func test_policy_index_excludes_manual_grants_and_releases_retired_entries() -> void:
	var subject: ASCFixture = Fixture.create("PolicyIndex")
	add_child_autofree(subject.owner)
	var registry: GameplayAbilityGrantRegistry = subject.asc.ability_runtime.grants
	for index: int in 64:
		AbilityFactory.give(subject.asc, ProbeAbility.build(StringName("Ability.Manual%d" % index)))
	var passive: ProbeAbility = ProbeAbility.build(&"Ability.Passive")
	passive.activation_policy = GameplayAbility.ActivationPolicy.PASSIVE
	var trigger: GameplayAbilityEventTrigger = GameplayAbilityEventTrigger.for_tag(&"State.GF")
	trigger.source = GameplayAbilityEventTrigger.Source.OWNED_TAG_PRESENT
	passive.gameplay_event_triggers = [trigger]
	var spec: GameplayAbilitySpec = AbilityFactory.give(subject.asc, passive)
	assert_not_null(spec)
	if spec == null:
		return
	assert_eq(registry.snapshot().size(), 65)
	assert_eq(registry.policy_snapshot(POLICY.PASSIVE), [spec] as Array[GameplayAbilityGrantState])
	assert_eq(registry.policy_snapshot(POLICY.OWNED_TAG_PRESENT), [spec] as Array[GameplayAbilityGrantState])
	assert_true(registry.policy_snapshot(POLICY.OWNED_TAG_ADDED).is_empty())
	assert_true(subject.asc.remove_ability_handle(spec.handle))
	assert_true(registry.policy_snapshot(POLICY.PASSIVE).is_empty())
	assert_true(registry.policy_snapshot(POLICY.OWNED_TAG_PRESENT).is_empty())
	subject.asc.cleanup()
	assert_true(registry.snapshot().is_empty())


func test_mutable_definition_replacement_cannot_hide_a_policy_candidate() -> void:
	var registry: GameplayAbilityGrantRegistry = GameplayAbilityGrantRegistry.new()
	registry.bind_owner(412)
	var spec: GameplayAbilitySpec = GameplayAbilitySpec.new()
	spec.handle = registry.issue_handle()
	var probe: ProbeAbility = ProbeAbility.build(&"Ability.Frozen")
	spec.definition = GameplayAbilityDefinitionSnapshot.from_probe(null, probe)
	probe.free()
	assert_true(registry.register(spec))
	assert_true(registry.policy_snapshot(POLICY.PASSIVE).is_empty())
	spec.definition = GameplayAbilityDefinitionSnapshot.new()
	spec.definition.activation_policy = GameplayAbility.ActivationPolicy.PASSIVE
	assert_eq(registry.policy_snapshot(POLICY.PASSIVE), [spec] as Array[GameplayAbilityGrantState])
	registry.forget(spec)
	assert_true(registry.policy_snapshot(POLICY.PASSIVE).is_empty())
	assert_false(spec.policy_membership_changed.has_connections())
	registry.close()


func test_missing_attribute_reads_do_not_retain_empty_buckets() -> void:
	var contributions: GameplayAttributeContributions = GameplayAttributeContributions.new()
	for index: int in 128:
		assert_true(contributions.copy_for(StringName("Absent%d" % index)).is_empty())
	assert_eq(contributions._by_attribute.size(), 0)
	var modifier: AttributeModifierContribution = AttributeModifierContribution.new()
	modifier.attribute_name = &"attack"
	modifier.application_order = 5
	contributions.add([modifier])
	assert_eq(contributions.count(), 1)
	contributions.remove_of(5)
	assert_eq(contributions.count(), 0)
	assert_eq(contributions._by_attribute.size(), 0)


func test_dependency_order_matches_declaration_passes_including_cycles() -> void:
	var names: Array[StringName] = [&"a", &"b", &"c", &"d", &"e", &"f"]
	var bounds: Dictionary[StringName, StringName] = {&"a": &"d", &"b": &"c", &"c": &"d", &"f": &"e"}
	assert_eq(GameplayAttributeDependencyPlan._pass_order(names, bounds),
		[&"d", &"e", &"f", &"a", &"c", &"b"] as Array[StringName])
	bounds[&"e"] = &"f"
	assert_eq(GameplayAttributeDependencyPlan._pass_order(names, bounds),
		[&"d", &"a", &"c", &"b"] as Array[StringName])


func _cue_scene(label_name: String) -> PackedScene:
	var cue: GameplayCueNotify = GameplayCueNotify.new()
	cue.name = label_name
	cue.auto_destroy = false
	var scene: PackedScene = PackedScene.new()
	var packed: Error = scene.pack(cue)
	cue.free()
	assert_eq(packed, OK)
	return scene


func test_rebinding_discards_old_dormant_cue_and_unbinding_releases_running_cue() -> void:
	var manager: CueManagerScript = CueManagerScript.new()
	add_child_autofree(manager)
	var target: Node = Node.new()
	add_child_autofree(target)
	var tag: StringName = &"Cue.GF.Rebinding"
	assert_true(manager.bind_cue(tag, _cue_scene("Original")))
	assert_not_null(manager.catalog.flags_for(tag))
	var params: GameplayCueParams = GameplayCueParams.for_target(tag, target, target, 1.0)
	manager.execute_cue(params)
	assert_eq(target.get_child_count(), 1)
	if target.get_child_count() != 1:
		return
	var old: GameplayCueNotify = target.get_child(0) as GameplayCueNotify
	var old_id: int = old.get_instance_id()
	old.finish_cue()
	assert_eq(manager.get_pooled_count(tag), 1)
	assert_true(manager.bind_cue(tag, _cue_scene("Replacement")))
	assert_false(manager.catalog.flags.has(tag))
	assert_not_null(manager.catalog.flags_for(tag))
	assert_eq(manager.get_pooled_count(tag), 0)
	await wait_process_frames(2)
	assert_false(is_instance_id_valid(old_id))
	manager.execute_cue(params)
	assert_eq(target.get_child_count(), 1)
	if target.get_child_count() != 1:
		return
	var running: GameplayCueNotify = target.get_child(0) as GameplayCueNotify
	var running_id: int = running.get_instance_id()
	assert_eq(String(running.name), "Replacement")
	assert_true(manager.unbind_cue(tag))
	assert_null(manager.catalog.flags_for(tag))
	running.finish_cue()
	await wait_process_frames(2)
	assert_false(is_instance_id_valid(running_id))
	assert_eq(manager.get_pooled_count(tag), 0)
	assert_false(manager._pool.has(tag))
	assert_eq(manager.get_pooled_count(&"Cue.GF.Unknown"), 0)
	assert_false(manager._pool.has(&"Cue.GF.Unknown"))


func test_task_owner_buckets_preserve_order_and_release_only_the_addressed_owner() -> void:
	var subject: ASCFixture = Fixture.create("TaskBuckets")
	add_child_autofree(subject.owner)
	var first: GameplayAbilitySpec = AbilityFactory.give(subject.asc, ProbeAbility.build(&"Ability.First"))
	var second: GameplayAbilitySpec = AbilityFactory.give(subject.asc, ProbeAbility.build(&"Ability.Second"))
	assert_not_null(first)
	assert_not_null(second)
	if first == null or second == null:
		return
	var tasks: AbilityTaskRuntime = subject.asc.ability_runtime.tasks
	var a: AbilityTaskWaitDelay = first.per_actor_instance.wait_delay(10.0)
	var b: AbilityTaskWaitDelay = second.per_actor_instance.wait_delay(10.0)
	var c: AbilityTaskWaitDelay = first.per_actor_instance.wait_delay(10.0)
	assert_not_null(a)
	assert_not_null(b)
	assert_not_null(c)
	if a == null or b == null or c == null:
		return
	assert_eq(tasks.active_tasks(), [a, b, c] as Array[GameplayAbilityTask])
	assert_eq(tasks._tasks_for(first.per_actor_instance), [a, c] as Array[GameplayAbilityTask])
	tasks.cancel_for_ability(first.per_actor_instance, GameplayAbilityTask.CancelReason.MANUAL)
	assert_true(a.is_finished())
	assert_true(c.is_finished())
	assert_false(b.is_finished())
	assert_eq(tasks.active_tasks(), [b] as Array[GameplayAbilityTask])
	b.cancel(GameplayAbilityTask.CancelReason.MANUAL)
	assert_eq(tasks.active_count(), 0)
	assert_true(tasks._by_owner.is_empty())


func test_projection_without_excluded_application_keeps_detached_order() -> void:
	var ledger: GameplayAttributeContributions = GameplayAttributeContributions.new()
	var standing: AttributeModifierContribution = AttributeModifierContribution.new()
	standing.attribute_name = &"attack"
	standing.application_order = 1
	ledger.add([standing])
	var extra: AttributeModifierContribution = AttributeModifierContribution.new()
	extra.attribute_name = &"attack"
	extra.application_order = 2
	var result: Array[AttributeModifierContribution] = ledger.projected(&"attack", [extra], 99)
	assert_eq(result, [standing, extra] as Array[AttributeModifierContribution])
	result.clear()
	assert_eq(ledger.copy_for(&"attack"), [standing] as Array[AttributeModifierContribution])
	assert_eq(ledger.projected(&"attack", [extra], 1), [extra] as Array[AttributeModifierContribution])


func test_absent_purge_keeps_current_only_publication_contract() -> void:
	var first: AttributeMutationResult = AttributeMutationResult.new()
	first.attribute_name = &"health"
	first.old_current_value = 100.0
	first.new_current_value = 90.0
	first.current_changed = true
	var base_only: AttributeMutationResult = AttributeMutationResult.new()
	base_only.attribute_name = &"mana"
	base_only.base_changed = true
	var changes: Array[AttributeMutationResult] = GameplayEffectPurgeTransaction.merge_attribute_changes([], [first, base_only])
	assert_eq(changes, [first] as Array[AttributeMutationResult])
	assert_eq(changes[0].old_current_value, 100.0)


func test_gf05_cue_delta_preserves_order_and_duplicate_occurrences() -> void:
	var before: GameplayNetState = GameplayNetState.snapshot()
	var after: GameplayNetState = GameplayNetState.snapshot()
	before.cues.assign([&"Cue.Old", &"Cue.Keep", &"Cue.Old", &"Cue.Other"])
	after.cues.assign([&"Cue.New", &"Cue.Keep", &"Cue.New", &"Cue.Last"])
	var delta: GameplayNetState = GameplayReplicationUseCase.delta_between(before, after)
	assert_eq(delta.cues, [&"Cue.New", &"Cue.New", &"Cue.Last"] as Array[StringName])
	assert_eq(delta.ended_cues, [&"Cue.Old", &"Cue.Old", &"Cue.Other"] as Array[StringName])
	assert_eq(before.cues.size(), 4)
	assert_eq(after.cues.size(), 4)


func test_gf05_ready_first_retains_delayed_head_and_cancels_in_sequence() -> void:
	var queue: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
	var delayed: GameplayAbilityCommandQueue.Receipt = queue.enqueue_self_event(&"Event.Delayed", 0.0, 2.0)
	var ready: GameplayAbilityCommandQueue.Receipt = queue.enqueue_self_event(&"Event.Ready")
	assert_false(queue.has_ready_work())
	queue.delivery_policy = GameplayAbilityCommandQueue.DeliveryPolicy.READY_FIRST
	assert_eq(queue.ready_count(), 1)
	assert_true(queue.has_ready_work())
	queue.advance_time(2.0)
	assert_eq(queue.ready_count(), 2)
	queue.cancel_pending()
	assert_eq(queue.pending_count(), 0)
	assert_eq(delayed.status, GameplayAbilityCommandQueue.Status.CANCELLED)
	assert_eq(ready.status, GameplayAbilityCommandQueue.Status.CANCELLED)
	var trace: Array[GameplayAbilityCommandQueue.TraceEntry] = queue.recent_trace()
	assert_eq(trace.size(), 2)
	assert_eq(trace[0].sequence, delayed.sequence)
	assert_eq(trace[1].sequence, ready.sequence)


func test_gf06_foreign_entity_cannot_retire_an_owned_composition() -> void:
	var subject: ASCFixture = Fixture.create("CompositionOwner")
	var foreign: ASCFixture = Fixture.create("ForeignOwner")
	add_child_autofree(subject.owner)
	add_child_autofree(foreign.owner)
	var graph: GameplayEntityComposition = subject.asc._composition
	graph.cleanup(foreign.asc)
	graph.dispose(foreign.asc)
	assert_true(subject.asc.can_accept_gameplay())
	assert_true(foreign.asc.can_accept_gameplay())
	subject.asc.dispose()
	assert_false(subject.asc.can_accept_gameplay())
	assert_true(foreign.asc.can_accept_gameplay())
	assert_null(subject.asc.register_attribute_set(subject.attributes))
	assert_false(subject.asc.bind_ability_handle_to_input(null, 7))


func test_registered_grant_identity_rejects_scalar_and_row_replacement() -> void:
	var registry: GameplayAbilityGrantRegistry = GameplayAbilityGrantRegistry.new()
	registry.bind_owner(710)
	var row: GameplayAbilityGrantState = GameplayAbilityGrantState.new()
	var issued: GameplayAbilityHandle = registry.issue_handle()
	row.handle = issued
	assert_true(registry.register(row))
	var original_id: int = issued.id
	issued.id = original_id + 1
	issued.owner_instance_id = 711
	row.handle = registry.issue_handle()
	assert_eq(issued.id, original_id)
	assert_eq(issued.owner_instance_id, 710)
	assert_same(row.handle, issued)
	assert_same(registry.resolve(issued), row)
	registry.forget(row)
	assert_null(registry.resolve(issued))
	row.handle = registry.issue_handle()
	assert_true(registry.register(row))
	assert_ne(row.handle.id, original_id)
	registry.close()


func test_effect_identity_stays_sealed_during_provisional_removal() -> void:
	var registry: GameplayEffectHandleRegistry = GameplayEffectHandleRegistry.new()
	registry.bind_owner(712)
	var row: ActiveGameplayEffect = ActiveGameplayEffect.new()
	var issued: GameplayEffectHandle = registry.new_handle()
	row.handle = issued
	registry.register(row)
	var original_id: int = issued.id
	registry.forget(row)
	issued.id = original_id + 1
	issued.owner_instance_id = 713
	row.handle = registry.new_handle()
	assert_eq(issued.id, original_id)
	assert_eq(issued.owner_instance_id, 712)
	assert_same(row.handle, issued)
	registry.register(row)
	assert_same(registry.resolve(issued), row)
	registry.forget(row)
	assert_null(registry.resolve(issued))
	registry.close()


func test_captured_attribute_twins_cannot_change_frozen_calculation() -> void:
	var authored: GameplayAttributeBasedMagnitude = GameplayAttributeBasedMagnitude.new()
	authored.capture = GameplayAttributeCaptureDefinition.new()
	authored.capture.attribute_name = &"attack"
	authored.calculation = GameplayAttributeBasedMagnitude.Calculation.BONUS_MAGNITUDE
	var modifier: GameplayEffectModifier = GameplayEffectModifier.new()
	modifier.attribute_name = &"health"
	modifier.magnitude = authored
	var effect: GameplayEffect = GameplayEffect.new()
	effect.modifiers = [modifier]
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect)
	var captured: GameplayAttributeBasedMagnitude = spec.lifetime_definition().modifier_at(0).magnitude as GameplayAttributeBasedMagnitude
	var readings: Array[GameplayAttributeCaptureDefinition] = captured.required_captures()
	assert_eq(readings.size(), 3)
	if readings.size() != 3:
		return
	readings[1].value = GameplayAttributeCaptureDefinition.Value.CURRENT
	readings[2].attribute_name = &"mana"
	assert_eq(captured.required_captures()[1].value, GameplayAttributeCaptureDefinition.Value.BASE)
	assert_eq(captured.required_captures()[2].attribute_name, &"attack")


func test_disposed_entity_rejects_new_state_and_cue_admission() -> void:
	var subject: ASCFixture = Fixture.create("TerminalState")
	add_child_autofree(subject.owner)
	var asc: AbilitySystemComponent = subject.asc
	var original: float = asc.get_attribute_base(&"health")
	asc.dispose()
	var changes: Array[StringName] = []
	asc.tag_added.connect(func(tag: StringName) -> void: changes.append(tag))
	asc.cue_executed.connect(func(tag: StringName) -> void: changes.append(tag))
	var refused: AttributeMutationResult = asc.set_attribute_base(&"health", original + 1.0)
	assert_false(refused.is_ok())
	assert_false(asc.apply_attribute_base_delta(&"health", 10.0).is_ok())
	assert_false(asc.apply_replicated_attribute(&"health", true, 1.0, true, 2.0).is_ok())
	asc.add_tag(&"Status.Terminal")
	asc.set_tag_count(&"Status.Terminal", 4)
	asc.remove_tag(&"Status.Terminal")
	asc.clear_tag(&"Status.Terminal")
	asc.init_ability_actor_info(subject.owner)
	var params: GameplayCueParams = GameplayCueParams.new()
	params.cue_tag = &"Cue.Terminal"
	asc.execute_cue(params)
	assert_false(asc.activate_persistent_cue(params).is_valid())
	assert_eq(asc.get_attribute_base(&"health"), original)
	assert_false(asc.has_tag(&"Status.Terminal"))
	assert_null(asc.actor_info.owner)
	assert_true(changes.is_empty())


func test_target_hit_readings_cannot_mutate_recorded_aim() -> void:
	var target: Node2D = Node2D.new()
	add_child_autofree(target)
	target.position = Vector2(4.0, 7.0)
	var aim: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	assert_true(aim.append_node(target))
	var reading: GameplayTargetHit = aim.get_all_hits()[0]
	reading.collider = null
	reading.position_2d = Vector2.ZERO
	aim.get_hits_for_node(target)[0].has_position = false
	aim.first_hit_for(target).space_kind = GameplayTargetHit.SpaceKind.THREE_D
	var retained: GameplayTargetHit = aim.first_hit_for(target)
	assert_same(retained.collider, target)
	assert_eq(retained.position_2d, Vector2(4.0, 7.0))
	assert_true(retained.has_position)
	assert_eq(retained.space_kind, GameplayTargetHit.SpaceKind.TWO_D)
	assert_eq(aim.get_target_nodes(), [target] as Array[Node])


class CountedContextPayload extends GameplayEffectContextPayload:
	var copies: int = 0
	func create_application_copy() -> GameplayEffectContextPayload:
		copies += 1
		if copies > 1:
			return null
		return CountedContextPayload.new()


func test_targeted_effect_copies_payload_exactly_once() -> void:
	var context: GameplayEffectContext = GameplayEffectContext.new()
	var payload: CountedContextPayload = CountedContextPayload.new()
	assert_true(context.add_payload(payload))
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(null, context)
	var aim: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	assert_true(aim.append_location(Vector2(1.0, 2.0)))
	var copied: GameplayEffectSpec = spec.create_application_copy_for(aim)
	assert_not_null(copied)
	assert_eq(payload.copies, 1)
	if copied != null:
		assert_eq(copied.context.payloads.size(), 1)
		assert_not_same(copied.context.payloads[0], payload)
		assert_not_same(copied.context.target_data, aim)
		assert_true(copied.context.target_data.has_locations())
	assert_null(spec.create_application_copy_for(aim))


class SelfCopyPayload extends GameplayEffectContextPayload:
	func create_application_copy() -> GameplayEffectContextPayload:
		return self


func test_payload_copy_rejects_source_alias() -> void:
	var context: GameplayEffectContext = GameplayEffectContext.new()
	assert_true(context.add_payload(SelfCopyPayload.new()))
	assert_null(context.create_application_copy())


func test_consumer_readings_do_not_expose_authoritative_storage() -> void:
	var subject: ASCFixture = Fixture.create("DetachedReadings")
	add_child_autofree(subject.owner)
	var asc: AbilitySystemComponent = subject.asc
	var attribute: AttributeData.Reading = asc.read_attribute(&"attack")
	assert_not_null(attribute)
	attribute.base_value = 400.0
	assert_eq(asc.get_attribute_base(&"attack"), 10.0)
	assert_null(asc.read_attribute(&"missing"))
	var spec: GameplayAbilitySpec = GameplayAbilitySpec.new()
	spec.dynamic_tags.append(&"Ability.Original")
	var grant: GameplayAbilitySpec.Reading = spec.reading()
	grant.dynamic_tags.clear()
	grant.level = 99.0
	assert_eq(spec.level, 1.0)
	assert_eq(spec.dynamic_tags.size(), 1)
	var active: ActiveGameplayEffect = ActiveGameplayEffect.new()
	active.granted_tags.append(&"State.Original")
	var effect: ActiveGameplayEffect.Reading = active.reading()
	effect.granted_tags.clear()
	effect.stack_count = 8
	assert_eq(active.stack_count, 1)
	assert_eq(active.granted_tags.size(), 1)
	assert_null(asc.read_ability(null))
	assert_null(asc.read_active_effect(null))
