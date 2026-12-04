## The five things a client may ask the authority for, and what the authority
## does with each.
##
## An activation request was the only one for a long time, and it lives on the
## runtime with the rest of the conversation. F6.6.3 added five more - an aim, a
## yes, a no, an event and an input - and they are one subject: each is a client
## asking the authority to do something on its behalf, so each is a place a
## client could ask for something it is not entitled to, and each needs the same
## three questions asked of it before anything happens.
##
## Composed into GameplayNetworkRuntime the way GameplayEffectStackingRuntime is
## composed into the effect runtime. The runtime is still the one door to a
## network: what left it is a layer, not a second door.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetRequestRuntime extends RefCounted

## The runtime owns this collaborator, never the other way around.
## Valid while the owning runtime is alive; does not extend its lifetime.
var _net_ref: WeakRef = null

var net: GameplayNetworkRuntime:
	get:
		if _net_ref == null:
			return null
		var candidate: Variant = _net_ref.get_ref()
		if candidate is GameplayNetworkRuntime:
			var resolved: GameplayNetworkRuntime = candidate
			return resolved
		return null
	set(value):
		_net_ref = weakref(value) if value != null else null


## What this machine aimed at, on its way to be checked.
##
## The aim travels as identities and places, and the run it belongs to travels
## with it: an aim with no activation is an aim the authority cannot match to
## anything waiting for one.
func target_data(
	id: GameplayNetEntityId,
	data: GameplayAbilityTargetData,
	activation: GameplayNetActivationId = null,
	key: GameplayPredictionKey = null
) -> GameplayNetMessage:
	if data == null:
		return null
	var message: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.TARGET_DATA, id
	)
	message.activation = activation
	message.prediction_key = key
	message.aim = GameplayTargetDataTranslator.to_aim(data, net.registry)
	net.publish(message)
	return message


## The generic yes and no, on their way to whoever is waiting on them.
func generic_confirm(id: GameplayNetEntityId) -> GameplayNetMessage:
	return _bare(GameplayNetMessage.Kind.GENERIC_CONFIRM, id)


func generic_cancel(id: GameplayNetEntityId) -> GameplayNetMessage:
	return _bare(GameplayNetMessage.Kind.GENERIC_CANCEL, id)


## An event, in the one shape events already cross a wire in.
##
## Never a second shape: an event has one description on a wire, and a
## networking layer that rebuilt one would be two descriptions of an event with
## nothing keeping them in step.
func gameplay_event(
	id: GameplayNetEntityId, event: GameplayEventData
) -> GameplayNetMessage:
	var said: GameplayEventWire = GameplayEventTranslator.to_wire(event, net.registry)
	if said == null:
		return null
	var message: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.GAMEPLAY_EVENT, id
	)
	message.event = said
	net.publish(message)
	return message


## An input, for the abilities whose policy says the input crosses rather than
## the activation it would cause.
##
## By definition rather than by handle: a handle is a number one machine made
## up, and an authority resolving a request by it is resolving it by something
## it never agreed to.
func input(
	id: GameplayNetEntityId, definition: Resource, input_id: int, pressed: bool
) -> GameplayNetMessage:
	var named: GameplayNetDefinitionId = net.registry.register_definition(definition)
	if not named.is_valid():
		return null
	var message: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.INPUT_PRESSED if pressed
		else GameplayNetMessage.Kind.INPUT_RELEASED,
		id
	)
	message.definition = named
	message.input_id = input_id
	net.publish(message)
	return message


## Pressing and letting go of an ability whose input crosses directly.
##
## Two doors rather than one with a flag, because they are reached from
## different places: the press is what `start` sends instead of a request,
## and the release has no activation-shaped opposite to be sent by.
##
## Both name the slot this machine's own grant was bound to. Never a handle:
## the authority resolves the input against the grant it made, and a handle
## is a number the client invented.
func press(
	asc: AbilitySystemComponent, id: GameplayNetEntityId, definition: Resource
) -> GameplayNetMessage:
	return input(id, definition, _slot_for(asc, definition), true)


## Answers whether anything was sent. Nothing is, for an ability that does
## not replicate its input, because there is no release for it to have.
func release(asc: AbilitySystemComponent, definition: Resource) -> bool:
	if net.is_authority() or not GameplayNetAbilityPolicy.replicates_input_directly(
		definition
	):
		return false
	var id: GameplayNetEntityId = net.registry.entity_for(asc)
	if not id.is_valid():
		return false
	return input(id, definition, _slot_for(asc, definition), false) != null


static func _slot_for(asc: AbilitySystemComponent, definition: Resource) -> int:
	var spec: GameplayAbilitySpec = asc.ability_runtime.queries.spec_for_scene(
		definition as PackedScene
	)
	return spec.input_id if spec != null else GameplayNetMessage.NO_INPUT


func _bare(
	kind: GameplayNetMessage.Kind, id: GameplayNetEntityId
) -> GameplayNetMessage:
	var message: GameplayNetMessage = GameplayNetMessage.of(kind, id)
	net.publish(message)
	return message
