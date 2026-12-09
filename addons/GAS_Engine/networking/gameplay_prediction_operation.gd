## One thing a client did before it was allowed to, and how to undo it.
##
## Prediction is a client spending mana, starting a cooldown and playing a spark
## on the strength of a guess. Being told "no" is the easy half. The hard half
## is that by the time the answer arrives, more has been done on top of the
## guess, and taking the first thing back without the rest leaves a character
## holding a cooldown for an ability that never fired.
##
## So each thing is written down with the key it was done under, and taking it
## back is a method on the thing rather than a case in whoever is undoing it.
## The list is short and closed on purpose: everything here can be undone with
## what the operation itself remembers, and anything that cannot is not
## something to predict. Four things are named as being in that second group
## rather than left to be discovered one bug at a time:
##
## - a periodic tick, because how many of them happened is a clock the two
##   machines do not share;
## - an arbitrary execution's calculation, because what it did is whatever it
##   decided and nothing wrote down the inverse;
## - a custom cost with no prediction kind, which is what `Kind.NONE` is for -
##   a cost that says out loud that it cannot be taken back;
## - a server-side effect nothing here can observe, since a client cannot undo
##   what it was never able to see.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayPredictionOperation extends RefCounted

## What was done ahead of the answer.
##
## COST: what activating charged. Distinct from ATTRIBUTE_DELTA because they
##     are authored differently and read differently in a log, even though
##     both require proof of the exact write to compensate.
## COOLDOWN: the cooldown effect the client applied to itself.
## ATTRIBUTE_DELTA: a change to an attribute the ability made directly.
## CUE: something that was played.
## What a client may guess at, and undo when it guessed wrong.
##
## NONE is last so the four that existed keep the numbers they had. It is not a
## fifth thing to predict: it is a cost saying it is not predictable at all,
## which is the default for anything the journal cannot reverse from what the
## operation itself remembers - an inventory, a durability, a quest step.
## TAG: a tag this machine held ahead of the answer, with the counts either
##     side of the change - a tag is a reference count, and putting it back
##     means putting the number back rather than removing one.
## ANIMATION: a playback started on a surface this activation claimed. Only
##     reversible while it is still the claim the surface records: another
##     ability that has since taken the surface is playing something this
##     guess has no business stopping.
##
## TAG and ANIMATION are last for the same reason NONE is: the four that
## existed keep the numbers they had.
enum Kind { COST, COOLDOWN, ATTRIBUTE_DELTA, CUE, NONE, TAG, ANIMATION }

var kind: GameplayPredictionOperation.Kind = Kind.ATTRIBUTE_DELTA
var key: GameplayPredictionKey = null

## For COST and ATTRIBUTE_DELTA: which attribute, and the signed change that
## was made to its base. A delta alone is descriptive, not native ownership.
var attribute: StringName = &""
var applied_delta: float = 0.0
var _attribute_receipt: GameplayAttributeRollback = null
var _expected_base: float = 0.0
var _expected_revision: int = -1
var _uncertain_write: bool = false
var _reversing: bool = false
var _compensated: bool = false

## For COOLDOWN: the effect the client applied to itself, to be taken off again.
var effect_handle: GameplayEffectHandle = null

## For CUE: what was played, and the handle if it was a persistent one.
var cue_tag: StringName = &""
var cue_handle: GameplayCueHandle = null

## For TAG: which tag, and the count either side of the change.
##
## Both counts rather than a delta. The count is what says whether this is
## still the machine's own guess to take back: a reading from the authority
## that arrived after it moves the number, and a reversal on top of that
## would be this machine overwriting the authority with an arithmetic it did
## on its own.
var changed_tag: StringName = &""
var old_count: int = 0
var new_count: int = 0
var _tag_storage: GameplayTagState.ReceiptIdentity = null
var _tag_revision: int = -1
var _tag_before_revision: int = -1

## For ANIMATION: the claim taken on the surface when the playback started.
##
## The ownership token, and the only thing that makes an animation
## reversible at all: it says which activation of which instance started
## this, and it can be asked - late, after the node may be gone - whether
## that is still what the surface records.
var ownership: GameplayAnimationClaim = null

## Whether the authority has since agreed. An accepted operation is no longer a
## guess and must never be reversed - the state it produced is the state
## everybody has.
var accepted: bool = false


