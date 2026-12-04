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
