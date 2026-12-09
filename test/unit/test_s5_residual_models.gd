## Independent integer-clock and staged-write models across multiple entities.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Fixture = preload("res://test/fixtures/asc_fixture.gd")
const Factory = preload("res://test/fixtures/test_effect_factory.gd")
const Actor = preload("res://test/fixtures/probe_ability.gd")
const SEEDS: Array[int] = [190713, 51293, 20261208, 99173]
const ATTACK: StringName = &"attack"
const HEALTH: StringName = &"health"
const QUARTER: float = 0.25


class ClockModel extends RefCounted:
	var fixture: ASCFixture
	var active: ActiveGameplayEffect
	var remaining: int = 0
	var elapsed: int = 0
	var ticks: int = 0


func _fixture(label: String) -> ASCFixture:
	var fixture: ASCFixture = Fixture.create(label)
	add_child_autofree(fixture.owner)
	fixture.asc.set_process(false)
	return fixture


func _clock() -> ClockModel:
	var model: ClockModel = ClockModel.new()
	model.fixture = _fixture("S5Clock")
	model.fixture.set_base(ATTACK, 0.0)
	return model


func _clock_step(model: ClockModel, rng: RandomNumberGenerator) -> void:
	if model.remaining == 0:
		model.remaining = 12
		model.elapsed = 0
		var effect: GameplayEffect = Factory.periodic([Factory.add(ATTACK, 1.0)], 3.0, 0.5)
		model.active = model.fixture.asc.apply_gameplay_effect(effect)
		assert_not_null(model.active)
	elif rng.randi_range(0, 4) == 0:
		model.fixture.asc.effects.remove(model.active)
		model.remaining = 0
	else:
		var delta: int = rng.randi_range(0, 5)
		var spent: int = mini(delta, model.remaining)
		for _quarter: int in spent:
			model.elapsed += 1
			if model.elapsed % 2 == 0:
				model.ticks += 1
		model.remaining -= spent
		model.fixture.asc.scheduler.advance_time(float(delta) * QUARTER)


func test_scheduler_integer_clock_model_with_interleaved_entities() -> void:
	for seed: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed
		var clocks: Array[ClockModel] = [_clock(), _clock(), _clock()]
		for step: int in 128:
			_clock_step(clocks[rng.randi_range(0, 2)], rng)
			for model: ClockModel in clocks:
				assert_eq(model.fixture.base_of(ATTACK), float(model.ticks), "seed=%d step=%d" % [seed, step])
				assert_eq(model.fixture.asc.effects.active_count(), int(model.remaining > 0))
		for model: ClockModel in clocks:
			model.fixture.asc.cleanup()


class TaskModel extends RefCounted:
	var actual: AbilityTaskWaitDelay
	var remaining: int
	var expected: GameplayAbilityTask.State = GameplayAbilityTask.State.RUNNING


func test_task_deadlines_and_terminal_cancellation_against_integer_model() -> void:
	for seed: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed
		var fixture: ASCFixture = _fixture("S5Task")
		var handle: GameplayAbilityHandle = fixture.asc.give_ability_script(Actor)
		var ability: GameplayAbility = fixture.asc.get_ability_spec(handle).per_actor_instance
		var models: Array[TaskModel] = []
		for step: int in 128:
			match rng.randi_range(0, 2):
				0:
					var model: TaskModel = TaskModel.new()
					model.remaining = rng.randi_range(1, 8)
					model.actual = AbilityTaskWaitDelay.create(ability, float(model.remaining) * QUARTER)
					assert_not_null(fixture.asc.register_ability_task(model.actual))
					models.append(model)
				1:
					if not models.is_empty():
						var model: TaskModel = models[rng.randi_range(0, models.size() - 1)]
						model.actual.cancel(GameplayAbilityTask.CancelReason.MANUAL)
						if model.expected == GameplayAbilityTask.State.RUNNING:
							model.expected = GameplayAbilityTask.State.CANCELLED
				2:
					var delta: int = rng.randi_range(1, 4)
					fixture.asc.ability_runtime.advance_time(float(delta) * QUARTER)
					for model: TaskModel in models:
						if model.expected == GameplayAbilityTask.State.RUNNING:
							model.remaining -= delta
							if model.remaining <= 0:
								model.expected = GameplayAbilityTask.State.SUCCEEDED
			var running: int = 0
			for model: TaskModel in models:
				assert_eq(model.actual.state, model.expected, "seed=%d step=%d" % [seed, step])
				if model.expected == GameplayAbilityTask.State.RUNNING:
					running += 1
			assert_eq(fixture.asc.ability_runtime.tasks.active_count(), running)
		fixture.asc.cleanup()


