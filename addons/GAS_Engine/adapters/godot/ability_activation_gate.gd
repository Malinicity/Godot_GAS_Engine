## Evaluates activation eligibility without retaining its coordinator.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name AbilityActivationGate extends RefCounted

var owner_asc: AbilitySystemComponent = null
var tags: GameplayTagRuntime = null
var queries: AbilityQueryRuntime = null
var tag_semantics: AbilityTagSemanticsRuntime = null


func activation_error(spec: GameplayAbilitySpec) -> GameplayAbilityActivationVerdict.Code:
	if spec == null or spec.definition == null:
		return GameplayAbilityActivationVerdict.Code.INTERNAL_ERROR
	if spec.pending_remove:
		return GameplayAbilityActivationVerdict.Code.PENDING_REMOVAL
	# Before cost and cooldown: a caller told "you cannot afford it" while a
	# cutscene is what is really stopping them would go and find the money.
	if queries.blocked_externally(spec):
		return GameplayAbilityActivationVerdict.Code.BLOCKED_EXTERNALLY
	# PER_EXECUTION keeps per_actor_instance null by construction, never refused here.
	var instance: GameplayAbility = spec.per_actor_instance
	if (
		instance != null
		and (instance.is_lifecycle_busy() or (instance.is_active and not spec.definition.retrigger_while_active))
	):
		return GameplayAbilityActivationVerdict.Code.ALREADY_ACTIVE
	if GameplayTagQuery.matches_configured(spec.definition.activation_blocked_query, tags):
		return GameplayAbilityActivationVerdict.Code.BLOCKED_TAG
	if AbilityCooldownRuntime.gates(spec, tags):
		return GameplayAbilityActivationVerdict.Code.ON_COOLDOWN
	var required: GameplayTagQuery = spec.definition.activation_required_query
	if required != null and not required.is_empty() and not required.matches_runtime(tags):
		return GameplayAbilityActivationVerdict.Code.MISSING_TAG
	if tag_semantics.blocked_by_active_ability(spec):
		return GameplayAbilityActivationVerdict.Code.BLOCKED_BY_ACTIVE_ABILITY
	# After the ability's own declaration, never instead of it: the table adds
	# restrictions and can never turn a refusal into an allow.
	var by_relationship: GameplayAbilityActivationVerdict.Code = _relationship_refusal(spec)
	if by_relationship != GameplayAbilityActivationVerdict.Code.NONE:
		return by_relationship
	if owner_asc != null and not spec.definition.costs.is_empty():
		# The same resolver commit_ability() uses - never disagrees.
		var resolved: GameplayResolvedCost = GameplayAbilityCostResolver.resolve(
			spec.definition.costs, owner_asc, spec.level
		)
		if resolved.status == GameplayResolvedCost.Status.INSUFFICIENT_RESOURCES:
			return GameplayAbilityActivationVerdict.Code.INSUFFICIENT_RESOURCES
		if resolved.status != GameplayResolvedCost.Status.OK:
			return GameplayAbilityActivationVerdict.Code.INTERNAL_ERROR
	return GameplayAbilityActivationVerdict.Code.NONE


func _relationship_refusal(spec: GameplayAbilitySpec) -> GameplayAbilityActivationVerdict.Code:
	if owner_asc == null or owner_asc.ability_tag_relationships == null:
		return GameplayAbilityActivationVerdict.Code.NONE
	return owner_asc.ability_tag_relationships.verdict_for(
		AbilityTagSemanticsRuntime.effective_ability_tags(spec), tags
	)


func source_gate_error(
	spec: GameplayAbilitySpec, event: GameplayEventData
) -> GameplayAbilityActivationVerdict.Code:
	if spec == null or spec.definition == null or event == null:
		return GameplayAbilityActivationVerdict.Code.NONE
	var blocked: GameplayTagQuery = spec.definition.source_blocked_query
	var required: GameplayTagQuery = spec.definition.source_required_query
	var carried: Array[StringName] = event.instigator_tags
	if blocked != null and not blocked.is_empty() and blocked.matches_tags(carried):
		return GameplayAbilityActivationVerdict.Code.BLOCKED_TAG
	if required != null and not required.is_empty() and not required.matches_tags(carried):
		return GameplayAbilityActivationVerdict.Code.MISSING_TAG
	return GameplayAbilityActivationVerdict.Code.NONE
