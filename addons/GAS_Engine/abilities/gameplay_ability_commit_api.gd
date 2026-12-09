## Transactional cost and cooldown admission, charging and rollback.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayAbilityCommitApi extends GameplayAbilityContract

## Pay cost and start cooldowns as one transaction, called from
## `_activate_ability` once committed - all-or-nothing, no cues/events by
## contract, so a rollback leaves nothing observable.
## Resolve and validate the price before charging.
func check_cost() -> AbilityCommitPreflight:
	var preflight: AbilityCommitPreflight = AbilityCommitPreflight.new()
	if owner_asc == null or current_spec == null or current_spec.definition == null:
		preflight.status = AbilityCommitPreflight.Status.INVALID_COST
		return preflight

	var caster: AbilitySystemComponent = owner_asc
	var grant: GameplayAbilitySpec = current_spec
	var resolved: GameplayResolvedCost = GameplayAbilityCostResolver.resolve(
		grant.definition.costs, caster, grant.level
	)
	preflight.resolved_cost = resolved

	if (
		resolved.status != GameplayResolvedCost.Status.OK
		and resolved.status != GameplayResolvedCost.Status.INSUFFICIENT_RESOURCES
	):
		preflight.status = AbilityCommitPreflight.Status.INVALID_COST
		return preflight

	# Self-check against the resolver's own output - a violation means it is
	# broken, and paying a charge that cannot be reversed is unrecoverable.
	if not AbilityCommitContract.is_reversible_charge(resolved.absolute_effect, 1.0):
		preflight.status = AbilityCommitPreflight.Status.INVALID_COST
		return preflight
	# The authored effect answers the same question, and answers it before
	# anything is charged: an effect with executions, cues or a duration
	# cannot be taken back, and a commit that cannot be taken back is not
	# the thing this engine promised.
	var authored: GameplayEffect = grant.definition.cost_effect
	if authored != null and not AbilityCommitContract.is_reversible_charge(
		authored, grant.level
	):
		preflight.status = AbilityCommitPreflight.Status.INVALID_COST
		return preflight
	# And every custom cost is asked, without being taken.
	for custom: GameplayAbilityCustomCost in grant.definition.custom_costs:
		if custom == null:
			preflight.status = AbilityCommitPreflight.Status.INVALID_COST
			return preflight
		var asked: GameplayAbilityCustomCostCheck = custom.check(
			caster, grant, grant.level
		)
		if not is_instance_valid(caster) or owner_asc != caster or current_spec != grant:
			preflight.status = AbilityCommitPreflight.Status.INVALID_COST
			return preflight
		if asked == null or not asked.can_pay:
			preflight.refused_custom_cost = asked
			preflight.status = AbilityCommitPreflight.Status.INSUFFICIENT_RESOURCES
			return preflight

	if resolved.status == GameplayResolvedCost.Status.INSUFFICIENT_RESOURCES:
		preflight.status = AbilityCommitPreflight.Status.INSUFFICIENT_RESOURCES
	return preflight


## Validate the cooldown definitions and gate.
func check_cooldown() -> AbilityCommitPreflight:
	var preflight: AbilityCommitPreflight = AbilityCommitPreflight.new()
	if owner_asc == null or current_spec == null or current_spec.definition == null:
		preflight.status = AbilityCommitPreflight.Status.INVALID_COOLDOWN
		return preflight

	preflight.cooldowns = AbilityCommitContract.unique_cooldowns(
		current_spec.definition.cooldown_effect,
		current_spec.definition.shared_cooldown_effects
	)
	for cooldown: GameplayEffect in preflight.cooldowns:
		if not AbilityCommitContract.is_legal_cooldown(cooldown):
			preflight.status = AbilityCommitPreflight.Status.INVALID_COOLDOWN
			return preflight

	if AbilityCooldownRuntime.gates(current_spec, owner_asc.tags):
		preflight.status = AbilityCommitPreflight.Status.ON_COOLDOWN
	return preflight


