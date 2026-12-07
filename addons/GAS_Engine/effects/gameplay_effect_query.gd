## A declarative filter over an ASC's active effects: every field configured
## is AND'd together, and an empty query matches everything.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectQuery extends Resource

enum InhibitionFilter {
	ANY,
	ACTIVE_ONLY,
	INHIBITED_ONLY,
}

@export var effect_definition: GameplayEffect = null
@export var asset_tags: GameplayTagQuery = null
@export var granted_tags: GameplayTagQuery = null
@export var source_tags: GameplayTagQuery = null
@export var target_tags: GameplayTagQuery = null
@export var modified_attribute: StringName = &""
@export var inhibition: GameplayEffectQuery.InhibitionFilter = InhibitionFilter.ANY

## Filters by who caused the application. Runtime-only: never authored on
## the Resource, set by whoever builds the query at the call site.
var source: Node = null


## The fields `_matches_common` needs, read off either an ActiveGameplayEffect
## or an incoming spec - one object so the two callers stay under the
## parameter-count limit instead of forwarding five loose values each.
class _MatchSubject:
	var effect_def: GameplayEffect
	var definition: GameplayEffectLifetimeDefinition
	var instigator: Node
	var asset_tags: Array[StringName]
	var granted_tags: Array[StringName]
	var source_tags: Array[StringName]


func is_empty() -> bool:
	return (
		effect_definition == null
		and (asset_tags == null or asset_tags.is_empty())
		and (granted_tags == null or granted_tags.is_empty())
		and (source_tags == null or source_tags.is_empty())
		and (target_tags == null or target_tags.is_empty())
		and modified_attribute == &""
		and inhibition == InhibitionFilter.ANY
		and source == null
	)


## `target_asc` is the ASC `active` actually lives on - needed because an
## ActiveGameplayEffect has no back-reference to its own owner, and
## target_tags must read that owner's tags live, not a snapshot.
func matches(active: ActiveGameplayEffect, target_asc: AbilitySystemComponent) -> bool:
	return matches_with_tags(active, target_asc.tags if target_asc != null else null)


func matches_with_tags(active: ActiveGameplayEffect, held: GameplayTagRuntime) -> bool:
	if active == null or active.spec == null or active.get_effect_def() == null:
		return false
	if inhibition == InhibitionFilter.ACTIVE_ONLY and active.inhibited:
		return false
	if inhibition == InhibitionFilter.INHIBITED_ONLY and not active.inhibited:
		return false
	var subject: _MatchSubject = _MatchSubject.new()
	subject.effect_def = active.get_effect_def()
	subject.definition = active.spec.lifetime_definition()
	subject.instigator = active.get_instigator()
	subject.asset_tags = active.spec.get_asset_tags()
	subject.granted_tags = active.granted_tags
	subject.source_tags = active.spec.source_tags_snapshot
	return _matches_common(subject, held)


## For immunity: matches an incoming, not-yet-active spec against the same
## AND'd fields as `matches()`, read straight off the spec since it has no
## ActiveGameplayEffect yet. `inhibition` never applies to an incoming spec.
func matches_incoming(spec: GameplayEffectSpec, target_asc: AbilitySystemComponent) -> bool:
	return matches_incoming_with_tags(spec, target_asc.tags if target_asc != null else null)


func matches_incoming_with_tags(spec: GameplayEffectSpec, held: GameplayTagRuntime) -> bool:
	if spec == null or spec.effect_def == null:
		return false
	var subject: _MatchSubject = _MatchSubject.new()
	subject.effect_def = spec.effect_def
	subject.definition = spec.lifetime_definition()
	subject.instigator = spec.context.instigator if spec.context != null else null
	subject.asset_tags = spec.get_asset_tags()
	subject.granted_tags = spec.get_granted_tags()
	subject.source_tags = spec.source_tags_snapshot
	return _matches_common(subject, held)


func _matches_common(subject: _MatchSubject, held: GameplayTagRuntime) -> bool:
	if effect_definition != null and subject.effect_def != effect_definition:
		return false
	if source != null and subject.instigator != source:
		return false
	if asset_tags != null and not asset_tags.matches_tags(subject.asset_tags):
		return false
	if granted_tags != null and not granted_tags.matches_tags(subject.granted_tags):
		return false
	if source_tags != null and not source_tags.matches_tags(subject.source_tags):
		return false
	if target_tags != null and held != null and not target_tags.matches_runtime(held):
		return false
	if modified_attribute != &"" and not _modifies_attribute(subject.definition, modified_attribute):
		return false
	return true


## True if `attribute_name` is written by a standard modifier or is declared
## as an execution's output. Advisory metadata only - an execution with no
## declared outputs is never run just to find out what it might change.
static func _modifies_attribute(definition: GameplayEffectLifetimeDefinition, attribute_name: StringName) -> bool:
	for index: int in definition.modifier_count():
		var modifier: GameplayEffectModifier = definition.modifier_at(index)
		if modifier != null and modifier.resolved_attribute_name() == attribute_name:
			return true
	for execution: GameplayExecutionCalculation in definition.execution_slots():
		if execution != null and execution.declared_output_attributes().has(attribute_name):
			return true
	return false


## Effect and source references remain identity filters. Only built-in query
## data has a value comparison; arbitrary custom predicates are opaque.
static func same_definition(left: GameplayEffectQuery, right: GameplayEffectQuery) -> bool:
	if left == right:
		return true
	if left == null or right == null:
		return false
	var script: Script = left.get_script() as Script
	if script == null or script.get_global_name() != &"GameplayEffectQuery" or right.get_script() != script:
		return false
	return (
		left.effect_definition == right.effect_definition and left.source == right.source
		and left.modified_attribute == right.modified_attribute and left.inhibition == right.inhibition
		and GameplayTagQuery.same_definition(left.asset_tags, right.asset_tags)
		and GameplayTagQuery.same_definition(left.granted_tags, right.granted_tags)
		and GameplayTagQuery.same_definition(left.source_tags, right.source_tags)
		and GameplayTagQuery.same_definition(left.target_tags, right.target_tags)
	)
