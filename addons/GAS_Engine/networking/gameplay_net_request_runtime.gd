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

var exchange: GameplayNetCommandPort = GameplayNetCommandPort.new()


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
	message.aim = exchange.encode_aim(data)
	exchange.publish(message)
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
	var said: GameplayEventWire = exchange.encode_event(event)
	if said == null:
		return null
	var message: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.GAMEPLAY_EVENT, id
	)
	message.event = said
	exchange.publish(message)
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
	var named: GameplayNetDefinitionId = exchange.register_definition(definition)
	if not named.is_valid():
		return null
	var message: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.INPUT_PRESSED if pressed
		else GameplayNetMessage.Kind.INPUT_RELEASED,
		id
	)
	message.definition = named
	message.input_id = input_id
	exchange.publish(message)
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
	actor: GameplayNetActorPort, id: GameplayNetEntityId, definition: Resource
) -> GameplayNetMessage:
	return input(id, definition, actor.input_slot(definition), true)


## Answers whether anything was sent. Nothing is, for an ability that does
## not replicate its input, because there is no release for it to have.
func release(actor: GameplayNetActorPort, definition: Resource) -> bool:
	if actor == null or exchange.is_authority() or not actor.replicates_input(definition):
		return false
	var id: GameplayNetEntityId = actor.identity()
	if not id.is_valid():
		return false
	return input(id, definition, actor.input_slot(definition), false) != null


func _bare(
	kind: GameplayNetMessage.Kind, id: GameplayNetEntityId
) -> GameplayNetMessage:
	var message: GameplayNetMessage = GameplayNetMessage.of(kind, id)
	exchange.publish(message)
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
	var actor: GameplayNetActorPort = exchange.actor_for(message.entity)
	var aim: GameplayAbilityTargetData = exchange.decode_aim(message.aim)
	if aim == null:
		return _refuse_request(message, GameplayNetCommandPort.REASON_TARGET_INVALID, apply)
	# A named target must resolve to an entity, not silently become a place.
	if aim.get_target_nodes().is_empty() and message.aim.names_somebody():
		return _refuse_request(message, GameplayNetCommandPort.REASON_TARGET_UNKNOWN, apply)
	if actor == null:
		return _refuse_request(message, GameplayNetCommandPort.REASON_TARGET_UNREACHABLE, apply)
	var reason: StringName = actor.accept_aim(message.activation, aim, apply)
	if reason != &"":
		return _refuse_request(message, reason, apply)
	return true


func _refuse_request(message: GameplayNetMessage, reason: StringName, apply: bool) -> bool:
	if apply:
		exchange.refuse(message, reason)
	return false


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
	var actor: GameplayNetActorPort = exchange.actor_for(message.entity)
	var wire: GameplayEventWire = message.event
	if actor == null or wire == null or not _remote_events.has(wire.event_tag):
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
	actor.deliver_self_event(wire.event_tag, _remote_events[wire.event_tag])
	return true


static func _self_or_unspecified(claimed: GameplayNetEntityId, entity: GameplayNetEntityId) -> bool:
	return claimed == null or claimed.same_as(entity)


func _refuse_event(message: GameplayNetMessage, apply: bool) -> bool:
	return _refuse_request(message, GameplayNetCommandPort.REASON_POLICY, apply)


## Resolve the exact granted scene and slot, never dispatch globally by
## a client-supplied binding. Ambiguous grants are refused.
func honour_input(message: GameplayNetMessage, apply: bool = true) -> bool:
	var definition: Resource = exchange.definition_for(message.definition)
	if definition == null:
		return _refuse_request(message, GameplayNetCommandPort.REASON_UNKNOWN_DEFINITION, apply)
	var actor: GameplayNetActorPort = exchange.actor_for(message.entity)
	var spec: GameplayAbilitySpec = _input_grant(actor, definition, message.input_id)
	var pressed: bool = message.kind == GameplayNetMessage.Kind.INPUT_PRESSED
	if spec == null or not _input_allowed(spec, pressed):
		return _refuse_request(message, GameplayNetCommandPort.REASON_POLICY, apply)
	if apply:
		actor.deliver_input(spec, pressed)
	return true


static func _input_grant(actor: GameplayNetActorPort, definition: Resource, slot: int) -> GameplayAbilitySpec:
	if actor == null or slot < 0:
		return null
	var matched: GameplayAbilitySpec = null
	for spec: GameplayAbilitySpec in actor.grants():
		if spec.definition == null or spec.pending_remove or spec.input_id != slot:
			continue
		if spec.definition.source_resource() != definition:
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
