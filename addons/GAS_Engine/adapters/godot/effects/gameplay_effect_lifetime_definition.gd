## Captured active-effect lifecycle semantics. Source Resource identity remains
## on the spec. Custom callback objects are retained by identity, never cloned
## as if they were plain data; their ordered membership is captured once.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectLifetimeDefinition extends RefCounted

const TagQueryScript = preload("res://addons/GAS_Engine/gameplay_tag/gameplay_tag_query.gd")
const EffectQueryScript = preload("res://addons/GAS_Engine/effects/gameplay_effect_query.gd")
const ModifierScript = preload("res://addons/GAS_Engine/effects/gameplay_effect_modifier.gd")
const ScalableScript = preload("res://addons/GAS_Engine/magnitudes/gameplay_scalable_magnitude.gd")
const CallerScript = preload("res://addons/GAS_Engine/magnitudes/gameplay_set_by_caller_magnitude.gd")
const AttributeScript = preload("res://addons/GAS_Engine/magnitudes/gameplay_attribute_based_magnitude.gd")
const CustomScript = preload("res://addons/GAS_Engine/magnitudes/gameplay_custom_magnitude.gd")
const AdditionalScript = preload("res://addons/GAS_Engine/effects/components/gameplay_effect_additional_effects_component.gd")
const ConditionalScript = preload("res://addons/GAS_Engine/effects/gameplay_effect_conditional_effect.gd")

var _components: Array[GameplayEffectComponent] = []
var _component_readings: Array[GameplayEffectComponent] = []
var _modifiers: Array[GameplayEffectModifier] = []
var _executions: Array[GameplayExecutionCalculation] = []
var _capture_aliases: Dictionary[GameplayAttributeCaptureDefinition, GameplayAttributeCaptureDefinition] = {}
var _duration_magnitude: GameplayMagnitude = null
var _period_magnitude: GameplayMagnitude = null
var _scale_stacks: bool
var _clock: GameplayEffectClockRules
var _tick_on_application: bool
var _requires_cue_change: bool
var _suppresses_stack_cues: bool
var _application_cues: Array[GameplayCueBinding] = []
var _periodic_cues: Array[GameplayCueBinding] = []
var _events: Array[StringName] = []
var _additional: GameplayEffectAdditionalEffectsComponent = null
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
	for component: GameplayEffectComponent in _components:
		_component_readings.append(_copy_component(component))
	_executions = effect.executions.duplicate()
	for modifier: GameplayEffectModifier in effect.modifiers:
		_modifiers.append(_copy_modifier(modifier))
	_duration_magnitude = _copy_magnitude(effect.duration_magnitude)
	_period_magnitude = _copy_magnitude(effect.period_magnitude)
	_scale_stacks = effect.factor_in_stack_count
	_clock = GameplayEffectClockRules.new(
		int(effect.policy) as GameplayEffectTimingState.Policy,
		effect.tick_on_turn_start, effect.duration_turns,
		int(effect.period_inhibition_policy) as GameplayEffectClockRules.Inhibition
	)
	_tick_on_application = effect.execute_periodic_on_application
	_requires_cue_change = effect.require_modifier_success_to_trigger_cues
	_suppresses_stack_cues = effect.suppress_stacking_cues
	_application_cues = _copy_cues(effect.get_application_cue_bindings())
	_periodic_cues = _copy_cues(effect.get_periodic_cue_bindings())
	_events = effect.event_tags.duplicate()
	_additional = _copy_additional(effect.get_additional_effects_component())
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
	return query.detached_definition()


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


## Keep the original key for a capture also referenced by custom executions.
func capture_for(authored: GameplayAttributeCaptureDefinition) -> GameplayAttributeCaptureDefinition:
	if authored == null:
		return null
	return _capture_aliases.get(authored, authored)


func _copy_capture(authored: GameplayAttributeCaptureDefinition) -> GameplayAttributeCaptureDefinition:
	if authored == null:
		return null
	if not _capture_aliases.has(authored):
		_capture_aliases[authored] = authored.detached_reading()
	return _capture_aliases[authored]


func _copy_modifier(authored: GameplayEffectModifier) -> GameplayEffectModifier:
	if authored == null or authored.get_script() != ModifierScript:
		return authored
	var reading: GameplayEffectModifier = authored.duplicate(false) as GameplayEffectModifier
	if authored.attribute != null:
		reading.attribute = authored.attribute.duplicate(false) as GameplayAttributeRef
		reading.attribute.freeze_definition()
	reading.source_requirements = _copy_tag_query(authored.source_requirements)
	reading.target_requirements = _copy_tag_query(authored.target_requirements)
	reading.magnitude = _copy_magnitude(authored.magnitude)
	reading.freeze_definition()
	return reading


