## Granting an ability, asking to run one, and answering that ask.
##
## The one conversation `GameplayNetworkRuntime` used to hold in full: a grant
## the authority makes, a request a client sends because of it, and the
## confirm or reject that closes the loop. Composed into the runtime the way
## `GameplayNetRequestRuntime` is for everything else a client may ask for -
## split out once this and the identity work AUD-02 added no longer fit
## beside it under the LOC cap, not because the conversation itself grew.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayNetActivationRuntime extends RefCounted

var exchange: GameplayNetCommandPort = GameplayNetCommandPort.new()
var requests: GameplayNetRequestRuntime = null

## The authority's count of runs per entity, which is what an activation id
## is made of.
var _runs: Dictionary[int, int] = {}
## Opt-in strict authority contract; legacy games still own the start callback.
var require_effective_grants: bool = false
const INTENT_WINDOW: int = 1024
const MAX_INTENT_PEERS: int = 256
var _intent_highest: Dictionary[int, int] = {}
var _intents: Dictionary[int, Dictionary] = {}

class IntentResult extends RefCounted:
	var entity: int = 0
	var definition: int = 0
	var assigned: int = 0
	var accepted: bool = false
	var settled: bool = false
	var outcome: GameplayNetActorPort.RunOutcome = GameplayNetActorPort.RunOutcome.new()


func forget_peer(peer: int) -> void:
	_intent_highest.erase(peer)
	_intents.erase(peer)


## Forget one entity's run count. An id reused by a different character
## starts its first run at 1 rather than continuing whoever had it before.
func forget(id: GameplayNetEntityId) -> void:
	_runs.erase(id.value)


## Forget every entity's run count, for a runtime being torn down whole.
func clear_intents() -> void:
	_intent_highest.clear()
	_intents.clear()


func clear() -> void:
	_runs.clear()
	clear_intents()


#region What the authority says
## Grant an ability to an entity, and tell the peers.
##
## Refused on a client, and not politely: a client granting itself an ability
## is the bug this whole layer exists to make impossible, so it is refused at
## the one place a grant can be made rather than checked for afterwards.
func grant(id: GameplayNetEntityId, definition: Resource) -> bool:
	return _author(GameplayNetMessage.Kind.GRANT, id, definition)


func revoke(id: GameplayNetEntityId, definition: Resource) -> bool:
	return _author(GameplayNetMessage.Kind.REVOKE, id, definition)


func _author(
	kind: GameplayNetMessage.Kind, id: GameplayNetEntityId, definition: Resource
) -> bool:
	if not exchange.is_authority():
		return false
	var named: GameplayNetDefinitionId = exchange.register_definition(definition)
	if not named.is_valid() or exchange.actor_for(id) == null:
		return false

	var message: GameplayNetMessage = GameplayNetMessage.of(kind, id)
	message.definition = named
	return exchange.publish(message)
#endregion