static func cost(
	under: GameplayPredictionKey, attribute_name: StringName, charged: float
) -> GameplayPredictionOperation:
	return _of(Kind.COST, under, attribute_name, -charged)


static func attribute_delta(
	under: GameplayPredictionKey, attribute_name: StringName, delta: float
) -> GameplayPredictionOperation:
	return _of(Kind.ATTRIBUTE_DELTA, under, attribute_name, delta)


## Exact-value prediction: capture before mutation, then record the actual
## committed value after clamps. Legacy descriptions require reconciliation
## unless an injected reversal port independently proves ownership.
static func attribute_write(
	under: GameplayPredictionKey, before: GameplayAttributeRollback, committed_base: float
) -> GameplayPredictionOperation:
	if before == null or before.identity == null or not is_finite(committed_base) or before.base_revision_before < 0:
		return null
	var writes: int = 0 if is_equal_approx(before.base_before, committed_base) else 1
	if before.identity.base_revision() != before.base_revision_before + writes or before.identity.base_value != committed_base:
		return null
	var made: GameplayPredictionOperation = _of(
		Kind.ATTRIBUTE_DELTA, under, before.attribute_name, committed_base - before.base_before
	)
	# Copy the preimage: an observer retaining the input receipt cannot alter
	# what this operation compensates.
	var captured: GameplayAttributeRollback = GameplayAttributeRollback.new()
	captured.attribute_name = before.attribute_name
	captured.identity = before.identity
	captured.base_before = before.base_before
	captured.current_before = before.current_before
	captured.base_revision_before = before.base_revision_before
	made._attribute_receipt = captured
	made._expected_base = committed_base
	made._expected_revision = captured.identity.base_revision()
	return made


## Apply and capture the actual native write. A superseding callback leaves
## an explicit unresolved receipt, not an inferred inverse.
static func predict_base(
	under: GameplayPredictionKey, owner: AbilitySystemComponent, name: StringName,
	requested: float, of_kind: GameplayPredictionOperation.Kind = Kind.ATTRIBUTE_DELTA
) -> GameplayPredictionOperation:
	return _predict(under, owner, func(reserved: GameplayPredictionKey) -> GameplayPredictionOperation:
		return _predict_base(reserved, owner, name, requested, of_kind)
	)


## One admission boundary for every native speculative producer. Legacy
## callers still receive the original receipt, without automatic recording.
static func _predict(under: GameplayPredictionKey, owner: AbilitySystemComponent, producer: Callable) -> GameplayPredictionOperation:
	if not is_instance_valid(owner):
		return null
	var network: GameplayNetworkRuntime = owner.network
	if network != null and network.activation.require_effective_grants:
		return network.journal.transact(under, network.registry.entity_for(owner), GodotPredictionReversal.new(owner), producer)
	var produced: Variant = producer.call(under)
	return _read_producer_result(produced)


## A Callable is an untyped extension boundary. Preserve null and reject
## non-operation results without casting a dynamic value to a script class.
static func _read_producer_result(produced: Variant) -> GameplayPredictionOperation:
	var reference: Object = produced if produced is Object else null
	return reference as GameplayPredictionOperation


static func _predict_base(
	under: GameplayPredictionKey, owner: AbilitySystemComponent, name: StringName,
	requested: float, of_kind: GameplayPredictionOperation.Kind
) -> GameplayPredictionOperation:
	if not is_instance_valid(owner) or not owner.can_accept_gameplay() or not is_finite(requested):
		return null
	if of_kind != Kind.COST and of_kind != Kind.ATTRIBUTE_DELTA:
		return null
	var before: GameplayAttributeRollback = GameplayAttributeRollback.capture(owner, name)
	if before == null:
		return null
	var fence: GameplayAttributeWriteFence = GameplayAttributeWriteFence.capture(owner.attributes)
	var mutation: AttributeMutationResult = owner.set_attribute_base(name, requested)
	if mutation == null or not mutation.is_ok():
		return null
	var made: GameplayPredictionOperation = attribute_write(under, before, mutation.new_base_value)
	if made == null or not before.matches_storage(owner) or not fence.only_base_changed(owner.attributes, name):
		made = _of(of_kind, under, name, mutation.new_base_value - before.base_before)
		made._uncertain_write = true
	made.kind = of_kind
	return made


