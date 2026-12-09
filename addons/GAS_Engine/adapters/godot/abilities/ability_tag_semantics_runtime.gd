## Task 15's complete tag semantics: effective tags, cancel/block matching
## between abilities and against block-carrying active effects, and
## activation-owned tag refcounting.
##
## Split out of AbilityRuntime the same way AbilityInstancingRuntime/
## AbilityTaskRuntime are: a focused collaborator, composed into the parent
## rather than folded inside it.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name AbilityTagSemanticsRuntime extends RefCounted

var rules: GameplayAbilityRulePort = null
var effects: GameplayEffectActiveRegistry = null
var registry: GameplayAbilityGrantRegistry = null


#region Effective tags
## The one place ability_tags + spec.dynamic_tags are combined - the gate,
## cancel matching, and block matching all ask this instead of each keeping
## its own copy.
static func effective_ability_tags(spec: GameplayAbilitySpec) -> Array[StringName]:
	var result: Array[StringName] = []
	if spec == null:
		return result
	if spec.definition != null:
		result.append_array(spec.definition.ability_tags)
	result.append_array(spec.dynamic_tags)
	return result


## Shared observer filter for start/end notifications. A query takes priority
## over a handle, exactly as both typed task contracts already specified.
static func matches_observed_grant(
	target: AbilitySystemComponent, handle: GameplayAbilityHandle,
	watched: GameplayAbilityHandle, query: GameplayTagQuery
) -> bool:
	if query != null:
		var spec: GameplayAbilitySpec = target.ability_runtime.get_spec(handle)
		return query.matches_tags(effective_ability_tags(spec))
	return watched != null and handle != null and handle.same_as(watched)
#endregion


#region Block
## True while `spec` is blocked by another granted spec's own
## block_abilities_query (active_count > 0), or by an uninhibited active
## effect's GameplayEffectBlockAbilityTagsComponent query.
func blocked_by_active_ability(spec: GameplayAbilitySpec) -> bool:
	var candidate_tags: Array[StringName] = effective_ability_tags(spec)
	for other: GameplayAbilitySpec in GameplayAbilitySpec.snapshot_from(registry):
		if other == spec or other.active_count <= 0 or other.definition == null:
			continue
		var query: GameplayTagQuery = other.definition.block_abilities_query
		if query != null and not query.is_empty() and query.matches_tags(candidate_tags):
			return true
		# And whatever the component's table says about the kind of thing that
		# is running, which is a rule neither ability had to be written with.
		for from_table: GameplayTagQuery in _rows_about(other, true):
			if from_table.matches_tags(candidate_tags):
				return true
	if effects == null:
		return false
	for active: ActiveGameplayEffect in effects.snapshot():
		if active.inhibited:
			continue
		var block_query: GameplayTagQuery = active.lifetime_definition().block_query()
		if block_query != null and not block_query.is_empty() and block_query.matches_tags(candidate_tags):
			return true
	return false
#endregion


#region Cancel
## Aborts every running instance of every granted spec (other than
## `excluding`) whose effective tags match `query` - the one cancellation
## algorithm. GameplayEffectCancelAbilityTagsComponent, a successful
## activation's own cancel_abilities_query, and legacy cancel_with_tags all
## delegate here.
func cancel_matching_query(query: GameplayTagQuery, excluding: GameplayAbilitySpec = null) -> void:
	if query == null or query.is_empty():
		return
	for spec: GameplayAbilitySpec in GameplayAbilitySpec.snapshot_from(registry):
		if spec == excluding or spec.definition == null:
			continue
		if query.matches_tags(effective_ability_tags(spec)):
			_abort_every_instance(spec)


## Legacy convenience: any granted spec whose effective tags include one of
## `cancel_tags` is aborted. Built over cancel_matching_query() - no second
## cancellation algorithm.
func cancel_with_tags(cancel_tags: Array[StringName]) -> void:
	if cancel_tags.is_empty():
		return
	var expression: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
	expression.operator = GameplayTagQueryExpression.Operator.ANY
	expression.tags = cancel_tags
	var query: GameplayTagQuery = GameplayTagQuery.new()
	query.root = expression
	cancel_matching_query(query)


## Cancelling by tag asks each instance whether it may be cancelled.
##
## This is a request from somebody else's ability, not a teardown: an
## uninterruptible finisher is entitled to say no, and the cancel goes on to the
## next instance rather than being abandoned. A component being cleaned up does
## not come through here, and does not ask.
func _abort_every_instance(spec: GameplayAbilitySpec) -> void:
	var running: Array[GameplayAbility] = spec.active_instances.duplicate()
	if is_instance_valid(spec.per_actor_instance):
		running.append(spec.per_actor_instance)
	var identities: Array[int] = []
	for execution: GameplayAbility in running:
		identities.append(execution.activation_id if is_instance_valid(execution) else -1)
	for index: int in running.size():
		var execution: GameplayAbility = running[index]
		if is_instance_valid(execution) and execution.is_activation_current(identities[index]) and execution.is_cancellable() and is_instance_valid(execution) and execution.is_activation_current(identities[index]):
			execution.abort_ability(GameplayAbilityTask.CancelReason.CANCEL_TAG)


## Every other granted spec whose effective tags match `spec.definition`'s own
## cancel_abilities_query is cancelled - never `spec` itself unless
## allow_self_cancel.
func cancel_conflicting_abilities(spec: GameplayAbilitySpec) -> void:
	if spec == null or spec.definition == null:
		return
	var excluding: GameplayAbilitySpec = null if spec.definition.allow_self_cancel else spec
	var query: GameplayTagQuery = spec.definition.cancel_abilities_query
	if query != null and not query.is_empty():
		cancel_matching_query(query, excluding)
	# The table's rows are additional cancels, never fewer: they go through the
	# same algorithm and obey the same self-exclusion, so an ability cancelled
	# by a row is cancelled exactly the way one cancelled by an ability is.
	for from_table: GameplayTagQuery in _rows_about(spec, false):
		cancel_matching_query(from_table, excluding)


## What the component's relationship table says a spec of this kind blocks, or
## cancels. Empty when there is no table, which is the ordinary case.
func _rows_about(spec: GameplayAbilitySpec, blocking: bool) -> Array[GameplayTagQuery]:
	if rules == null or not rules.is_available():
		var empty: Array[GameplayTagQuery] = []
		return empty
	return rules.relationship_queries(effective_ability_tags(spec), blocking)
#endregion


#region Activation-owned tags
## Granted/retired once per definition, never once per PER_EXECUTION
## instance - `grant` is the caller's own active_count 0<->1 transition.
func set_activation_owned_tags(spec: GameplayAbilitySpec, grant: bool) -> void:
	if rules == null or spec == null or spec.definition == null:
		return
	var port: GameplayOwnedTagPort = rules
	if port.is_available():
		port.change_owned_tags(spec.definition.activation_owned_tags, grant)
#endregion
