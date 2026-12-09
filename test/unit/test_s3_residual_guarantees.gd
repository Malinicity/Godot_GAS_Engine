## Causal ingress and mixed-demand allocation across real ASC boundaries.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const ActorScript = preload("res://test/fixtures/probe_ability.gd")
const EVENT: StringName = &"Event.CausalIngress"

var fixture: ASCFixture = null
var asc: AbilitySystemComponent = null


func before_each() -> void:
	fixture = Fixture.create("CausalSource")
	add_child_autofree(fixture.owner)
	asc = fixture.asc
	asc.set_process(false)


func after_each() -> void:
	asc.cleanup()
	await wait_process_frames(2)
	fixture = null
	asc = null


func test_cross_entity_deferred_activation_keeps_its_event_cause() -> void:
	var other: ASCFixture = Fixture.create("CausalTarget")
	add_child_autofree(other.owner)
	other.asc.set_process(false)
	var handle: GameplayAbilityHandle = other.asc.give_ability_script(ActorScript)
	var queued: Array[GameplayAbilityCommandQueue.Receipt] = []
	asc.gameplay_event_received.connect(func(_event: GameplayEventData) -> void:
		queued.append(other.asc.command_queue.enqueue_activate(handle))
	, CONNECT_ONE_SHOT)
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = EVENT
	assert_true(asc.try_send_gameplay_event(event))
	assert_eq(queued.size(), 1)
	var source_trace: Array[GameplayIngressLedger.Span] = asc.command_queue.ingress.recent()
	var source: GameplayIngressLedger.Span = source_trace[source_trace.size() - 1]
	assert_eq(source.kind, GameplayIngressLedger.Kind.EVENT)
	var receipt: GameplayAbilityCommandQueue.Receipt = queued[0]
	assert_eq(receipt.causal_parent_id(), source.id)
	assert_eq(other.asc.command_queue.flush(other.asc), 1)
	assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
	var linked: bool = false
	for entry: GameplayIngressLedger.Span in other.asc.command_queue.ingress.recent():
		if entry.kind == GameplayIngressLedger.Kind.ACTIVATE and entry.parent_id == receipt.causal_id():
			linked = entry.activation_id == receipt.activation_id and entry.entity_id != source.entity_id
	assert_true(linked)
	var trace: Array[GameplayAbilityCommandQueue.TraceEntry] = other.asc.command_queue.recent_trace()
	assert_eq(trace[0].causal_parent_id, source.id)
	source.id = -1
	assert_eq(asc.command_queue.ingress.recent()[source_trace.size() - 1].id, receipt.causal_parent_id())


func test_late_ready_work_uses_unreserved_capacity_without_double_claim() -> void:
	var budget: GodotCommandFrameBudget = GodotCommandFrameBudget.new()
	var sparse: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
	sparse.enqueue_self_event(EVENT)
	assert_eq(budget.claim(sparse, 0), 1)
	var hot: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
	for _index: int in GameplayAbilityCommandQueue.FRAME_BUDGET:
		hot.enqueue_self_event(EVENT)
	assert_eq(budget.claim(hot, 0), GameplayAbilityCommandQueue.FRAME_BUDGET)
	assert_eq(budget.claim(hot, 0), 0)
	var delayed: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
	delayed.enqueue_self_event(EVENT, 0.0, 10.0)
	delayed.enqueue_self_event(EVENT)
	assert_eq(delayed.ready_count(), 0)
	delayed.delivery_policy = GameplayAbilityCommandQueue.DeliveryPolicy.READY_FIRST
	assert_eq(delayed.ready_count(), 1)
	assert_eq(budget.claim(delayed, 0), 1)


