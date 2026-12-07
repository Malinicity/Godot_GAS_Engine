## Captured active-effect lifecycle semantics. Source Resource identity remains
## on the spec. Custom callback objects are retained by identity, never cloned
## as if they were plain data; their ordered membership is captured once.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectLifetimeDefinition extends RefCounted

const TagQueryScript = preload("res://addons/GAS_Engine/gameplay_tag/gameplay_tag_query.gd")
const EffectQueryScript = preload("res://addons/GAS_Engine/effects/gameplay_effect_query.gd")

var _components: Array[GameplayEffectComponent] = []
var _asset_tags: Array[StringName] = []
var _granted_tags: Array[StringName] = []
var _ongoing: GameplayTagQuery = null
var _removal: GameplayTagQuery = null
var _block: GameplayTagQuery = null
var _immunity: GameplayEffectQuery = null
var _purge: GameplayEffectQuery = null
var _persistent: Array[GameplayCueBinding] = []
var _stack_type: GameplayEffect.StackingType
var _limit: int
var _deny_overflow: bool
var _clear_overflow: bool
var _overflow: Array[GameplayEffect] = []
var _duration_refresh: GameplayEffect.StackDurationRefreshPolicy
var _period_reset: GameplayEffect.StackPeriodResetPolicy
var _expiration: GameplayEffect.StackExpirationPolicy


func _init(effect: GameplayEffect) -> void:
	_components = effect.components.duplicate()
	_asset_tags = effect.get_asset_tags()
	_granted_tags = effect.get_granted_tags()
	_ongoing = _copy_tag_query(effect.get_ongoing_query())
	_removal = _copy_tag_query(effect.get_removal_query())
	_block = _copy_tag_query(effect.get_block_ability_tags_query())
	_immunity = _copy_effect_query(effect.get_immunity_query())
	_purge = _copy_effect_query(effect.get_remove_other_effects_query())
	_persistent = _copy_cues(effect.get_persistent_cue_bindings())
	_stack_type = effect.stacking_type
	_limit = effect.stack_limit_count
	_deny_overflow = effect.deny_overflow_application
	_clear_overflow = effect.clear_stack_on_overflow
	_overflow = effect.overflow_effects.duplicate()
	_duration_refresh = effect.stack_duration_refresh_policy
	_period_reset = effect.stack_period_reset_policy
	_expiration = effect.stack_expiration_policy


static func _copy_tag_query(query: GameplayTagQuery) -> GameplayTagQuery:
	if query == null or query.get_script() != TagQueryScript:
		return query
	var result: GameplayTagQuery = query.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as GameplayTagQuery
	result.freeze_definition()
	return result


## Unlike generic deep duplication, preserve the effect filter's identity.
## The source Node and custom query subclasses are opaque native references.
static func _copy_effect_query(query: GameplayEffectQuery) -> GameplayEffectQuery:
	if query == null or query.get_script() != EffectQueryScript:
		return query
	var result: GameplayEffectQuery = GameplayEffectQuery.new()
	result.effect_definition = query.effect_definition
	result.asset_tags = _copy_tag_query(query.asset_tags)
	result.granted_tags = _copy_tag_query(query.granted_tags)
	result.source_tags = _copy_tag_query(query.source_tags)
	result.target_tags = _copy_tag_query(query.target_tags)
	result.modified_attribute = query.modified_attribute
	result.inhibition = query.inhibition
	result.source = query.source if is_instance_valid(query.source) else null
	return result


static func _copy_cues(bindings: Array[GameplayCueBinding]) -> Array[GameplayCueBinding]:
	var result: Array[GameplayCueBinding] = []
	for binding: GameplayCueBinding in bindings:
		if binding != null:
			result.append(binding.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as GameplayCueBinding)
	return result


func component_slots() -> Array[GameplayEffectComponent]:
	return _components.duplicate()


func asset_tags() -> Array[StringName]:
	return _asset_tags.duplicate()


func granted_tags() -> Array[StringName]:
	return _granted_tags.duplicate()


## Do not merge a different component layout or grant receipt into an old
## stack: the state slots and attached tag counts belong to the old layout.
func can_share_stack(other: GameplayEffectLifetimeDefinition) -> bool:
	return other != null and _components == other._components and _granted_tags == other._granted_tags


func ongoing_query() -> GameplayTagQuery:
	return _ongoing


func removal_query() -> GameplayTagQuery:
	return _removal


func block_query() -> GameplayTagQuery:
	return _block


func has_immunity() -> bool:
	return _immunity != null


func immune_to(spec: GameplayEffectSpec, tags: GameplayTagRuntime) -> bool:
	return _immunity != null and _immunity.matches_incoming_with_tags(spec, tags)


func purge_query() -> GameplayEffectQuery:
	return _copy_effect_query(_purge)


func persistent_cues() -> Array[GameplayCueBinding]:
	return _copy_cues(_persistent)


func additional_effects() -> GameplayEffectAdditionalEffectsComponent:
	for component: GameplayEffectComponent in _components:
		var additional: GameplayEffectAdditionalEffectsComponent = component as GameplayEffectAdditionalEffectsComponent
		if additional != null:
			return additional
	return null


func stack_type() -> GameplayEffect.StackingType:
	return _stack_type


func stack_limit() -> int:
	return _limit


func denies_overflow() -> bool:
	return _deny_overflow


func clears_overflow() -> bool:
	return _clear_overflow


func overflow_effects() -> Array[GameplayEffect]:
	return _overflow.duplicate()


func duration_refresh() -> GameplayEffect.StackDurationRefreshPolicy:
	return _duration_refresh


func period_reset() -> GameplayEffect.StackPeriodResetPolicy:
	return _period_reset


func expiration() -> GameplayEffect.StackExpirationPolicy:
	return _expiration
