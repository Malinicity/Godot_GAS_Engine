## Godot entity composition root: constructs, wires and retires one runtime graph.
## The ASC remains the scene-facing adapter, not the owner of collaborator wiring.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEntityComposition extends RefCounted

var attributes: GameplayAttributeRuntime = GameplayAttributeRuntime.new()
var tags: GameplayTagRuntime = GameplayTagRuntime.new()
var effects: GameplayEffectRuntime = GameplayEffectRuntime.new()
var scheduler: GameplayEffectScheduler = GameplayEffectScheduler.new()
var ability_runtime: AbilityRuntime = AbilityRuntime.new()
var command_queue: GameplayAbilityCommandQueue = GameplayAbilityCommandQueue.new()
var events: GameplayEventRuntime = GameplayEventRuntime.new()

## Who these abilities belong to, and who they happen to.
var actor_info: GameplayAbilityActorInfo = GameplayAbilityActorInfo.new()

var debug_channel: GasDebugChannel = GasDebugChannel.new()
var _command_target: GodotAbilityCommandTarget = GodotAbilityCommandTarget.new()
var _event_delivery: GodotGameplayEventDelivery = GodotGameplayEventDelivery.new()
var _wired: bool = false
var _disposed: bool = false
var _resetting: bool = false
var _retire_requested: bool = false


func start(owner: AbilitySystemComponent) -> void:
	if _wired or _disposed:
		return
	_wired = true
	_wire(owner)
	_command_target.bind(owner)
	if actor_info.owner == null:
		actor_info.initialize(owner.get_parent(), owner.get_parent())
	attributes.set_attribute_sets(owner.attribute_sets, not owner.share_attributes)
	if not _disposed:
		debug_channel.watch(owner)


func _wire(owner: AbilitySystemComponent) -> void:
	attributes.owner_node = owner

	effects.owner_asc = owner
	effects.attributes = attributes
	effects.tags = tags
	effects.live_magnitudes.owner_asc = owner
	effects.live_magnitudes.effects = effects
	effects.handles.owner_asc = owner
	effects.handles.runtime = effects
	effects.inhibition.effects = effects
	effects.stacking.effects = effects
	effects.chain.effects = effects
	effects.cue_params.effects = effects

	scheduler.effects = effects

	ability_runtime.owner_asc = owner
	ability_runtime.tags = tags
	ability_runtime.tasks.owner_asc = owner
	ability_runtime.instancing.owner_asc = owner
	ability_runtime.instancing.ability_runtime = ability_runtime
	ability_runtime.tag_semantics.owner_asc = owner
	ability_runtime.tag_semantics.ability_runtime = ability_runtime
	ability_runtime.policies.ability_runtime = ability_runtime
	ability_runtime.policies.bind_to(owner)
	ability_runtime.lifecycle.ability_runtime = ability_runtime
	ability_runtime.cooldowns.ability_runtime = ability_runtime
	ability_runtime.queries.ability_runtime = ability_runtime

	_event_delivery.bind(owner)
	events.delivery = _event_delivery


func advance_time(delta: float) -> void:
	if not _wired or _disposed or _retire_requested:
		return
	command_queue.advance_time(delta)
	command_queue.flush_to(_command_target)
	if _disposed:
		return
	scheduler.advance_time(delta)
	if not _disposed:
		ability_runtime.advance_time(delta)


func is_disposed() -> bool:
	return _disposed or _retire_requested


## Reusable reset. A terminal request during a removal callback is completed
## only after the reset has finished walking the still-connected graph.
func cleanup(owner: AbilitySystemComponent) -> void:
	if _disposed or _resetting:
		return
	_resetting = true
	_reset()
	_resetting = false
	if _retire_requested:
		dispose(owner)


func _reset() -> void:
	command_queue.cancel_pending()
	ability_runtime.abort_all(GameplayAbilityTask.CancelReason.ASC_CLEANUP)
	effects.cleanup()
	ability_runtime.clear()
	tags.clear_all()
	attributes.clear_contributions()
	command_queue.cancel_pending()


func dispose(owner: AbilitySystemComponent) -> void:
	if _disposed:
		return

	if _resetting:
		_retire_requested = true
		command_queue.close()
		return
	_disposed = true
	_retire_requested = false
	command_queue.close()
	_reset()
	debug_channel.stop()

	scheduler.effects = null

	_event_delivery.bind(null)
	events.delivery = null

	ability_runtime.dispose()
	effects.dispose()

	attributes.owner_node = null
	actor_info.clear()
	_command_target.bind(null)
	if owner.network != null:
		owner.network.detach(owner)