## An aim a client made, checked before anything is done with it.
##
## In the order a machine can answer them: a claim that does not read as an
## aim at all, one naming somebody who is not here, one naming a run nobody
## claimed a provider for - AUD-09, and never "whichever is waiting" once two
## could be - and one no provider of the kind that is waiting could have
## produced. Only then is it handed over.
##
## `apply` false asks the same five questions and stops there - R7-01. A
## batch's atomic promise has to know every member would be honoured before
## honouring the first one, and asking by calling this with nothing to lose
## is what keeps that answer from ever disagreeing with what honouring for
## real then does.
func honour_target_data(message: GameplayNetMessage, apply: bool = true) -> bool:
	var asc: AbilitySystemComponent = net.registry.asc_for(message.entity)
	var aim: GameplayAbilityTargetData = GameplayTargetDataTranslator.from_aim(
		message.aim, net.registry
	)
	if aim == null:
		if apply:
			net._refuse(message, GameplayNetworkRuntime.REASON_TARGET_INVALID)
		return false

	# A claim that named somebody and resolved to nobody. It is not a place -
	# a place never had an identity to be unknown - so it is a client naming an
	# entity this machine has never registered. Asked of what arrived rather
	# than of what came back, because a hit on an unknown entity comes back as
	# a place: that somebody was named is in the claim and nowhere else.
	if aim.get_target_nodes().is_empty() and message.aim.names_somebody():
		if apply:
			net._refuse(message, GameplayNetworkRuntime.REASON_TARGET_UNKNOWN)
		return false

	var waiting: GameplayTargetProvider = asc.ability_runtime.queries.provider_for_activation(
		message.activation
	)
	if waiting == null:
		if apply:
			var anybody_aiming: bool = not asc.ability_runtime.queries.previewing_providers().is_empty()
			net._refuse(
				message,
				GameplayNetworkRuntime.REASON_ACTIVATION_UNKNOWN if anybody_aiming
				else GameplayNetworkRuntime.REASON_TARGET_UNREACHABLE
			)
		return false
	if not waiting.validate_authoritative(aim, asc):
		if apply:
			net._refuse(message, GameplayNetworkRuntime.REASON_TARGET_INVALID)
		return false

	if apply:
		waiting.confirmed.emit(aim)
	return true


## Server-owned allowlist. A client may request a named self-event; it
## cannot author damage, source tags, target tags or arbitrary objects.
var _remote_events: Dictionary[StringName, float] = {}


func allow_remote_event(tag: StringName, magnitude: float = 0.0) -> bool:
	if tag == &"" or not is_finite(magnitude):
		return false
	_remote_events[tag] = magnitude
	return true


func disallow_remote_event(tag: StringName) -> void:
	_remote_events.erase(tag)


func honour_event(message: GameplayNetMessage, apply: bool = true) -> bool:
	var asc: AbilitySystemComponent = net.registry.asc_for(message.entity)
	var wire: GameplayEventWire = message.event
	if asc == null or wire == null or not _remote_events.has(wire.event_tag):
		return _refuse_event(message, apply)
	if not _self_or_unspecified(wire.instigator, message.entity):
		return _refuse_event(message, apply)
	if not _self_or_unspecified(wire.target, message.entity):
		return _refuse_event(message, apply)
	if wire.optional_definition != null or wire.optional_definition2 != null:
		return _refuse_event(message, apply)
	if not is_finite(wire.magnitude):
		return _refuse_event(message, apply)
	if not apply:
		return true
	var event: GameplayEventData = GameplayEventData.new()
	event.event_tag = wire.event_tag
	event.instigator = asc.get_effect_target()
	event.target = event.instigator
	event.instigator_tags = asc.tags.active_tags()
	event.target_tags = event.instigator_tags.duplicate()
	event.magnitude = _remote_events[wire.event_tag]
	asc.send_gameplay_event(event)
	return true


static func _self_or_unspecified(claimed: GameplayNetEntityId, entity: GameplayNetEntityId) -> bool:
	return claimed == null or claimed.same_as(entity)


func _refuse_event(message: GameplayNetMessage, apply: bool) -> bool:
	if apply:
		net._refuse(message, GameplayNetworkRuntime.REASON_POLICY)
	return false


## Resolve the exact granted scene and slot, never dispatch globally by
## a client-supplied binding. Ambiguous grants are refused.
func honour_input(message: GameplayNetMessage, apply: bool = true) -> bool:
	var definition: Resource = net.registry.definition_for(message.definition)
	if definition == null:
		if apply:
			net._refuse(message, GameplayNetworkRuntime.REASON_UNKNOWN_DEFINITION)
		return false
	var asc: AbilitySystemComponent = net.registry.asc_for(message.entity)
	var spec: GameplayAbilitySpec = _input_grant(asc, definition, message.input_id)
	var pressed: bool = message.kind == GameplayNetMessage.Kind.INPUT_PRESSED
	if spec == null or not _input_allowed(spec, pressed):
		if apply:
			net._refuse(message, GameplayNetworkRuntime.REASON_POLICY)
		return false
	if apply:
		asc.ability_runtime.remote_input(spec, pressed)
	return true


static func _input_grant(asc: AbilitySystemComponent, definition: Resource, slot: int) -> GameplayAbilitySpec:
	if asc == null or slot < 0:
		return null
	var matched: GameplayAbilitySpec = null
	for spec: GameplayAbilitySpec in asc.get_ability_specs():
		if spec.definition == null or spec.pending_remove or spec.input_id != slot:
			continue
		if spec.definition.ability_scene != definition:
			continue
		if matched != null:
			return null
		matched = spec
	return matched


static func _input_allowed(spec: GameplayAbilitySpec, pressed: bool) -> bool:
	var frozen: GameplayAbilityDefinitionSnapshot = spec.definition
	if not frozen.replicate_input_directly:
		return false
	if pressed:
		return GameplayNetAuthority.accepts_remote_start(frozen.net_security_policy)
	return GameplayNetAuthority.accepts_remote_end(
		frozen.net_security_policy, frozen.server_respects_remote_cancellation
	)