static func predict_cost(
	under: GameplayPredictionKey, owner: AbilitySystemComponent, name: StringName, charged: float
) -> GameplayPredictionOperation:
	if not is_instance_valid(owner) or charged < 0.0 or not is_finite(charged):
		return null
	return predict_base(under, owner, name, owner.get_attribute_base(name) - charged, Kind.COST)


static func cooldown(
	under: GameplayPredictionKey, handle: GameplayEffectHandle
) -> GameplayPredictionOperation:
	var made: GameplayPredictionOperation = _of(Kind.COOLDOWN, under, &"", 0.0)
	made.effect_handle = handle
	return made


static func cue(
	under: GameplayPredictionKey, tag: StringName, handle: GameplayCueHandle = null
) -> GameplayPredictionOperation:
	var made: GameplayPredictionOperation = _of(Kind.CUE, under, &"", 0.0)
	made.cue_tag = tag
	made.cue_handle = handle
	return made


## A tag held ahead of the answer, with the counts either side of it.
static func tag(
	under: GameplayPredictionKey, tag_name: StringName, was: int, now: int
) -> GameplayPredictionOperation:
	var made: GameplayPredictionOperation = _of(Kind.TAG, under, &"", 0.0)
	made.changed_tag = tag_name
	made.old_count = was
	made.new_count = now
	return made


## Capture a native tag write after it succeeds. A count-only legacy receipt
## cannot establish ABA ownership; new integrations should use this factory.
static func tag_write(
	under: GameplayPredictionKey, storage: GameplayTagRuntime, tag_name: StringName,
	was: int, now: int
) -> GameplayPredictionOperation:
	if storage == null or tag_name == &"" or was < 0 or now < 0 or storage.count_exact(tag_name) != now:
		return null
	var made: GameplayPredictionOperation = tag(under, tag_name, was, now)
	made._tag_storage = storage.receipt_identity()
	made._tag_revision = storage.revision()
	return made


## Capture before and after one native atomic tag-count operation.
static func predict_tag(
	under: GameplayPredictionKey, owner: AbilitySystemComponent, name: StringName, wanted: int
) -> GameplayPredictionOperation:
	return _predict(under, owner, func(reserved: GameplayPredictionKey) -> GameplayPredictionOperation:
		return _predict_tag(reserved, owner, name, wanted)
	)


static func _predict_tag(
	under: GameplayPredictionKey, owner: AbilitySystemComponent, name: StringName, wanted: int
) -> GameplayPredictionOperation:
	if not is_instance_valid(owner) or not owner.can_accept_gameplay() or name == &"" or wanted < 0:
		return null
	var storage: GameplayTagRuntime = owner.tags
	var before: int = storage.count_exact(name)
	if absi(wanted - before) > GameplayNetState.MAX_TAG_MUTATIONS:
		return null
	var revision: int = storage.revision()
	owner.set_tag_count(name, wanted)
	var made: GameplayPredictionOperation = tag_write(under, storage, name, before, wanted)
	if made == null or not is_instance_valid(owner) or owner.tags != storage or storage.revision() != revision + absi(wanted - before):
		made = tag(under, name, before, wanted)
		made._uncertain_write = true
	else:
		made._tag_before_revision = revision
	return made


## A playback started on a surface this activation claimed.
static func animation(
	under: GameplayPredictionKey, claim: GameplayAnimationOwnership
) -> GameplayPredictionOperation:
	var made: GameplayPredictionOperation = _of(Kind.ANIMATION, under, &"", 0.0)
	made.ownership = claim.receipt() if claim != null else null
	return made


static func _of(
	of_kind: GameplayPredictionOperation.Kind,
	under: GameplayPredictionKey,
	attribute_name: StringName,
	delta: float
) -> GameplayPredictionOperation:
	var made: GameplayPredictionOperation = GameplayPredictionOperation.new()
	made.kind = of_kind
	made.key = under
	made.attribute = attribute_name
	made.applied_delta = delta
	return made


## Reversal is conditional on ownership. Unproven legacy operations must
## reconcile instead of guessing an inverse against newer authority.
func reverse(asc: AbilitySystemComponent) -> bool:
	return reverse_with(GodotPredictionReversal.new(asc))


