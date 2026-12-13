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
var _chain_delivery: GodotEffectChainDelivery = GodotEffectChainDelivery.new()
var _effect_commands: GodotEffectLifecycleCommands = GodotEffectLifecycleCommands.new()
var _ability_rules: GodotAbilityRules = GodotAbilityRules.new()
var _activation_publication: GodotAbilityActivationPublication = GodotAbilityActivationPublication.new()
var _wired: bool = false
var _disposed: bool = false
var _disposal_finished: bool = false
var _resetting: bool = false
var _retire_requested: bool = false
var _advancing: bool = false
var _epoch: int = 0
var _owner_identity: int = 0


func start(owner: AbilitySystemComponent) -> void:
	if _wired or _disposed or not is_instance_valid(owner):
		return
	_owner_identity = owner.get_instance_id()
	_wired = true
	command_queue.ingress.bind_owner(_owner_identity)
	_wire(owner)
	_command_target.bind(owner)
	if actor_info.owner == null:
		actor_info.initialize(owner.get_parent(), owner.get_parent())
	attributes.set_attribute_sets(owner.attribute_sets, not owner.share_attributes)
	if not _disposed:
		debug_channel.watch(owner)


func _wire(owner: AbilitySystemComponent) -> void:
	attributes.owner_node = owner
	attributes.compatibility_profile = owner.compatibility_profile

	effects.attributes = attributes
	effects.tags = tags
	effects.live_magnitudes.owner_asc = owner
	effects.live_magnitudes.attributes = attributes
	effects.handles.bind_owner(_owner_identity)
	effects.handles.tags = tags
	_effect_commands.bind(effects)
	_effect_commands.ingress = command_queue.ingress
	var operations: GodotEffectOperations = GodotEffectOperations.new()
	operations.owner_asc = owner
	operations.attributes = attributes
	operations.refusal_log = effects.refusal_log
	operations.cue_params = effects.cue_params
	operations.live_magnitudes = effects.live_magnitudes
	operations.bind_inhibition(effects.inhibition)
	operations.components = effects.components
	operations.chain = effects.chain
	effects.operations = operations
	effects.inhibition.operations = operations
	effects.inhibition.membership = effects.membership
	effects.inhibition.tags = tags
	effects.inhibition.attributes = attributes
	effects.inhibition.live_magnitudes = effects.live_magnitudes
	effects.inhibition.commands = _effect_commands
	effects.stacking.membership = effects.membership
	effects.stacking.attributes = attributes
	effects.stacking.live_magnitudes = effects.live_magnitudes
	effects.stacking.refusal_log = effects.refusal_log
	effects.stacking.chain = effects.chain
	effects.stacking.operations = effects.operations
	effects.stacking.commands = _effect_commands
	_chain_delivery.bind(owner)
	effects.chain.delivery = _chain_delivery
	effects.cue_params.owner_asc = owner
	effects.cue_params.attributes = attributes
	effects.cue_params.tags = tags

	scheduler.membership = effects.membership
	scheduler.commands = _effect_commands

	ability_runtime.grants.bind_owner(_owner_identity)
	ability_runtime.ingress = command_queue.ingress
	ability_runtime.lifecycle.ingress = command_queue.ingress
	ability_runtime.tasks.ingress = command_queue.ingress
	events.ingress = command_queue.ingress
	ability_runtime.tags = tags
	ability_runtime.active_effect_membership = effects.membership
	_ability_rules.bind(owner)
	var instances: AbilityInstancingRuntime = AbilityInstancingRuntime.new()
	instances.owner_asc = owner
	instances.registry = ability_runtime.grants
	instances.retirement_ready.connect(owner.remove_ability_handle)
	ability_runtime.instancing = instances
	ability_runtime.tasks.ownership = instances
	ability_runtime.tag_semantics.rules = _ability_rules
	ability_runtime.tag_semantics.effects = effects.membership
	ability_runtime.tag_semantics.registry = ability_runtime.grants
	ability_runtime.gate.rules = _ability_rules
	ability_runtime.gate.tags = tags
	ability_runtime.gate.queries = ability_runtime.queries
	ability_runtime.gate.tag_semantics = ability_runtime.tag_semantics
	_activation_publication.bind(owner)
	ability_runtime.lifecycle.publication = _activation_publication
	ability_runtime.lifecycle.registry = ability_runtime.grants
	ability_runtime.lifecycle.gate = ability_runtime.gate
	ability_runtime.lifecycle.instancing = ability_runtime.instancing
	ability_runtime.policies.registry = ability_runtime.grants
	ability_runtime.policies.lifecycle = ability_runtime.lifecycle
	ability_runtime.policies.gate = ability_runtime.gate
	ability_runtime.policies.tags = tags
	ability_runtime.policies.tag_semantics = ability_runtime.tag_semantics
	ability_runtime.policies.bind_to(owner)
	ability_runtime.queries.registry = ability_runtime.grants

	_event_delivery.bind(owner)
	events.delivery = _event_delivery


