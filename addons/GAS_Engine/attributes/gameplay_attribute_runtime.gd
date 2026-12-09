## The attribute aggregator: lookup, base mutation and recomposition.
##
## This is the authority for the canonical formula and nothing else may implement it:
##
##     current = ((base + sum(ADD)) * product(MULTIPLY)) / product(DIVIDE)
##
## then the last applicable OVERRIDE, then `pre_attribute_change`. Base 10 with
## +10 and x2 is 40, not 30.
##
## Recomposition recomputes from scratch every time. Upstream applied a flat
## delta per modifier and reversed it on removal, which is order-dependent and
## unrecoverable: removing +20 while x1.5 and x2 are still active cannot be
## expressed as one delta. Recomputing has no such failure mode - there is no
## history to get wrong.
##
## This class emits nothing. It returns results and the ASC facade emits from
## them, so a caller cannot be surprised by a signal fired inside a query.
##
## Which set declares what is kept by GameplayAttributeIndex, and the standing
## contributions by GameplayAttributeContributions. This is what composes one
## from the other.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAttributeRuntime extends GameplayAttributeEvaluation

## Adopt an independent array; optionally isolate authored storage, preserving null slots.
## Reassignment reinitializes the runtime so code-first actor construction remains supported.
func set_attribute_sets(sets: Array[AttributeSet], isolate: bool) -> void:
	var taken: Array[AttributeSet] = []
	for authored: AttributeSet in sets:
		if isolate and authored != null:
			taken.append(authored.duplicate(true) as AttributeSet)
		else:
			taken.append(authored)
	_index.hold(taken)
	initialize()

## Stage and validate a single authoritative reading before writing either axis.
func apply_replicated_attribute(
	attribute_name: StringName, has_base: bool, new_base: float, has_current: bool, new_current: float
) -> AttributeMutationResult:
	var mutation: AttributeMutationResult = AttributeMutationResult.new()
	mutation.attribute_name = attribute_name
	var attribute: AttributeData = find(attribute_name)
	if attribute == null:
		mutation.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
		return mutation
	if (has_base and not is_finite(new_base)) or (has_current and not is_finite(new_current)):
		mutation.status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
		return mutation
	var revision: int = attribute.base_revision()
	var current_revision: int = attribute.current_revision()
	var old_current: float = attribute.current_value
	var staged: AttributeBaseMutation = stage_base_write(attribute_name, new_base) if has_base else null
	if has_base and staged == null:
		mutation.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
		return mutation
	if has_base and not has_current:
		var evaluation: AttributeEvaluationResult = evaluate(attribute_name, staged)
		if not evaluation.is_ok():
			mutation.status = evaluation.status
			return mutation
		new_current = evaluation.final_value
	if find(attribute_name) != attribute or revision != attribute.base_revision() or current_revision != attribute.current_revision():
		mutation.status = AttributeEvaluationResult.Status.INVALID_OPERATION
		return mutation
	if has_base:
		mutation = commit_base_write(staged)
		if not mutation.is_ok():
			return mutation
	if has_base or has_current:
		attribute.invalidate_base_receipts()
		attribute.write_current_from_replication(new_current)
	mutation.old_current_value = old_current
	mutation.new_current_value = attribute.current_value
	mutation.current_changed = not is_equal_approx(old_current, attribute.current_value)
	return mutation

#region Recomposition
## The values a mutation started from, recorded before anything is written.
func _snapshot(mutation: AttributeMutationResult, attribute: AttributeData) -> void:
	mutation.old_base_value = attribute.base_value
	mutation.new_base_value = attribute.base_value
	mutation.old_current_value = attribute.current_value
	mutation.new_current_value = attribute.current_value


## Recompute one attribute's current value and write it.
##
## Returns what happened. The caller emits from the result; this never emits,
## so a query and a notification can never interleave.
func recompose(attribute_name: StringName) -> AttributeMutationResult:
	var attribute_set: AttributeSet = find_set(attribute_name)
	if attribute_set == null:
		var missing: AttributeMutationResult = AttributeMutationResult.new()
		missing.attribute_name = attribute_name
		missing.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
		return missing
	return _recompose_in(attribute_set, attribute_name, true)


## Recompose every attribute. Used after a base write or an effect change, since
## one attribute's clamp may depend on another's value.
##
## Reports only what moved or failed, and builds a result only for those: one
## per attribute, most of them thrown straight away, was a third of what a
## recomposition cost.
func dependent_bounds() -> Dictionary[StringName, StringName]:
	return _index.dependent_bounds()


func has_dependent_bounds() -> bool:
	return _index.has_dependent_bounds()