## Classify only provable no-op cases. Missing native handles may instead
## indicate a conflict; the detailed journal reports those conservatively.
func needs_no_compensation() -> bool:
	if accepted or _compensated or kind == Kind.NONE:
		return true
	if _uncertain_write:
		return false
	if kind == Kind.CUE and cue_handle == null:
		return true
	if kind == Kind.TAG:
		return old_count == new_count
	return (
		(kind == Kind.COST or kind == Kind.ATTRIBUTE_DELTA)
		and is_zero_approx(applied_delta)
	)


func reverse_with(target: GameplayPredictionReversalPort) -> bool:
	if accepted or _reversing or _compensated or _uncertain_write or target == null or not target.is_available():
		return false
	_reversing = true
	var reversed: bool = _reverse_owned(target)
	_reversing = false
	_compensated = reversed
	return reversed


func _reverse_owned(target: GameplayPredictionReversalPort) -> bool:
	match kind:
		Kind.COST, Kind.ATTRIBUTE_DELTA:
			return _take_back_the_change(target)
		Kind.COOLDOWN:
			return _take_off_the_effect(target)
		Kind.TAG:
			return _put_the_tag_back(target)
		Kind.ANIMATION:
			return _stop_the_animation(target)
		Kind.CUE:
			return _stop_the_cue(target)
		_:
			# NONE, and nothing else: the enum is closed. Nothing was guessed,
			# so there is nothing to take back, and saying so here rather than
			# falling into somebody else's arm is why each kind is named.
			return true


func _take_back_the_change(target: GameplayPredictionReversalPort) -> bool:
	if _attribute_receipt != null:
		if _attribute_receipt.identity == null or _attribute_receipt.identity.base_revision() != _expected_revision:
			return false
		return target.restore_attribute(
			_attribute_receipt.attribute_name, _attribute_receipt.identity,
			_attribute_receipt.base_before, _attribute_receipt.current_before, _expected_base
		)
	if attribute == &"" or is_zero_approx(applied_delta):
		return false
	return target.reverse_delta(attribute, applied_delta)


func _take_off_the_effect(target: GameplayPredictionReversalPort) -> bool:
	return effect_handle != null and target.remove_effect(effect_handle)


## Only the exact storage and its committed revision own this reversal.
func _put_the_tag_back(target: GameplayPredictionReversalPort) -> bool:
	if changed_tag == &"" or old_count == new_count or old_count < 0 or new_count < 0:
		return false
	if _tag_storage == null or _tag_revision < 0:
		return false
	return target.restore_tag(changed_tag, old_count, new_count, _tag_storage, _tag_revision)


## A proven adjacent write may be rebased after its dependent successor is
## compensated. An unrelated write or ABA is never adopted into the chain.
func rebase_after(newer: GameplayPredictionOperation, target: GameplayPredictionReversalPort) -> void:
	if newer == null or not newer._compensated:
		return
	if _attribute_receipt != null and newer._attribute_receipt != null:
		var storage: AttributeData = _attribute_receipt.identity
		var prior: GameplayAttributeRollback = newer._attribute_receipt
		if storage == prior.identity and _expected_revision == prior.base_revision_before and _expected_base == prior.base_before:
			if storage.base_revision() == newer._expected_revision + 1 and storage.base_value == _expected_base:
				_expected_revision = storage.base_revision()
	if _tag_storage != null and _tag_storage == newer._tag_storage and _tag_revision == newer._tag_before_revision:
		if target.tag_storage_identity() == _tag_storage and target.tag_revision() == newer._tag_revision + absi(newer.new_count - newer.old_count):
			if target.tag_count(changed_tag) == new_count:
				_tag_revision = target.tag_revision()


## Stop a playback, while this activation is still the one that owns it.
##
## The receipt answers that on its own, after the fact and without the node:
## another ability that has since taken the surface is playing something this
## guess has no business stopping, and a mixer that has been freed is not one
## anybody is still watching. Both are ordinary, and both are false.
func _stop_the_animation(target: GameplayPredictionReversalPort) -> bool:
	return target.stop_animation(ownership)


## A persistent cue can be stopped. A one-shot cannot: it has already been seen.
##
## Which is the reason a game predicts the impact spark and not the death
## animation - the first is worth being wrong about for a frame, and the second
## is a player watching something that did not happen.
func _stop_the_cue(target: GameplayPredictionReversalPort) -> bool:
	return cue_handle != null and target.stop_cue(cue_tag, cue_handle)
