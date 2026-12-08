## Contract substitution and teardown without a scene-facing ASC.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Factory = preload("res://test/fixtures/test_effect_factory.gd")

class RecordingCommands extends GameplayEffectLifecyclePort:
	var membership: GameplayEffectActiveRegistry = null
	var expired: Array[ActiveGameplayEffect] = []

	func expire(handle: GameplayEffectHandle) -> void:
		for active: ActiveGameplayEffect in membership.snapshot():
			if active.handle != null and active.handle.same_as(handle):
				expired.append(active)
				membership.erase(active)
				return

func test_scheduler_expires_through_injected_command_port() -> void:
	var membership: GameplayEffectActiveRegistry = GameplayEffectActiveRegistry.new()
	var commands: RecordingCommands = RecordingCommands.new()
	commands.membership = membership
	var scheduler: GameplayEffectScheduler = GameplayEffectScheduler.new()
	scheduler.membership = membership
	scheduler.commands = commands
	var definition: GameplayEffect = Factory.duration([], 2.0)
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(definition)
	var active: ActiveGameplayEffect = ActiveGameplayEffect.new(spec, 1)
	active.time_remaining = 2.0
	active.handle = GameplayEffectHandle.new()
	active.handle.owner_instance_id = 1
	active.handle.id = 1
	membership.append(active)
	scheduler.advance_time(1.0)
	assert_eq(active.time_remaining, 1.0)
	assert_true(membership.contains(active))
	scheduler.advance_time(1.0)
	assert_eq(commands.expired.size(), 1)
	assert_false(membership.contains(active))
	scheduler.dispose()
	scheduler.advance_time(1.0)
	scheduler.advance_turn()
	assert_null(scheduler.commands)

func test_lifecycle_adapter_does_not_retain_runtime() -> void:
	var runtime: GameplayEffectRuntime = GameplayEffectRuntime.new()
	var watched: WeakRef = weakref(runtime)
	var commands: GodotEffectLifecycleCommands = GodotEffectLifecycleCommands.new()
	commands.bind(runtime)
	runtime = null
	assert_true(watched.get_ref() == null)
	commands.tick(null)
	commands.expire(null)
	commands.remove_effect(null)

func test_effect_identity_registry_never_accepts_foreign_or_replaced_rows() -> void:
	var registry: GameplayEffectHandleRegistry = GameplayEffectHandleRegistry.new()
	registry.bind_owner(17)
	var active: ActiveGameplayEffect = ActiveGameplayEffect.new()
	active.handle = registry.new_handle()
	registry.register(active)
	var foreign: ActiveGameplayEffect = ActiveGameplayEffect.new()
	foreign.handle = GameplayEffectHandle.new()
	foreign.handle.owner_instance_id = 18
	foreign.handle.id = active.handle.id
	registry.register(foreign)
	registry.forget(foreign)
	assert_null(registry.resolve(foreign.handle))
	var replacement: ActiveGameplayEffect = ActiveGameplayEffect.new()
	replacement.handle = active.handle
	registry.register(replacement)
	registry.forget(replacement)
	assert_same(registry.resolve(active.handle), active)
	registry.close()
	assert_null(registry.resolve(active.handle))
	assert_false(registry.new_handle().is_valid())


func test_identity_sequence_does_not_rebind_recycle_or_reopen() -> void:
	var ids: GameplayEntityIdentitySequence = GameplayEntityIdentitySequence.new()
	assert_eq(ids.issue(), 0)
	ids.bind_owner(41)
	var first: int = ids.issue()
	assert_eq(first, 1)
	ids.bind_owner(42)
	assert_true(ids.owns(41, first))
	assert_false(ids.owns(42, first))
	assert_eq(ids.issue(), first + 1)
	ids.close()
	ids.bind_owner(41)
	assert_eq(ids.issue(), 0)
	assert_false(ids.owns(41, first))


class RecordingPurge extends GameplayPurgePublicationPort:
	var removed: Array[ActiveGameplayEffect] = []
	var receipt_counts: Array[int] = []

	func publish_purged_effect(row: GameplayEffectIndexedRow) -> void:
		var active: ActiveGameplayEffect = row as ActiveGameplayEffect
		if active != null:
			removed.append(active)
			receipt_counts.append(row.granted_tags.size())


