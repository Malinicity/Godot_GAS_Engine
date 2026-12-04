## Contract substitution and teardown without a scene-facing ASC.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const Factory = preload("res://test/fixtures/test_effect_factory.gd")


class RecordingCommands extends GameplayEffectLifecyclePort:
	var membership: GameplayEffectActiveRegistry = null
	var expired: Array[ActiveGameplayEffect] = []

	func expire(active: ActiveGameplayEffect) -> void:
		expired.append(active)
		membership.erase(active)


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

	func publish_purged_effect(active: ActiveGameplayEffect) -> void:
		removed.append(active)
		receipt_counts.append(active.granted_tags.size())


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

	func write_attribute(
		_name: StringName, has_base: bool, next_base: float, has_current: bool, next_current: float
	) -> void:
		writes += 1
		if has_base:
			base = next_base
		if has_current:
			current = next_current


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