## Fault at each row, in either order; an ABA write is not restored by value
## equality. Foreign storage must not be accepted as the original owner.
func test_staged_transaction_fault_matrix() -> void:
	for fault: int in range(6):
		for position: int in range(2):
			var fixture: ASCFixture = _fixture("S5Transaction")
			var foreign: ASCFixture = _fixture("S5Foreign")
			fixture.set_base(HEALTH, 80.0)
			fixture.set_base(ATTACK, 10.0)
			var runtime: GameplayAttributeRuntime = fixture.asc.attributes
			var writes: Array[AttributeBaseMutation] = [
				runtime.stage_base_write(HEALTH, 70.0),
				runtime.stage_base_write(ATTACK, 20.0),
			]
			var name: StringName = HEALTH if position == 0 else ATTACK
			var before: float = fixture.base_of(name)
			match fault:
				1:
					writes[position].committed_base_value = INF
				2:
					fixture.set_base(name, before + 1.0)
					fixture.set_base(name, before)
				3:
					writes[position] = foreign.asc.attributes.stage_base_write(name, 15.0)
				4:
					writes[position] = null
				5:
					writes[position] = writes[1 - position]
			assert_eq(GameplayAttributeWriteJournal.commit_batch(runtime, writes), fault == 0, "fault=%d row=%d" % [fault, position])
			assert_eq(fixture.base_of(HEALTH), 70.0 if fault == 0 else 80.0)
			assert_eq(fixture.base_of(ATTACK), 20.0 if fault == 0 else 10.0)

class ReplicationModel extends RefCounted:
	var fixture: ASCFixture
	var entity: GameplayNetEntityId
	var sequence: int = 0
	var health: float = 0.0


func test_multi_entity_replication_sequences_against_independent_model() -> void:
	for seed: int in SEEDS:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed
		var network: GameplayNetworkRuntime = GameplayNetworkRuntime.new()
		network.role = GameplayNetAuthority.Role.CLIENT
		network.peer = 2
		var models: Array[ReplicationModel] = []
		for index: int in 3:
			var model: ReplicationModel = ReplicationModel.new()
			model.fixture = _fixture("S5Replication")
			model.entity = GameplayNetEntityId.of(index + 1)
			model.health = model.fixture.base_of(HEALTH)
			assert_true(network.attach(model.fixture.asc, model.entity, 2))
			models.append(model)
		for step: int in 128:
			var model: ReplicationModel = models[rng.randi_range(0, 2)]
			var full: bool = model.sequence == 0 or rng.randi_range(0, 3) == 0
			var kind: GameplayNetMessage.Kind = GameplayNetMessage.Kind.STATE_SNAPSHOT if full else GameplayNetMessage.Kind.STATE_DELTA
			var message: GameplayNetMessage = GameplayNetMessage.of(kind, model.entity)
			message.sequence = model.sequence + 1
			message.baseline_sequence = 0 if full else model.sequence
			message.state = GameplayNetState.snapshot() if full else GameplayNetState.delta()
			var desired: float = float(rng.randi_range(10, 90))
			message.state.attributes[HEALTH] = desired
			message.state.current_attributes[HEALTH] = desired
			var stale: bool = model.sequence > 0 and rng.randi_range(0, 4) == 0
			if stale:
				message.sequence = model.sequence
			assert_eq(network.receive_from_peer(message, 1), not stale, "seed=%d step=%d" % [seed, step])
			if not stale:
				model.sequence = message.sequence
				model.health = desired
			for other: ReplicationModel in models:
				assert_eq(other.fixture.base_of(HEALTH), other.health)
		network.dispose()