func test_purge_rollback_and_commit_do_not_require_effect_coordinator() -> void:
	var membership: GameplayEffectActiveRegistry = GameplayEffectActiveRegistry.new()
	var handles: GameplayEffectHandleRegistry = GameplayEffectHandleRegistry.new()
	handles.bind_owner(25)
	var tags: GameplayTagRuntime = GameplayTagRuntime.new()
	var attributes: GameplayAttributeRuntime = GameplayAttributeRuntime.new()
	var definition: GameplayEffect = Factory.infinite([])
	var active: ActiveGameplayEffect = ActiveGameplayEffect.new(GameplayEffectSpec.new(definition), 1)
	active.handle = handles.new_handle()
	active.granted_tags = [&"State.PurgeProbe"]
	active.state_attached = false
	membership.append(active)
	handles.register(active)
	var query: GameplayEffectQuery = GameplayEffectQuery.new()
	query.effect_definition = definition
	var publication: RecordingPurge = RecordingPurge.new()
	var rolled: GameplayEffectPurgeTransaction = GameplayEffectPurgeTransaction.begin(membership, handles, tags, attributes, query)
	assert_false(membership.contains(active))
	assert_null(handles.resolve(active.handle))
	rolled.rollback()
	rolled.commit(publication)
	assert_true(membership.contains(active))
	assert_same(handles.resolve(active.handle), active)
	assert_true(publication.removed.is_empty())
	var committed: GameplayEffectPurgeTransaction = GameplayEffectPurgeTransaction.begin(membership, handles, tags, attributes, query)
	committed.commit(publication)
	committed.rollback()
	assert_eq(publication.receipt_counts, [1] as Array[int])
	assert_eq(publication.removed.size(), 1)
	assert_true(active.granted_tags.is_empty())
	assert_false(membership.contains(active))
	assert_null(handles.resolve(active.handle))


class MemoryReplication extends GameplayReplicationEntityPort:
	var held: Dictionary[StringName, int] = {}
	var base: float = 0.0
	var current: float = 0.0
	var writes: int = 0

	func is_available() -> bool:
		return true

	func tag_names() -> Array[StringName]:
		return held.keys()

	func tag_count(tag: StringName) -> int:
		return held.get(tag, 0)

	func add_tag(tag: StringName) -> void:
		held[tag] = tag_count(tag) + 1

	func remove_tag(tag: StringName) -> void:
		var remaining: int = tag_count(tag) - 1
		if remaining <= 0:
			held.erase(tag)
		else:
			held[tag] = remaining

	func accepts_attribute(_name: StringName) -> bool:
		return true

	func write_attribute(
		_name: StringName, has_base: bool, next_base: float, has_current: bool, next_current: float
	) -> bool:
		writes += 1
		if has_base:
			base = next_base
		if has_current:
			current = next_current
		return true

	func apply_atomic(state: GameplayNetState, names: Array[StringName], desired: Dictionary[StringName, int]) -> bool:
		if names.size() > 1:
			return false
		for name: StringName in names:
			write_attribute(name, state.attributes.has(name), state.attributes[name] if state.attributes.has(name) else 0.0, state.current_attributes.has(name), state.current_attributes[name] if state.current_attributes.has(name) else 0.0)
		for tag: StringName in desired:
			if desired[tag] == 0:
				held.erase(tag)
			else:
				held[tag] = desired[tag]
		return true


func test_replication_writes_combined_attribute_and_replaces_snapshot_tags_without_scene() -> void:
	var target: MemoryReplication = MemoryReplication.new()
	target.add_tag(&"State.Old")
	var state: GameplayNetState = GameplayNetState.snapshot()
	state.attributes[&"Mana"] = 12.0
	state.current_attributes[&"Mana"] = 19.0
	state.tags[&"State.New"] = 2
	assert_true(GameplayNetReplication.apply_to(state, target))
	assert_eq(target.writes, 1)
	assert_eq(target.base, 12.0)
	assert_eq(target.current, 19.0)
	assert_eq(target.tag_count(&"State.Old"), 0)
	assert_eq(target.tag_count(&"State.New"), 2)


class MemoryPrediction extends GameplayPredictionReversalPort:
	var balance: float = 10.0

	func is_available() -> bool:
		return true

	func reverse_delta(_name: StringName, delta: float) -> bool:
		balance -= delta
		return true


func test_prediction_can_reverse_against_a_substituted_target() -> void:
	var target: MemoryPrediction = MemoryPrediction.new()
	var change: GameplayPredictionOperation = GameplayPredictionOperation.attribute_delta(null, &"Mana", -3.0)
	assert_true(change.reverse_with(target))
	assert_eq(target.balance, 13.0)
	change.accepted = true
	assert_false(change.reverse_with(target))
	assert_eq(target.balance, 13.0)


func test_unbound_effect_operations_refuse_application_without_mutation() -> void:
	var runtime: GameplayEffectRuntime = GameplayEffectRuntime.new()
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(Factory.infinite([]))
	var outcome: GameplayEffectApplicationResult = runtime.apply(spec)
	assert_false(outcome.is_ok())
	assert_eq(runtime.active_count(), 0)
	assert_false(runtime.operations.is_available())