func advance_time(delta: float, frame: int = -1) -> void:
	if not _can_advance(_epoch) or _advancing:
		return
	_advancing = true
	var epoch: int = _epoch
	command_queue.advance_time(delta)
	var budget: int = GameplayAbilityCommandQueue.FRAME_BUDGET
	if command_queue.pending_count() > 0:
		if frame >= 0:
			budget = GodotCommandFrameBudget.take(command_queue, frame)
		if budget > 0:
			command_queue.flush_to(_command_target, budget)
	if _can_advance(epoch):
		scheduler.advance_time(delta, frame)
	if _can_advance(epoch):
		ability_runtime.advance_time(delta)
	_advancing = false


## An earlier frame cannot continue into a newly reset entity generation.
func _can_advance(epoch: int) -> bool:
	return accepts_gameplay() and epoch == _epoch


## Admission differs from removal publication: teardown must still announce
## its existing receipts while refusing new work.
func accepts_gameplay() -> bool:
	return _wired and not _disposed and not _retire_requested and not _resetting


func is_disposed() -> bool:
	return _disposed or _retire_requested


## Reusable reset. A terminal request during a removal callback is completed
## only after the reset has finished walking the still-connected graph.
func cleanup(owner: AbilitySystemComponent) -> void:
	if _disposed or _resetting or not _matches_owner(owner):
		return
	_resetting = true
	_epoch += 1
	_reset()
	_resetting = false
	if _retire_requested:
		dispose(owner)
	else:
		scheduler.end_reset()


func _reset() -> void:
	scheduler.begin_reset()
	command_queue.cancel_pending()
	ability_runtime.abort_all(GameplayAbilityTask.CancelReason.ASC_CLEANUP)
	effects.cleanup()
	scheduler.reset_diagnostics()
	ability_runtime.clear()
	tags.clear_all()
	attributes.clear_contributions()
	command_queue.cancel_pending()


func dispose(owner: AbilitySystemComponent) -> void:
	if _disposed or not _matches_owner(owner):
		return

	if _resetting:
		_retire_requested = true
		command_queue.close()
		return
	_disposed = true
	_epoch += 1
	_retire_requested = false
	command_queue.close()
	_reset()
	# Untracked cosmetic playback also belongs to the retiring entity.
	owner.remove_all_gameplay_cues()
	debug_channel.stop()

	scheduler.dispose()

	_event_delivery.bind(null)
	events.delivery = null

	ability_runtime.dispose()
	ability_runtime.tasks.ownership = null
	_ability_rules.bind(null)
	_activation_publication.bind(null)
	effects.dispose()
	_chain_delivery.bind(null)
	_effect_commands.bind(null)

	attributes.owner_node = null
	attributes.compatibility_profile = null
	actor_info.clear()
	_command_target.bind(null)
	if owner.network != null:
		owner.network.detach(owner)
	_disposal_finished = true


## Unstarted graphs can still be disposed by their constructing ASC. Once
## wired, no other entity may reset or tear down this graph.
func _matches_owner(owner: AbilitySystemComponent) -> bool:
	return is_instance_valid(owner) and (_owner_identity == 0 or owner.get_instance_id() == _owner_identity)


## Explicit turn advancement shares the same composition admission boundary.
func advance_turn(turns: int = 1) -> void:
	if accepts_gameplay():
		scheduler.advance_turn(turns)


## Release callbacks remain legal during teardown, but not once it finishes.
func has_finished_disposal() -> bool:
	return _disposal_finished