## Exact built-in wrappers detach their authored values. Custom calculation
## identities (including external signal dependencies) are intentionally retained.
func _copy_magnitude(authored: GameplayMagnitude) -> GameplayMagnitude:
	if authored == null:
		return null
	var kind: Script = authored.get_script() as Script
	if kind == ScalableScript:
		var scalable: GameplayScalableMagnitude = authored.duplicate(false) as GameplayScalableMagnitude
		scalable.value = GameplayShapedMagnitude.detached_scalar(scalable.value)
		scalable.freeze_definition()
		return scalable
	if kind == CallerScript:
		var caller: GameplaySetByCallerMagnitude = authored.duplicate(false) as GameplaySetByCallerMagnitude
		caller.freeze_definition()
		return caller
	if kind == AttributeScript:
		return _copy_attribute_magnitude(authored as GameplayAttributeBasedMagnitude)
	if kind == CustomScript:
		return _copy_custom_magnitude(authored as GameplayCustomMagnitude)
	return authored


func _copy_attribute_magnitude(authored: GameplayAttributeBasedMagnitude) -> GameplayAttributeBasedMagnitude:
	var reading: GameplayAttributeBasedMagnitude = authored.duplicate(false) as GameplayAttributeBasedMagnitude
	reading.capture = _copy_capture(authored.capture)
	if authored.attribute_curve != null:
		reading.attribute_curve = authored.attribute_curve.duplicate(true) as Curve
	reading.source_requirements = _copy_tag_query(authored.source_requirements)
	reading.target_requirements = _copy_tag_query(authored.target_requirements)
	reading.freeze_definition()
	return reading


static func _copy_custom_magnitude(authored: GameplayCustomMagnitude) -> GameplayCustomMagnitude:
	var reading: GameplayCustomMagnitude = authored.duplicate(false) as GameplayCustomMagnitude
	reading.calculation = authored.calculation
	if authored.final_curve != null:
		reading.final_curve = authored.final_curve.duplicate(true) as Curve
	reading.freeze_definition()
	return reading


## Capture chain edges and predicates, never recursively clone child effects.
static func _copy_conditionals(entries: Array[GameplayEffectConditionalEffect]) -> Array[GameplayEffectConditionalEffect]:
	var result: Array[GameplayEffectConditionalEffect] = []
	for entry: GameplayEffectConditionalEffect in entries:
		if entry == null or entry.get_script() != ConditionalScript:
			result.append(entry)
			continue
		var reading: GameplayEffectConditionalEffect = GameplayEffectConditionalEffect.new()
		reading.effect = entry.effect
		reading.target_query = _copy_tag_query(entry.target_query)
		reading.source_query = _copy_tag_query(entry.source_query)
		result.append(reading)
	return result


static func _copy_additional(component: GameplayEffectAdditionalEffectsComponent) -> GameplayEffectAdditionalEffectsComponent:
	if component == null or component.get_script() != AdditionalScript:
		return component
	var reading: GameplayEffectAdditionalEffectsComponent = GameplayEffectAdditionalEffectsComponent.new()
	reading.on_application = _copy_conditionals(component.on_application)
	reading.on_natural_expiration = _copy_conditionals(component.on_natural_expiration)
	reading.on_premature_removal = _copy_conditionals(component.on_premature_removal)
	reading.on_any_removal = _copy_conditionals(component.on_any_removal)
	return reading


func clock_rules() -> GameplayEffectClockRules:
	return _clock


func ticks_on_application() -> bool:
	return _tick_on_application


func requires_cue_change() -> bool:
	return _requires_cue_change


func suppresses_stack_cues() -> bool:
	return _suppresses_stack_cues


func application_cues() -> Array[GameplayCueBinding]:
	return _copy_cues(_application_cues)


func periodic_cues() -> Array[GameplayCueBinding]:
	return _copy_cues(_periodic_cues)


func event_tags() -> Array[StringName]:
	return _events.duplicate()


func modifier_count() -> int:
	return _modifiers.size()


func modifier_at(index: int) -> GameplayEffectModifier:
	return _modifiers[index]


func execution_slots() -> Array[GameplayExecutionCalculation]:
	return _executions.duplicate()


func duration_magnitude() -> GameplayMagnitude:
	return _duration_magnitude


func period_magnitude() -> GameplayMagnitude:
	return _period_magnitude