#region What a client asks for
## Ask to activate, or run it, or neither - whichever the grant's policy says.
##
## Answers what was done rather than whether it worked, because "run it here"
## and "ask and wait" are both success and a caller that could not tell them
## apart would have to guess whether anything had happened yet.
func start(actor: GameplayNetActorPort, definition: Resource) -> GameplayNetAuthority.Start:
	if actor == null:
		return GameplayNetAuthority.Start.REFUSED
	var spec_policy: GameplayNetworkRules.Execution = actor.execution_of(definition)
	var decided: GameplayNetAuthority.Start = int(
		GameplayNetworkRules.start_for(exchange.is_authority(), spec_policy)
	) as GameplayNetAuthority.Start
	if decided == GameplayNetAuthority.Start.RUN_NOW or decided == GameplayNetAuthority.Start.REFUSED:
		return decided

	var id: GameplayNetEntityId = actor.identity()
	var named: GameplayNetDefinitionId = exchange.register_definition(definition)
	if not id.is_valid() or not named.is_valid():
		return GameplayNetAuthority.Start.REFUSED

	var asking: GameplayNetMessage = GameplayNetMessage.of(
		GameplayNetMessage.Kind.ACTIVATION_REQUEST, id
	)
	asking.definition = named
	# An ability that replicates its input directly does not ask to be
	# activated. The press crosses instead and the authority decides what
	# activating it means, which is the only arrangement in which letting go
	# can end the run the press started.
	if actor.replicates_input(definition):
		if requests == null:
			return GameplayNetAuthority.Start.REFUSED
		requests.press(actor, id, definition)
		return decided
	# A request carries a key whichever way it was started. The predicting
	# client needs it to unwind by; the waiting one needs it because the
	# answer has to name which ask it is answering, and a client with two in
	# flight cannot tell them apart otherwise.
	#
	# Nested under whatever this machine is already predicting, when it is
	# predicting anything: an activation asked for while an earlier guess is
	# still waiting on its own answer is a guess made because of that one, and
	# `next_key_in_window` is what makes the parent explicit rather than
	# leaving the two guesses looking unrelated (GAP-02) - which matters the
	# moment the outer one comes back rejected, since rejecting it unwinds
	# whatever stood on it too.
	if require_effective_grants and not exchange.can_open_prediction():
		return GameplayNetAuthority.Start.REFUSED
	asking.prediction_key = exchange.next_prediction()
	# A guess this machine is about to act on gets its window opened here, so
	# that a game predicting under it records what it did without first
	# having to ask which guess it was. Whichever answer arrives closes it -
	# in whatever order answers actually arrive in, not necessarily the order
	# the guesses were opened in.
	#
	# Opened with the entity it is for - R7-03 - so a detach can find and
	# forget exactly this guess if the answer never comes: an id reused for a
	# different character before a late reject arrives must not have that
	# reject unwind the new occupant's own debt, or find none and do nothing
	# where there was something to put back.
	if decided == GameplayNetAuthority.Start.PREDICT_AND_ASK:
		if not exchange.try_open_prediction(asking.prediction_key, id):
			return GameplayNetAuthority.Start.REFUSED
	var sent: bool = exchange.publish(asking)
	if require_effective_grants and not sent:
		exchange.discard_prediction(asking.prediction_key)
		return GameplayNetAuthority.Start.REFUSED
	return decided
#endregion


#region What arrives
## An activation request, judged and answered - the request kind's own
## handler, called from `GameplayNetworkRuntime._act_on`.
##
## `apply` false asks whether this request would be confirmed and answers
## nobody either way - R7-01. A batch's atomic promise needs that answer
## settled for every member before any of them is honoured, and answering it
## by actually confirming or rejecting would be the thing the promise exists
## to prevent: a request judged mid-batch that turns out to sit next to a
## member the batch as a whole cannot honour.
func honour_request(
	message: GameplayNetMessage, from_peer: int = GameplayNetRegistrationLedger.NO_PEER,
	apply: bool = true
) -> bool:
	var definition: Resource = exchange.definition_for(message.definition)
	if definition == null and not require_effective_grants:
		if apply:
			exchange.refuse(message, GameplayNetCommandPort.REASON_UNKNOWN_DEFINITION)
		return false

	var refusal: StringName = _why_not(message, from_peer, definition)
	if require_effective_grants and refusal != GameplayNetCommandPort.REASON_PEER_MISMATCH:
		return _honour_effective(message, from_peer, definition, apply, refusal)
	if refusal != &"":
		if apply:
			exchange.refuse(message, refusal)
			answer(GameplayNetMessage.Kind.ACTIVATION_REJECT, message, from_peer)
		return false
	if not apply:
		return true
	var assigned: GameplayNetActivationId = answer(GameplayNetMessage.Kind.ACTIVATION_CONFIRM, message, from_peer)
	exchange.notify_activation(message.entity, definition, message.prediction_key, assigned)
	return true


