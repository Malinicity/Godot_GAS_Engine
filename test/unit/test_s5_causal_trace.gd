## The numeric trace has stable, bounded, detached readings.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const AbilityFactory = preload("res://test/fixtures/test_ability_factory.gd")
const EffectFactory = preload("res://test/fixtures/test_effect_factory.gd")
const Actor = preload("res://test/fixtures/probe_ability.gd")


func test_network_spans_preserve_local_causality_and_wire_identity() -> void:
	var runtime: GameplayNetworkRuntime = GameplayNetworkRuntime.new()
	var outer: GameplayIngressLedger = GameplayIngressLedger.new()
	outer.bind_owner(91)
	var parent: GameplayIngressLedger.Span = outer.begin(GameplayIngressLedger.Kind.EVENT)
	var message: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.GENERIC_CONFIRM, GameplayNetEntityId.of(123))
	message.sequence = 17
	runtime.receive_from_peer(message, 2)
	outer.finish(parent, true)
	var rows: Array[GameplayIngressLedger.Span] = runtime.causal_trace.recent()
	assert_eq(rows.size(), 1)
	if rows.size() == 1:
		var row: GameplayIngressLedger.Span = rows[0]
		assert_eq(row.parent_id, parent.id)
		assert_eq(row.network_entity, 123)
		assert_eq(row.packet_sequence, 17)
		assert_eq(row.network_peer, 2)
		assert_gte(row.finished_usec, row.started_usec)
		row.network_entity = -1
		assert_eq(runtime.causal_trace.recent()[0].network_entity, 123)
	assert_eq(GameplayIngressLedger.active_id(), 0)
	for _step: int in range(GameplayIngressLedger.CAPACITY + 9):
		runtime.receive_packet(PackedByteArray(), 2)
	rows = runtime.causal_trace.recent()
	assert_eq(rows.size(), GameplayIngressLedger.CAPACITY)
	for row: GameplayIngressLedger.Span in rows:
		assert_eq(row.kind, GameplayIngressLedger.Kind.NETWORK_DECODE_REFUSED)
		assert_false(row.accepted)
	runtime.dispose()

## The ledger is shared across the composition roots, but no span object is.
func test_all_ingress_kinds_preserve_nested_and_deferred_identity() -> void:
	var producer: GameplayIngressLedger = GameplayIngressLedger.new()
	var consumer: GameplayIngressLedger = GameplayIngressLedger.new()
	producer.bind_owner(1)
	consumer.bind_owner(2)
	for raw: int in GameplayIngressLedger.Kind.values():
		var kind: GameplayIngressLedger.Kind = raw as GameplayIngressLedger.Kind
		var parent: GameplayIngressLedger.Span = producer.begin(kind, raw + 1)
		var child: GameplayIngressLedger.Span = consumer.begin(kind)
		assert_eq(child.parent_id, parent.id)
		consumer.finish(child, true)
		var deferred: GameplayIngressLedger.Span = consumer.reserve(kind)
		producer.finish(parent, true)
		assert_eq(GameplayIngressLedger.active_id(), 0)
		consumer.enter(deferred)
		assert_eq(deferred.parent_id, parent.id)
		consumer.finish(deferred, false)
		consumer.finish(deferred, true)
		assert_eq(GameplayIngressLedger.active_id(), 0)
		var rows: Array[GameplayIngressLedger.Span] = consumer.recent()
		assert_eq(rows[-1].id, deferred.id)
		assert_false(rows[-1].accepted)
		assert_eq(rows[-1].entity_id, 2)
	assert_eq(producer.recent().size(), GameplayIngressLedger.Kind.size())
	assert_eq(consumer.recent().size(), GameplayIngressLedger.Kind.size() * 2)

## Exercise the actual composition roots, not merely the enum's ledger methods.
func test_local_producers_reach_the_shared_ingress() -> void:
	var fixture: ASCFixture = Fixture.create("S5Trace")
	add_child_autofree(fixture.owner)
	var asc: AbilitySystemComponent = fixture.asc
	asc.set_process(false)
	var handle: GameplayAbilityHandle = asc.give_ability_script(Actor)
	var spec: GameplayAbilitySpec = asc.get_ability_spec(handle)
	var probe: ProbeAbility = spec.per_actor_instance as ProbeAbility
	probe.channels = true
	probe.commits = true
	asc.command_queue.enqueue_activate(handle)
	asc.command_queue.flush(asc)
	assert_true(probe.is_active)
	asc.input_confirm()
	asc.ability_runtime.remote_input(spec, false)
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = &"Event.Trace"
	event.instigator = fixture.owner
	event.target = fixture.owner
	asc.send_gameplay_event(event)
	var aim: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	aim.append_node(fixture.owner)
	asc.submit_ability_target_data(probe, aim)
	var task: AbilityTaskWaitDelay = AbilityTaskWaitDelay.create(probe, 0.25)
	assert_not_null(asc.register_ability_task(task))
	asc.ability_runtime.advance_time(0.25)
	probe.channel_gate.emit()
	asc.remove_ability_handle(handle)
	var effect: GameplayEffect = EffectFactory.periodic([EffectFactory.add(&"attack", 1.0)], 1.0, 0.5)
	assert_not_null(asc.apply_gameplay_effect(effect))
	asc.scheduler.advance_time(1.0)
	_exercise_policy_ingress(asc)
	var seen: Dictionary[GameplayIngressLedger.Kind, bool] = {}
	var rows: Array[GameplayIngressLedger.Span] = asc.command_queue.ingress.recent()
	for span: GameplayIngressLedger.Span in rows:
		seen[span.kind] = true
	for raw: int in GameplayIngressLedger.Kind.values():
		var kind: GameplayIngressLedger.Kind = raw as GameplayIngressLedger.Kind
		if kind == GameplayIngressLedger.Kind.NETWORK_RECEIVE or kind == GameplayIngressLedger.Kind.NETWORK_PUBLISH or kind == GameplayIngressLedger.Kind.NETWORK_DECODE_REFUSED:
			continue
		assert_true(seen.has(kind), "actual producer missing kind=%d" % raw)
	assert_eq(GameplayIngressLedger.active_id(), 0)
	asc.cleanup()


func _exercise_policy_ingress(asc: AbilitySystemComponent) -> void:
	var passive: ProbeAbility = ProbeAbility.build(&"Ability.TracePassive")
	passive.activation_policy = GameplayAbility.ActivationPolicy.PASSIVE
	var passive_spec: GameplayAbilitySpec = AbilityFactory.give(asc, passive)
	assert_not_null(passive_spec)
	var trigger: GameplayAbilityEventTrigger = GameplayAbilityEventTrigger.for_tag(&"State.TraceWake")
	trigger.source = GameplayAbilityEventTrigger.Source.OWNED_TAG_ADDED
	var edge: ProbeAbility = ProbeAbility.build(&"Ability.TraceEdge")
	edge.activation_policy = GameplayAbility.ActivationPolicy.ON_GAMEPLAY_EVENT
	edge.gameplay_event_triggers = [trigger]
	var edge_spec: GameplayAbilitySpec = AbilityFactory.give(asc, edge)
	assert_not_null(edge_spec)
	asc.add_tag(&"State.TraceWake")