class MemoryCaptureRead extends GameplayEvaluationReadPort:
	var number: float = 0.0

	func is_available() -> bool:
		return true

	func read_attribute(
		_reference: GameplayAttributeRef, _reading: GameplayAttributeCaptureDefinition.Value
	) -> AttributeCaptureResult:
		var result: AttributeCaptureResult = AttributeCaptureResult.new()
		result.value = number
		return result


func test_snapshot_copy_and_live_magnitude_use_injected_readers() -> void:
	var reader: MemoryCaptureRead = MemoryCaptureRead.new()
	reader.number = 12.0
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(Factory.infinite([]))
	var frozen: GameplayAttributeCaptureDefinition = GameplayAttributeCaptureDefinition.new()
	frozen.attribute_name = &"Mana"
	var live: GameplayAttributeCaptureDefinition = GameplayAttributeCaptureDefinition.new()
	live.attribute_name = frozen.attribute_name
	live.policy = GameplayAttributeCaptureDefinition.Policy.LIVE
	assert_true(spec.register_capture(frozen))
	assert_true(spec.register_capture(live))
	assert_true(spec.capture_source_from(reader))
	var copy: GameplayEffectSpec = spec.create_application_copy()
	assert_not_null(copy)
	if copy == null:
		return
	reader.number = 31.0
	var context: GameplayMagnitudeContext = GameplayMagnitudeContext.new()
	context.spec = copy
	context.source_reader = reader
	assert_eq(context.captured(frozen).value, 12.0)
	assert_eq(context.captured(live).value, 31.0)
	var magnitude: GameplayAttributeBasedMagnitude = GameplayAttributeBasedMagnitude.new()
	magnitude.capture = live
	assert_eq(magnitude.resolve(context).value, 31.0)
	context.source_reader = null
	assert_eq(context.captured(live).status, AttributeCaptureResult.Status.SOURCE_MISSING)
	assert_eq(context.captured(frozen).value, 12.0)


class MemoryEvaluation extends GameplayEffectEvaluationPort:
	var calls: int = 0

	func execute(_spec: GameplayEffectSpec) -> GameplayExecutionOutput:
		calls += 1
		return GameplayExecutionOutput.new()


func test_effect_evaluation_accepts_a_substitute_environment() -> void:
	var environment: MemoryEvaluation = MemoryEvaluation.new()
	var request: GameplayEffectEvaluator.Request = GameplayEffectEvaluator.Request.new()
	request.spec = GameplayEffectSpec.new(Factory.infinite([]))
	request.attributes = GameplayAttributeRuntime.new()
	request.environment = environment
	var result: GameplayEffectEvaluationResult = GameplayEffectEvaluator.evaluate(request)
	assert_true(result.is_ok())
	assert_eq(environment.calls, 1)
	assert_same(request.environment, environment)


class MemoryExchange extends GameplayNetExchangePort:
	var sent: Array[GameplayNetMessage] = []
	var current: GameplayNetState = GameplayNetState.snapshot()
	var replica: MemoryReplication = MemoryReplication.new()
	var authority: bool = true

	func is_authority() -> bool:
		return authority

	func requires_ack() -> bool:
		return true

	func snapshot_for(_id: GameplayNetEntityId, _peer: int) -> GameplayNetState:
		return current.copied()

	func resolve_entity(_id: GameplayNetEntityId) -> GameplayReplicationEntityPort:
		return replica

	func publish(message: GameplayNetMessage) -> bool:
		sent.append(message)
		return true


func test_state_exchange_requires_ack_before_using_delta_baseline() -> void:
	var exchange: MemoryExchange = MemoryExchange.new()
	var state: GameplayNetStateRuntime = GameplayNetStateRuntime.new()
	state.exchange = exchange
	var entity: GameplayNetEntityId = GameplayNetEntityId.of(17)
	exchange.current.attributes[&"Mana"] = 10.0
	var first: GameplayNetMessage = state.snapshot_for(entity, 2)
	assert_not_null(first)
	exchange.current.attributes[&"Mana"] = 20.0
	assert_null(state.delta_for(entity, 2), "coalesce while the first reading awaits ACK")
	assert_false(state.acknowledge(first, 3), "an unrelated peer cannot promote it")
	assert_true(state.acknowledge(first, 2), "the late ACK remains valid")
	exchange.current.attributes[&"Mana"] = 30.0
	var delta: GameplayNetMessage = state.delta_for(entity, 2)
	assert_eq(delta.kind, GameplayNetMessage.Kind.STATE_DELTA)
	assert_eq(delta.baseline_sequence, first.sequence)
	assert_eq(delta.state.attributes[&"Mana"], 30.0)


