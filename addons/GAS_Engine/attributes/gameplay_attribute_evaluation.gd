## Attribute storage, ordered contributions, aggregate reads and preflight.
## @meta_addon: GAS_Engine
## @meta_author: MaliciaInc
## @meta_license: GAS_Engine Community Use License 1.0
@abstract
class_name GameplayAttributeEvaluation extends RefCounted



## The node handed to `post_attribute_change`, normally the ASC.
var owner_node: Node = null
var compatibility_profile: GameplayCompatibilityProfile = null

var _index: GameplayAttributeIndex = GameplayAttributeIndex.new()
var _contributions: GameplayAttributeContributions = GameplayAttributeContributions.new()


#region Sets and lookup

## Adopt only the arriving set; existing values and contributions remain untouched.
func adopt_attribute_set(authored: AttributeSet, isolate: bool) -> AttributeSet:
	if authored == null:
		return null
	var taken: AttributeSet = (
		authored.duplicate(true) as AttributeSet if isolate else authored
	)
	_index.adopt(taken)
	_seed_only(taken)
	return taken


## Let go of one set. False when this runtime is not holding it.
##
## Nothing else is touched, which is the contract: the attributes that stay
## keep the values they had, contributions and all.
func release_attribute_set(taken: AttributeSet) -> bool:
	return _index.release(taken)


## Seed the attributes one set declares, and no others.
func _seed_only(taken: AttributeSet) -> void:
	for name: StringName in taken.get_attribute_names():
		var attribute: AttributeData = taken.attribute_named(name)
		if attribute == null:
			continue
		_seed_attribute(name, attribute)


## Both initial population and incremental adoption use the same diagnostic
## and seed rule. Preserve the exact message and repair before current.
func _seed_attribute(name: StringName, attribute: AttributeData) -> void:
	if not is_finite(attribute.base_value):
		push_error("GAS_Engine: attribute '" + String(name) + "' has a non-finite base value.")
		attribute.base_value = 0.0
	attribute.current_value = attribute.base_value


## The set that declares an attribute, or null.
func find_set(attribute_name: StringName) -> AttributeSet:
	return _index.declaring(attribute_name)


## Whether more than one set on this entity declares that attribute.
##
## The question a bare name cannot survive: two sets that both declare `health`
## make `health` mean two different values, and picking whichever was walked
## into first is an answer that changes with the order somebody listed them in.
func is_ambiguous(attribute_name: StringName) -> bool:
	return _index.is_ambiguous(attribute_name)


## The first of these names this entity cannot uniquely address.
##
## Empty when every one of them means exactly one attribute, which is every
## entity carrying one set and most carrying two.
func first_ambiguous(names: Array[StringName]) -> StringName:
	for attribute_name: StringName in names:
		if is_ambiguous(attribute_name):
			return attribute_name
	return &""


## The set a reference names, or null when nothing answers to it.
func find_set_by_ref(reference: GameplayAttributeRef) -> AttributeSet:
	return GameplayAttributeLookup.set_for(_index.held(), reference)


## The attribute a reference names, or null.
func find_by_ref(reference: GameplayAttributeRef) -> AttributeData:
	return GameplayAttributeLookup.attribute_for(_index.held(), reference)


## The attribute itself, or null when no set declares it.
func find(attribute_name: StringName) -> AttributeData:
	return _index.storage(attribute_name)


func storage_snapshot() -> Dictionary[StringName, AttributeData]:
	return _index.storage_snapshot()


func has(attribute_name: StringName) -> bool:
	return find(attribute_name) != null


func get_base_value(attribute_name: StringName) -> float:
	var attribute: AttributeData = find(attribute_name)
	return attribute.base_value if attribute != null else 0.0


func get_current_value(attribute_name: StringName) -> float:
	var attribute: AttributeData = find(attribute_name)
	return attribute.current_value if attribute != null else 0.0

## Every attribute name across every set, for a full recomposition.
func all_attribute_names() -> Array[StringName]:
	return _index.names()
#endregion


#region Contributions
func add_contributions(new_contributions: Array[AttributeModifierContribution]) -> void:
	_contributions.add(new_contributions)


## Drop every contribution belonging to one application. Removal is by
## application order rather than by object identity so a caller cannot leave a
## stale contribution behind by holding a different array.
func remove_contributions_of(application_order: int) -> void:
	_contributions.remove_of(application_order)


func clear_contributions() -> void:
	_contributions.clear()


func contribution_count() -> int:
	return _contributions.count()


func contributions_for(attribute_name: StringName) -> Array[AttributeModifierContribution]:
	return _contributions.copy_for(attribute_name)
#endregion


#region Evaluation
## Compose one attribute from its base and its active contributions.
##
## Pure: reads state, writes none. `recompose` is what turns this into a value.
func evaluate(
	attribute_name: StringName, staged: AttributeBaseMutation = null,
	additional: Array[AttributeModifierContribution] = [], excluded_order: int = -1
) -> AttributeEvaluationResult:
	var result: AttributeEvaluationResult = AttributeEvaluationResult.new()

	var attribute_set: AttributeSet = find_set(attribute_name)
	if attribute_set == null:
		result.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
		return result

	var attribute: AttributeData = attribute_set.attribute_named(attribute_name)
	var base: float = attribute.base_value if staged == null else staged.committed_base_value
	var composed: float = _compose_from(base, attribute_name, result, _contributions.projected(attribute_name, additional, excluded_order))
	if not result.is_ok():
		return result

	result.raw_value = composed
	var clamped: float = attribute_set.pre_attribute_change(attribute_name, composed)
	if not is_finite(clamped):
		result.status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
		return result

	result.final_value = clamped
	return result