## Reserve semantic intent before authored code; packet sequence changes do not
## permit a second start. Keep a bounded terminal answer for retries.
func _honour_effective(message: GameplayNetMessage, peer: int, definition: Resource, apply: bool, refusal: StringName) -> bool:
	var actor: GameplayNetActorPort = exchange.actor_for(message.entity)
	var sender: int = message.prediction_key.peer if peer <= 0 else peer
	var key: int = message.prediction_key.value
	var highest: int = _intent_highest.get(sender, 0)
	if sender <= 0 or key <= 0 or (not _intents.has(sender) and _intents.size() >= MAX_INTENT_PEERS):
		return false
	var remembered: Dictionary = _intents.get(sender, {})
	if key <= maxi(0, highest - INTENT_WINDOW):
		if apply:
			exchange.refuse(message, GameplayNetCommandPort.REASON_POLICY)
		return false
	var existing: IntentResult = remembered.get(key)
	if existing != null:
		if not existing.settled or existing.entity != message.entity.value or existing.definition != message.definition.value:
			return false
		var still_allowed: bool = existing.accepted and refusal == &""
		if apply:
			_publish_result(message, sender, existing, still_allowed)
		return still_allowed
	if not apply:
		return refusal == &"" and actor != null and definition != null and actor.effective_start_allowed(definition)
	var entry: IntentResult = IntentResult.new()
	entry.entity = message.entity.value
	entry.definition = message.definition.value
	entry.assigned = _issue_run(message.entity)
	remembered[key] = entry
	highest = maxi(highest, key)
	for old_key: int in remembered.keys():
		if old_key <= highest - INTENT_WINDOW:
			remembered.erase(old_key)
	_intents[sender] = remembered
	_intent_highest[sender] = highest
	# Snapshot the request before authored activation code can mutate it.
	var asked: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.ACTIVATION_REQUEST, GameplayNetEntityId.of(entry.entity))
	asked.definition = GameplayNetDefinitionId.from_wire(entry.definition)
	asked.prediction_key = GameplayPredictionKey.of(sender, key)
	entry.accepted = refusal == &"" and actor != null and definition != null and actor.effective_start_allowed(definition) and actor.start_effective(definition, GameplayNetActivationId.of(asked.entity, entry.assigned), entry.outcome)
	if not _current_intent(sender, key, entry):
		return false
	entry.settled = true
	var accepted: bool = entry.accepted and exchange.is_owned_by(asked.entity, sender)
	if not accepted:
		exchange.refuse(message, refusal if refusal != &"" else GameplayNetCommandPort.REASON_POLICY)
	_publish_result(asked, sender, entry, accepted)
	return accepted


## Re-read the live ledger after authored callbacks; the original row may
## have been retired or replaced, even if its key is unchanged.
func _current_intent(sender: int, key: int, expected: IntentResult) -> bool:
	var remembered: Dictionary = _intents.get(sender, {})
	var current: IntentResult = remembered.get(key)
	return current == expected


## Confirmation is admission, never a terminal success. Repeated requests
## retrieve the same admission and the actual completion, when available.
func _publish_result(asked: GameplayNetMessage, sender: int, entry: IntentResult, accepted: bool) -> void:
	var entity: int = asked.entity.value
	var key: int = asked.prediction_key.value
	var definition: int = asked.definition.value
	_publish_answer(asked, sender, entry.assigned, accepted)
	if not accepted or not _current_intent(sender, key, entry) or not exchange.is_owned_by(GameplayNetEntityId.of(entity), sender):
		return
	var status: GameplayNetActorPort.RunOutcome.Status = entry.outcome.status()
	if status == GameplayNetActorPort.RunOutcome.Status.RUNNING:
		return
	var terminal: GameplayNetMessage = GameplayNetMessage.of(GameplayNetMessage.Kind.ACTIVATION_REQUEST, GameplayNetEntityId.of(entity))
	terminal.definition = GameplayNetDefinitionId.from_wire(definition)
	terminal.prediction_key = GameplayPredictionKey.of(sender, key)
	var kind: GameplayNetMessage.Kind = GameplayNetMessage.Kind.ACTIVATION_FINISHED if status == GameplayNetActorPort.RunOutcome.Status.FINISHED else GameplayNetMessage.Kind.ACTIVATION_CANCELLED
	_send_answer(kind, terminal, sender, GameplayNetActivationId.of(terminal.entity, entry.assigned))