func test_batch_exchange_keeps_recipients_separate_without_network_runtime() -> void:
	var exchange: MemoryExchange = MemoryExchange.new()
	var batch: GameplayNetBatchRuntime = GameplayNetBatchRuntime.new()
	batch.exchange = exchange
	batch.begin(false)
	for peer: int in [2, 3]:
		var member: GameplayNetMessage = GameplayNetMessage.of(
			GameplayNetMessage.Kind.STATE_SNAPSHOT, GameplayNetEntityId.of(17)
		)
		member.to_peer = peer
		member.state = GameplayNetState.snapshot()
		assert_true(batch.gather(member))
	assert_true(batch.finish())
	assert_eq(exchange.sent.size(), 2)
	for wrapper: GameplayNetMessage in exchange.sent:
		assert_eq(wrapper.batch.messages.size(), 1)
		assert_eq(wrapper.to_peer, wrapper.batch.messages[0].to_peer)


func test_prediction_journal_rejects_through_injected_target() -> void:
	var journal: GameplayPredictionJournal = GameplayPredictionJournal.new()
	var target: MemoryPrediction = MemoryPrediction.new()
	var key: GameplayPredictionKey = journal.next_key(2)
	journal.record(GameplayPredictionOperation.attribute_delta(key, &"Mana", -3.0))
	assert_eq(journal.reject_with(key, target), 1)
	assert_eq(target.balance, 13.0)
	assert_true(journal.is_empty())
	assert_eq(journal.reject_with(key, target), 0)


func test_capture_without_source_keeps_typed_empty_tags() -> void:
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(Factory.infinite([]))
	assert_true(spec.prepare_captures(null))
	assert_true(spec.source_tags_snapshot.is_empty())
	assert_true(spec.source_tags_snapshot.is_typed())
	assert_eq(spec.source_tags_snapshot.get_typed_builtin(), TYPE_STRING_NAME)


func test_scalar_registration_rejects_conflicts_and_clears_routing() -> void:
	var ledger: GameplayNetRegistrationLedger = GameplayNetRegistrationLedger.new()
	assert_true(ledger.register_entity(9, 71, 2, 1))
	assert_true(ledger.register_entity(9, 71, 2, -1))
	assert_false(ledger.register_entity(9, 72, 2, 1))
	assert_false(ledger.register_entity(10, 71, 2, 1))
	assert_false(ledger.register_entity(9, 71, 3, 1))
	assert_true(ledger.set_owner(9, 3))
	assert_eq(ledger.owner_of(9), 3)
	assert_eq(ledger.mode_for(9, 0), 1)
	ledger.forget_entity(9)
	assert_eq(ledger.entity_of(71), 0)
	assert_eq(ledger.mode_for(9, 0), 0)
	assert_true(ledger.register_entity(9, 72, 4, -1))
	assert_true(ledger.claim_definition(5, "first"))
	assert_false(ledger.claim_definition(5, "second"))
	assert_eq(ledger.path_for(5), "first")
	ledger.clear()
	assert_eq(ledger.entity_of(72), 0)
	assert_true(ledger.claim_definition(5, "second"))


class ComponentProbe extends GameplayEffectComponentTargetPort:
	var cancellations: int = 0

	func is_available() -> bool:
		return true

	func cancel_matching(_query: GameplayTagQuery) -> void:
		cancellations += 1


func test_component_can_cancel_using_substituted_target() -> void:
	var target: ComponentProbe = ComponentProbe.new()
	var context: GameplayEffectComponentRuntimeContext = GameplayEffectComponentRuntimeContext.new()
	context.target_port = target
	var component: GameplayEffectCancelAbilityTagsComponent = GameplayEffectCancelAbilityTagsComponent.new()
	component.on_effect_applied(context)
	assert_eq(target.cancellations, 1)


class CommandProbe extends GameplayNetCommandPort:
	var authority: bool = true
	var sent: Array[GameplayNetMessage] = []
	var target: GameplayNetActorPort = GameplayNetActorPort.new()

	func is_authority() -> bool:
		return authority

	func register_definition(_definition: Resource) -> GameplayNetDefinitionId:
		return GameplayNetDefinitionId.from_wire(41)

	func actor_for(_id: GameplayNetEntityId) -> GameplayNetActorPort:
		return target

	func publish(message: GameplayNetMessage) -> bool:
		sent.append(message)
		return true


func test_activation_authoring_uses_substituted_command_exchange() -> void:
	var command: CommandProbe = CommandProbe.new()
	var activation: GameplayNetActivationRuntime = GameplayNetActivationRuntime.new()
	activation.exchange = command
	var entity: GameplayNetEntityId = GameplayNetEntityId.of(9)
	var definition: Resource = Resource.new()
	assert_true(activation.grant(entity, definition))
	assert_eq(command.sent.size(), 1)
	assert_eq(command.sent[0].kind, GameplayNetMessage.Kind.GRANT)
	command.authority = false
	assert_false(activation.revoke(entity, definition))
	assert_eq(command.sent.size(), 1)