func recompose_all(provisional: bool = false) -> Array[AttributeMutationResult]:
	if has_dependent_bounds():
		return GameplayAttributeDependencyPlan.recompose(self, provisional)
	var results: Array[AttributeMutationResult] = []
	for attribute_name: StringName in _index.listed():
		var attribute_set: AttributeSet = find_set(attribute_name)
		if attribute_set == null:
			continue
		var mutation: AttributeMutationResult = _recompose_in(attribute_set, attribute_name, false)
		if mutation != null:
			results.append(mutation)
	return results


## Return a mutation for changes/failures or whenever the caller requests one.
## Snapshot before the clamp; refuse to overwrite a newer or replaced storage.
func _recompose_in(
	attribute_set: AttributeSet, attribute_name: StringName, always: bool
) -> AttributeMutationResult:
	var attribute: AttributeData = attribute_set.attribute_named(attribute_name)
	var base_before: float = attribute.base_value
	var current_before: float = attribute.current_value
	var base_revision: int = attribute.base_revision()
	var current_revision: int = attribute.current_revision()

	var contributions: Array[AttributeModifierContribution] = _contributions.standing(attribute_name)
	var status: AttributeEvaluationResult.Status = AttributeEvaluationResult.Status.OK
	var unclamped: float = base_before
	if contributions.is_empty():
		# Both arithmetics fold an empty list to the base itself, and refuse a
		# base that is not finite. Asking them anyway was most of what
		# recomposing an untouched attribute cost - one call and one result for
		# the native profile, ten of each for the channel-folded one - and an
		# untouched attribute is what most attributes are, most of the time.
		if not is_finite(base_before):
			status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
	else:
		var folded: AttributeAggregateMath.Composed = _fold(
			base_before, attribute_name, contributions, attribute_set.aggregator_policy(attribute_name)
		)
		status = folded.status
		unclamped = folded.value

	var clamped: float = 0.0
	if status == AttributeEvaluationResult.Status.OK:
		clamped = attribute_set.pre_attribute_change(attribute_name, unclamped)
		if not is_finite(clamped):
			status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
	if find(attribute_name) != attribute or attribute.base_revision() != base_revision or attribute.current_revision() != current_revision:
		status = AttributeEvaluationResult.Status.INVALID_OPERATION
	var composed: bool = status == AttributeEvaluationResult.Status.OK
	var moved: bool = composed and not is_equal_approx(clamped, current_before)
	if composed and not moved and not always:
		return null

	var mutation: AttributeMutationResult = AttributeMutationResult.new()
	mutation.attribute_name = attribute_name
	mutation.old_base_value = base_before
	mutation.new_base_value = base_before
	mutation.old_current_value = current_before
	mutation.new_current_value = current_before
	if not composed:
		mutation.status = status
		return mutation
	if moved:
		attribute.current_value = clamped
		mutation.new_current_value = clamped
		mutation.current_changed = true
	return mutation
#endregion


#region Bootstrap
## Deterministic attribute bootstrap.
##
## Lives here rather than on the ASC because attribute authority is this
## class: the facade should not be able to seed a value the aggregator did not
## sanction.
##
## A Resource authored with `base_value = 100` and a stale `current_value = 0`
## must come up at 100/100. The order matters: every base is validated and
## staged before any is written, so a set whose clamp reads a sibling sees a
## complete picture rather than a half-updated one.
##
## No `attribute_changed` is emitted here. This is bootstrap, not gameplay, and
## a UI connecting in `_ready` would otherwise receive a burst of changes for
## values that were never any different.
func initialize() -> void:
	var names: Array[StringName] = all_attribute_names()

	for name: StringName in names:
		var attribute: AttributeData = find(name)
		if not is_finite(attribute.base_value):
			push_error("GAS_Engine: attribute '" + String(name) + "' has a non-finite base value.")
			attribute.base_value = 0.0
		# Seed current so a dependent clamp can observe a complete set.
		attribute.current_value = attribute.base_value

	var staged: Array[AttributeBaseMutation] = []
	for name: StringName in names:
		var mutation: AttributeBaseMutation = stage_base_write(
			name, get_base_value(name)
		)
		if mutation != null:
			staged.append(mutation)

	for mutation: AttributeBaseMutation in staged:
		commit_base_write(mutation)

	for name: StringName in names:
		find(name).current_value = get_base_value(name)

	# Recompose against whatever contributions already exist, silently.
	recompose_all()
#endregion


#region Base mutation
## Stage a base write without applying it.
##
## Staging is what makes a multi-attribute effect atomic: the caller collects
## every mutation, and only commits when all of them are OK.
func stage_base_write(attribute_name: StringName, requested: float) -> AttributeBaseMutation:
	var attribute_set: AttributeSet = find_set(attribute_name)
	if attribute_set == null:
		return null
	var fence: GameplayAttributeWriteFence = GameplayAttributeWriteFence.capture(self)
	var staged: AttributeBaseMutation = _stage_clamped(attribute_set, attribute_name, requested)
	return staged if fence.unchanged(self) else null