func test_causal_history_is_bounded_and_nested_spans_restore_the_parent() -> void:
	var ledger: GameplayIngressLedger = asc.command_queue.ingress
	var root: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.EVENT)
	for index: int in GameplayIngressLedger.CAPACITY + 20:
		var child: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.INPUT, index)
		assert_eq(child.parent_id, root.id)
		ledger.finish(child, true)
	ledger.finish(root, true)
	assert_eq(GameplayIngressLedger.active_id(), 0)
	var readings: Array[GameplayIngressLedger.Span] = ledger.recent()
	assert_eq(readings.size(), GameplayIngressLedger.CAPACITY)
	assert_eq(readings[readings.size() - 1].id, root.id)


## Sustained offered load exceeds the global cap. After the first registration
## frame, every demanding queue must receive service. Drain without admitting
## more work and prove every receipt settles.
func test_sustained_overload_rotates_service_and_drains_every_receipt() -> void:
	var budget: GodotCommandFrameBudget = GodotCommandFrameBudget.new()
	var entities: Array[ASCFixture] = []
	var receipts: Array[GameplayAbilityCommandQueue.Receipt] = []
	var admitted: int = 0
	var executed: int = 0
	for index: int in 7:
		var target: ASCFixture = Fixture.create("Saturated%d" % index)
		add_child_autofree(target.owner)
		target.asc.set_process(false)
		entities.append(target)
	for frame: int in 24:
		if frame < 16:
			for index: int in entities.size():
				var demand: int = 1 if index == 6 else 48
				for _request: int in demand:
					var receipt: GameplayAbilityCommandQueue.Receipt = entities[index].asc.command_queue.enqueue_self_event(EVENT)
					assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.QUEUED)
					receipts.append(receipt)
					admitted += 1
		var paid: int = 0
		var pending: int = 0
		for target: ASCFixture in entities:
			var queue: GameplayAbilityCommandQueue = target.asc.command_queue
			var waiting: int = queue.pending_count()
			var quota: int = budget.claim(queue, frame)
			var served: int = queue.flush(target.asc, quota)
			if frame > 0 and waiting > 0:
				assert_gt(served, 0, "every known demanding queue gets service")
			assert_eq(queue.pending_count(), waiting - served)
			assert_eq(budget.claim(queue, frame), 0)
			paid += served
			pending += queue.pending_count()
		assert_lte(paid, GodotCommandFrameBudget.GLOBAL_BUDGET)
		executed += paid
		assert_eq(executed + pending, admitted)
	assert_eq(executed, admitted)
	for receipt: GameplayAbilityCommandQueue.Receipt in receipts:
		assert_eq(receipt.status, GameplayAbilityCommandQueue.Status.SUCCEEDED)
		assert_gt(receipt.causal_id(), 0)


## Compare the wrapped ledger to an independent FIFO through several wraps,
## including the order of settlement when a child finishes before its parent.
func test_causal_history_ring_preserves_exact_fifo_and_detached_readings() -> void:
	var ledger: GameplayIngressLedger = GameplayIngressLedger.new()
	ledger.bind_owner(19)
	var expected: Array[int] = []
	for index: int in GameplayIngressLedger.CAPACITY * 4:
		var outer: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.EVENT, index)
		var inner: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.INPUT, index)
		assert_eq(inner.parent_id, outer.id)
		ledger.finish(inner, true)
		ledger.finish(outer, true)
		expected.append(inner.id)
		expected.append(outer.id)
		if expected.size() > GameplayIngressLedger.CAPACITY:
			expected.pop_front()
			expected.pop_front()
		if index % 64 == 0:
			_assert_ledger_order(ledger, expected)
	_assert_ledger_order(ledger, expected)
	assert_eq(GameplayIngressLedger.active_id(), 0)
	var detached: Array[GameplayIngressLedger.Span] = ledger.recent()
	detached[0].id = -1
	detached.clear()
	_assert_ledger_order(ledger, expected)


func _assert_ledger_order(ledger: GameplayIngressLedger, expected: Array[int]) -> void:
	var actual: Array[GameplayIngressLedger.Span] = ledger.recent()
	assert_eq(actual.size(), expected.size())
	for index: int in mini(actual.size(), expected.size()):
		assert_eq(actual[index].id, expected[index])