## Start every cooldown the preflight found, or undo what was started.
func apply_cooldown(
	preflight: AbilityCommitPreflight, result: AbilityCommitResult
) -> bool:
	# Nothing is started while cooldowns are ignored. Started and then not
	# enforced, a UI would draw a wait the player is not actually having - and
	# the overlay would say "on cooldown" beside an ability firing freely.
	if GasDebugOptions.cooldowns_ignored():
		return true
	for cooldown: GameplayEffect in preflight.cooldowns:
		var started: ActiveGameplayEffect = owner_asc.apply_gameplay_effect(
			cooldown, owner_asc, current_spec.level
		)
		if started == null:
			return _fail_commit(
				result, AbilityCommitResult.Status.COOLDOWN_APPLICATION_FAILED
			)
		result.applied_cooldowns.append(started)
		result.transaction.applied_cooldowns.append(started)
		if not result.transaction.is_current(self as GameplayAbility):
			return _fail_commit(result, AbilityCommitResult.Status.ACTIVATION_CHANGED_DURING_COMMIT)
	return true


## Pay the latest preflight, journaling the actual attribute state.
func apply_cost(preflight: AbilityCommitPreflight, result: AbilityCommitResult) -> bool:
	# Nothing is taken while costs are ignored: not the resolved charge, not the
	# authored effect, not a custom cost. The resolver has already answered
	# "free" at every preflight, and this is the other half of that sentence -
	# an ability that was allowed to start for nothing must not then be charged.
	if GasDebugOptions.costs_ignored():
		return true

	# Everything is prepared before anything is taken, so a refusal at any
	# point below has nothing to put back but what this function itself already
	# took - and the transaction is holding all of that.
	if not _prepare_custom_costs(result):
		return false

	var charge: GameplayEffect = preflight.resolved_cost.absolute_effect
	if charge != null:
		var charged: ActiveGameplayEffect = result.transaction.apply_charge(charge, 1.0)
		if charged == null:
			return _fail_commit(result, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
		result.applied_cost = charged
		if not result.transaction.is_current(self as GameplayAbility):
			return _fail_commit(result, AbilityCommitResult.Status.ACTIVATION_CHANGED_DURING_COMMIT)

	var authored: GameplayEffect = current_spec.definition.cost_effect
	if authored != null:
		var applied: ActiveGameplayEffect = result.transaction.apply_charge(authored, current_spec.level)
		if applied == null:
			return _fail_commit(result, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
		if not result.transaction.is_current(self as GameplayAbility):
			return _fail_commit(result, AbilityCommitResult.Status.ACTIVATION_CHANGED_DURING_COMMIT)

	if not result.transaction.commit_custom_costs(self as GameplayAbility):
		return _fail_commit(result, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
	return true


## Prepare every custom cost before taking any charge.
func _prepare_custom_costs(result: AbilityCommitResult) -> bool:
	for custom: GameplayAbilityCustomCost in current_spec.definition.custom_costs:
		var prepared: GameplayAbilityPreparedCustomCost = custom.prepare(
			owner_asc, current_spec, current_spec.level
		)
		if prepared == null:
			return _fail_commit(result, AbilityCommitResult.Status.COST_APPLICATION_FAILED)
		result.transaction.prepared(prepared)
		if not result.transaction.is_current(self as GameplayAbility):
			return _fail_commit(result, AbilityCommitResult.Status.ACTIVATION_CHANGED_DURING_COMMIT)
	return true


## Undo everything this commit took and say why it stopped.
##
## One place, so no failure path can forget a half of it - which is exactly how
## a commit ends up having charged for something it did not do.
func _fail_commit(
	result: AbilityCommitResult, why: AbilityCommitResult.Status
) -> bool:
	result.status = why if _roll_back(result) else AbilityCommitResult.Status.ROLLBACK_FAILED
	return false


## The guarded coordinator owns the transaction through its final announcement.
func commit_ability() -> AbilityCommitResult:
	var result: AbilityCommitResult = AbilityCommitResult.new()
	# Do not announce a nested refusal into the listener that caused it.
	if _committing or _ending:
		result.status = AbilityCommitResult.Status.ALREADY_COMMITTED
		return result
	_committing = true
	var ledger: GameplayIngressLedger = owner_asc.command_queue.ingress if is_instance_valid(owner_asc) else null
	var span: GameplayIngressLedger.Span = ledger.begin(GameplayIngressLedger.Kind.COMMIT, activation_id, _scope.cause_id() if _scope != null else 0) if ledger != null else null
	var was_active: bool = is_active
	result.transaction.begin(self as GameplayAbility)
	_attempt_commit(result)
	result.transaction.finish()
	_announce_commit(result)
	_committing = false
	if was_active and not is_active and is_instance_valid(owner_asc):
		owner_asc.ability_runtime.request_passive_reevaluation()
	if ledger != null:
		ledger.finish(span, result.is_ok())
	return result


## Every exit settles the result; nested requests never enter here.
func _attempt_commit(result: AbilityCommitResult) -> void:
	if owner_asc == null:
		result.status = AbilityCommitResult.Status.OWNER_MISSING
		return
	if _committed:
		result.status = AbilityCommitResult.Status.ALREADY_COMMITTED
		return
	if current_spec == null or current_spec.definition == null:
		result.status = AbilityCommitResult.Status.INVALID_COST_DEFINITION
		return

	# The snapshot froze this ability's authoring, so it is what can tell when
	# this instance stopped agreeing with it. Said once: it is a wiring mistake.
	if not _reported_drift:
		_reported_drift = GameplayAbilityDefinitionSnapshot.report_drift(
			self as GameplayAbility, current_spec.definition)

	var cost: AbilityCommitPreflight = check_cost()
	result.resolved_cost = cost.resolved_cost
	if not result.transaction.is_current(self as GameplayAbility):
		_fail_commit(result, AbilityCommitResult.Status.ACTIVATION_CHANGED_DURING_COMMIT)
		return
	if not cost.is_ok():
		result.status = cost.as_commit_status()
		return

	var cooldown: AbilityCommitPreflight = check_cooldown()
	if not result.transaction.is_current(self as GameplayAbility):
		_fail_commit(result, AbilityCommitResult.Status.ACTIVATION_CHANGED_DURING_COMMIT)
		return
	if not cooldown.is_ok():
		result.status = cooldown.as_commit_status()
		return

	if not apply_cooldown(cooldown, result):
		return

	# Asked again, not trusted from a moment ago: every cooldown that just
	# started raised signals, and a listener is allowed to have spent the
	# resources this is about to take.
	var again: AbilityCommitPreflight = check_cost()
	if not result.transaction.is_current(self as GameplayAbility):
		_fail_commit(result, AbilityCommitResult.Status.ACTIVATION_CHANGED_DURING_COMMIT)
		return
	result.resolved_cost = again.resolved_cost
	if not again.is_ok():
		_fail_commit(result, AbilityCommitResult.Status.RESOURCES_CHANGED_DURING_COMMIT)
		return

	if not apply_cost(again, result):
		return

	if not result.transaction.is_current(self as GameplayAbility):
		_fail_commit(result, AbilityCommitResult.Status.ACTIVATION_CHANGED_DURING_COMMIT)
		return
	_committed = true
	result.status = AbilityCommitResult.Status.SUCCESS


## Notify the owning grant of a completed commit attempt.
func _announce_commit(result: AbilityCommitResult) -> void:
	if owner_asc == null or current_spec == null:
		return
	GodotAbilityActivationPublication.committed(owner_asc, current_spec.handle, result)


## Restore recorded values instead of applying a second gameplay effect.
func _roll_back(result: AbilityCommitResult) -> bool:
	if not result.transaction.undo():
		return false
	result.applied_cooldowns.clear()
	result.applied_cost = null
	return true