## What this attribute would read if only the first channels had run.
##
## Only the channel-folded profile has channels at all: the native one is a single pass,
## so every channel ceiling answers the whole composition there. That is the
## honest answer rather than a refusal - a project on the native profile
## asking this is asking what the attribute is, and that is what it gets. A
## reference, when given, says which set's attribute it is.
func value_up_to_channel(attribute_name: StringName, through_channel: int, reference: GameplayAttributeRef = null) -> float:
	var attribute: AttributeData = find(attribute_name) if reference == null else find_by_ref(reference)
	if attribute == null:
		return 0.0
	var reading: AttributeEvaluationResult = AttributeEvaluationResult.new()
	return _compose_from(
		attribute.base_value,
		attribute_name,
		reading,
		_contributions.standing(attribute_name),
		through_channel
	)


## How several contributions of one kind combine on this attribute, as the
## set that declares it says. ALL for an attribute nobody declares, which is
## what an empty aggregate composes to anyway.
func policy_for(attribute_name: StringName) -> AttributeSet.AggregatorPolicy:
	var declaring: AttributeSet = find_set(attribute_name)
	if declaring == null:
		return AttributeSet.AggregatorPolicy.ALL
	return declaring.aggregator_policy(attribute_name)


## Apply the canonical order to one attribute. Writes failure into `result`.
func _compose_from(
	base: float,
	attribute_name: StringName,
	result: AttributeEvaluationResult,
	contributions: Array[AttributeModifierContribution],
	through_channel: int = AttributeAggregateMath.CHANNELS - 1
) -> float:
	var folded: AttributeAggregateMath.Composed = _fold(
		base, attribute_name, contributions, policy_for(attribute_name), through_channel
	)
	if not folded.is_ok():
		result.status = folded.status
		return 0.0

	result.winning_override_application_order = folded.winning_override_application_order
	result.winning_override_modifier_index = folded.winning_override_modifier_index
	return folded.value


## Either arithmetic, asked of one attribute's contributions.
##
## The policy is asked of the set that declares the attribute and handed in:
## the arithmetic knows nothing about sets, and an aggregate that went looking
## for one would answer differently depending on who called it.
func _fold(
	base: float,
	attribute_name: StringName,
	contributions: Array[AttributeModifierContribution],
	policy: AttributeSet.AggregatorPolicy,
	through_channel: int = AttributeAggregateMath.CHANNELS - 1
) -> AttributeAggregateMath.Composed:
	if _uses_channel_folded_algebra():
		return AttributeAggregateMath.channel_folded(
			base, attribute_name, contributions, through_channel, policy
		)
	return AttributeAggregateMath.godot_native(base, attribute_name, contributions, policy)


## Which arithmetic this entity's attributes are composed by.
##
## Asked of the component rather than decided here, and asked every time rather
## than cached: the profile is data somebody can change, and an aggregate that
## remembered the answer would keep composing by the old rules until something
## else happened to invalidate it.
func _uses_channel_folded_algebra() -> bool:
	return compatibility_profile != null and compatibility_profile.is_channel_folded()


## Pure aggregate preflight. It never publishes or temporarily installs the
## candidate contributions in the live runtime.
##
## Composed per attribute from that attribute's own standing contributions and
## the candidates about it, in that order - the same order a copy of every
## contribution on the entity used to be read in, without copying the ones the
## fold was always going to skip.
func validate_additional_contributions(
	additional: Array[AttributeModifierContribution]
) -> AttributeAggregateValidationResult:
	var validation: AttributeAggregateValidationResult = (
		AttributeAggregateValidationResult.new()
	)
	if additional.is_empty():
		return validation

	var affected: Array[StringName] = []
	for contribution: AttributeModifierContribution in additional:
		if (
			contribution != null
			and contribution.attribute_name != &""
			and not affected.has(contribution.attribute_name)
		):
			affected.append(contribution.attribute_name)

	for attribute_name: StringName in affected:
		var attribute_set: AttributeSet = find_set(attribute_name)
		if attribute_set == null:
			validation.status = AttributeEvaluationResult.Status.ATTRIBUTE_NOT_FOUND
			validation.attribute_name = attribute_name
			return validation

		var attribute: AttributeData = attribute_set.attribute_named(attribute_name)
		var evaluated: AttributeEvaluationResult = AttributeEvaluationResult.new()
		var raw: float = _compose_from(
			attribute.base_value,
			attribute_name,
			evaluated,
			_contributions.with_candidates(attribute_name, additional)
		)
		if not evaluated.is_ok():
			validation.status = evaluated.status
			validation.attribute_name = attribute_name
			return validation

		var clamped: float = attribute_set.pre_attribute_change(attribute_name, raw)
		if not is_finite(clamped):
			validation.status = AttributeEvaluationResult.Status.NON_FINITE_VALUE
			validation.attribute_name = attribute_name
			return validation

	return validation
#endregion