func scales_stacks() -> bool:
	return _scale_stacks


## Each consumer gets detached built-in callback parameters. Custom callback
## resources keep identity because their behaviour and state are opaque.
func component_slots() -> Array[GameplayEffectComponent]:
	var result: Array[GameplayEffectComponent] = []
	for reading: GameplayEffectComponent in _component_readings:
		result.append(_copy_component(reading))
	return result


static func _copy_component(component: GameplayEffectComponent) -> GameplayEffectComponent:
	if component == null:
		return null
	var script: Script = component.get_script() as Script
	if script == null:
		return component
	match script.get_global_name():
		&"GameplayEffectChanceToApplyComponent", &"GameplayEffectCustomCanApplyComponent":
			return component.duplicate(false) as GameplayEffectComponent
		&"GameplayEffectTargetTagRequirementsComponent":
			var requirements: GameplayEffectTargetTagRequirementsComponent = component.duplicate(false) as GameplayEffectTargetTagRequirementsComponent
			requirements.application_query = _copy_tag_query(requirements.application_query)
			requirements.ongoing_query = _copy_tag_query(requirements.ongoing_query)
			requirements.removal_query = _copy_tag_query(requirements.removal_query)
			return requirements
		&"GameplayEffectCancelAbilityTagsComponent":
			var cancellation: GameplayEffectCancelAbilityTagsComponent = component.duplicate(false) as GameplayEffectCancelAbilityTagsComponent
			cancellation.query = _copy_tag_query(cancellation.query)
			return cancellation
		&"GameplayEffectGrantAbilitiesComponent":
			var grants: GameplayEffectGrantAbilitiesComponent = component.duplicate(false) as GameplayEffectGrantAbilitiesComponent
			grants.grants = _copy_grants(grants.grants)
			return grants
	return component


static func _copy_grants(authored: Array[GameplayEffectAbilityGrant]) -> Array[GameplayEffectAbilityGrant]:
	var result: Array[GameplayEffectAbilityGrant] = []
	for grant: GameplayEffectAbilityGrant in authored:
		if grant == null:
			result.append(null)
			continue
		var script: Script = grant.get_script() as Script
		if script == null or script.get_global_name() != &"GameplayEffectAbilityGrant":
			result.append(grant)
			continue
		var reading: GameplayEffectAbilityGrant = grant.duplicate(false) as GameplayEffectAbilityGrant
		reading.level = GameplayShapedMagnitude.detached_scalar(grant.level)
		result.append(reading)
	return result


func asset_tags() -> Array[StringName]:
	return _asset_tags.duplicate()


func granted_tags() -> Array[StringName]:
	return _granted_tags.duplicate()


## Do not merge a different component layout or grant receipt into an old
## stack: the state slots and attached tag counts belong to the old layout.
func can_share_stack(other: GameplayEffectLifetimeDefinition) -> bool:
	return (
		other != null and _components == other._components
		and _same_grant_slots(other)
		and _granted_tags == other._granted_tags and _asset_tags == other._asset_tags
		and _stack_type == other._stack_type
		and _clock.policy() == other._clock.policy()
		and _clock.ticks_on_turn_start() == other._clock.ticks_on_turn_start()
		and _clock.initial_turns() == other._clock.initial_turns()
		and _clock.inhibition_policy() == other._clock.inhibition_policy()
		and GameplayTagQuery.same_definition(_ongoing, other._ongoing)
		and GameplayTagQuery.same_definition(_removal, other._removal)
		and GameplayTagQuery.same_definition(_block, other._block)
		and GameplayEffectQuery.same_definition(_immunity, other._immunity)
		and GameplayEffectQuery.same_definition(_purge, other._purge)
	)


## A grant component skips preparation when joining a stack. Already committed
## handles cannot stand in for a different captured grant layout.
func _same_grant_slots(other: GameplayEffectLifetimeDefinition) -> bool:
	for index: int in _component_readings.size():
		var left: GameplayEffectGrantAbilitiesComponent = _component_readings[index] as GameplayEffectGrantAbilitiesComponent
		if left == null:
			continue
		var right: GameplayEffectGrantAbilitiesComponent = other._component_readings[index] as GameplayEffectGrantAbilitiesComponent
		if right == null or left.grants.size() != right.grants.size():
			return false
		for grant_index: int in left.grants.size():
			if not GameplayEffectAbilityGrant.same_definition(left.grants[grant_index], right.grants[grant_index]):
				return false
	return true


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
	return _copy_additional(_additional)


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