func _issue_run(id: GameplayNetEntityId) -> int:
	_runs[id.value] = _runs.get(id.value, 0) + 1
	return _runs[id.value]


func _publish_answer(asked: GameplayNetMessage, peer: int, run: int, accepted: bool) -> void:
	var kind: GameplayNetMessage.Kind = GameplayNetMessage.Kind.ACTIVATION_CONFIRM if accepted else GameplayNetMessage.Kind.ACTIVATION_REJECT
	_send_answer(kind, asked, peer, GameplayNetActivationId.of(asked.entity, run))


## Why this request will not be honoured, or nothing when it will.
##
## Both refusals are answered rather than dropped in silence. The ordinary
## reason a well-formed request is refused is that something moved between
## the asking and the arrival - a character changed hands, a grant was
## revoked - and the client that asked is holding a guess it needs to unwind.
## Saying nothing would leave it holding that guess for ever.
##
## Checked in this order because a key naming somebody else has to fail before
## either side is asked whether it owns anything: with the key trusted first,
## a peer that names a stranger's key on its own request answers the ownership
## question about the stranger rather than about itself, and a stranger who
## really does own the entity would have that request accepted on the strength
## of a claim the transport never actually heard from them.
func _why_not(
	message: GameplayNetMessage, from_peer: int, definition: Resource
) -> StringName:
	if (
		from_peer != GameplayNetRegistrationLedger.NO_PEER
		and message.is_predicted()
		and message.prediction_key.peer != from_peer
	):
		return GameplayNetCommandPort.REASON_PEER_MISMATCH
	# The transport's own word for who asked, when there is one. Falling back
	# to what the message claims is what every direct call in this addon's own
	# suite does - there is no transport in that path to have an opinion - and
	# it is exactly the claim the check above has already made sure agrees
	# with reality whenever there is a transport to check it against.
	var asking: int = (
		from_peer if from_peer != GameplayNetRegistrationLedger.NO_PEER
		else message.prediction_key.peer if message.is_predicted()
		else exchange.owner_of(message.entity)
	)
	if not exchange.is_owned_by(message.entity, asking):
		return GameplayNetCommandPort.REASON_NOT_OWNED
	var actor: GameplayNetActorPort = exchange.actor_for(message.entity)
	if actor == null:
		return GameplayNetCommandPort.REASON_POLICY
	if require_effective_grants:
		return &""
	var where: GameplayNetworkRules.Execution = actor.execution_of(definition)
	if not GameplayNetworkRules.honours_request(true, where):
		return GameplayNetCommandPort.REASON_POLICY
	# And what this ability accepts from somebody else, which is a different
	# question from where it runs.
	if not GameplayNetworkRules.accepts_remote_start(actor.security_of(definition)):
		return GameplayNetCommandPort.REASON_POLICY
	return &""


## Say yes or no to a request, naming the run and the guess it answers.
## Answers with the run it just named, so a caller reacting to
## `activation_requested` can claim a target provider under the same id
## `honour_target_data` will later look an aim up by - AUD-09.
##
## The key is echoed rather than looked up: the machine that asked is the
## one holding the journal, and an answer that did not name the guess would
## leave a client with two casts in flight unwinding the wrong one.
func answer(
	kind: GameplayNetMessage.Kind, asked: GameplayNetMessage,
	from_peer: int = GameplayNetRegistrationLedger.NO_PEER
) -> GameplayNetActivationId:
	var assigned: GameplayNetActivationId = GameplayNetActivationId.of(asked.entity, _issue_run(asked.entity))
	_send_answer(kind, asked, from_peer, assigned)
	return assigned


func _send_answer(kind: GameplayNetMessage.Kind, asked: GameplayNetMessage, peer: int, assigned: GameplayNetActivationId) -> void:
	var made: GameplayNetMessage = GameplayNetMessage.of(kind, asked.entity)
	made.activation = assigned
	made.definition = asked.definition
	made.prediction_key = asked.prediction_key
	made.to_peer = peer if peer > 0 else (asked.prediction_key.peer if asked.prediction_key != null else exchange.owner_of(asked.entity))
	exchange.publish(made)
#endregion