## The clamp core both stage_base_write and stage_gameplay_effect_base_write
## use, so pre_attribute_base_change runs identically for a plain write and
## an effect-driven one - only the execute-hook wrapping around it differs.
func _stage_clamped(
	attribute_set: AttributeSet, attribute_name: StringName, requested: float
) -> AttributeBaseMutation:
	var attribute: AttributeData = attribute_set.attribute_named(attribute_name)
	var staged: AttributeBaseMutation = AttributeBaseMutation.new()
	staged.attribute_name = attribute_name
	staged.old_base_value = attribute.base_value
	staged.storage = attribute
	staged.storage_revision = attribute.base_revision()
	staged.requested_base_value = requested
	staged.committed_base_value = attribute_set.pre_attribute_base_change(attribute_name, requested)
	return staged


## Effect-aware base write: runs pre_gameplay_effect_execute before the same
## clamp core stage_base_write uses. Null means the pre hook rejected (or the
## attribute has no owning set) - either way nothing was staged, so the
## caller's evaluation fails atomically before any commit exists to undo.
func stage_gameplay_effect_base_write(data: GameplayEffectExecuteData) -> AttributeBaseMutation:
	var attribute_set: AttributeSet = find_set(data.attribute_name)
	if attribute_set == null:
		return null

	var fence: GameplayAttributeWriteFence = GameplayAttributeWriteFence.capture(self)
	data.old_base = attribute_set.attribute_named(data.attribute_name).base_value
	if not attribute_set.pre_gameplay_effect_execute(data):
		return null
	if not fence.unchanged(self):
		return null
	if not is_finite(data.proposed_base):
		return null

	var staged: AttributeBaseMutation = _stage_clamped(attribute_set, data.attribute_name, data.proposed_base)
	if not fence.unchanged(self):
		return null
	staged.execute_data = data
	data.committed_base = staged.committed_base_value
	return staged


## Write one staged base value. Returns what happened; recomposition is the
## caller's next step, because it must happen once after the whole batch rather
## than once per attribute.
func commit_base_write(staged: AttributeBaseMutation) -> AttributeMutationResult:
	var mutation: AttributeMutationResult = AttributeMutationResult.new()
	mutation.attribute_name = staged.attribute_name

	var attribute: AttributeData = find(staged.attribute_name)
	if attribute == null:
		mutation.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
		return mutation

	if not staged.still_matches(attribute):
		mutation.status = AttributeEvaluationResult.Status.INVALID_OPERATION
		return mutation
	if not is_finite(staged.committed_base_value):
		mutation.status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
		return mutation

	_snapshot(mutation, attribute)
	mutation.requested_base_value = staged.requested_base_value
	mutation.was_clamped = not is_equal_approx(
		staged.committed_base_value, staged.requested_base_value
	)

	if is_equal_approx(staged.committed_base_value, attribute.base_value):
		return mutation

	attribute.base_value = staged.committed_base_value
	mutation.new_base_value = staged.committed_base_value
	mutation.base_changed = true
	return mutation


## Notify the owning set that a current value moved. Separate from the write so
## the dependent-attribute hook runs after every value in a batch has settled.
func notify_current_changed(
	attribute_name: StringName, old_value: float, new_value: float
) -> void:
	var attribute_set: AttributeSet = find_set(attribute_name)
	if attribute_set == null:
		return
	attribute_set.post_attribute_change(owner_node, attribute_name, old_value, new_value)


## Fire post_gameplay_effect_execute for one already-committed effect-driven
## mutation. Never called for a mutation nothing actually committed - see
## GameplayEffectRuntime.notify_execute_hooks, the one caller.
func notify_gameplay_effect_execute(data: GameplayEffectExecuteData) -> void:
	var attribute_set: AttributeSet = find_set(data.attribute_name)
	if attribute_set == null:
		return
	attribute_set.post_gameplay_effect_execute(data)
	_clear_meta(data.attribute_name)


## Return a meta attribute to zero, now that the set has read it.
##
## Here rather than in each execution, and after the hook rather than before:
## the hook is the one thing entitled to read the number, and an execution
## that cleared up after itself would be one place per calculation to forget
## to. An attribute that is not meta is left exactly as it was.
func _clear_meta(attribute_name: StringName) -> void:
	var attribute: AttributeData = find(attribute_name)
	if attribute == null or not attribute.is_meta:
		return
	attribute.base_value = 0.0
	attribute.current_value = 0.0
#endregion
