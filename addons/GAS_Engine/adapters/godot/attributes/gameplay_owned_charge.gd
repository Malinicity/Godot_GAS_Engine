## One-shot native admission for an explicitly journaled debit.
## The receipt travels only as an explicit argument, never as ASC ambient state.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayOwnedCharge extends RefCounted

var _effect: GameplayEffect = null
var _level: float = 1.0
var _journal: GameplayAttributeWriteJournal = null
var _consumed: bool = false


func _init(definition: GameplayEffect, at_level: float, writes: GameplayAttributeWriteJournal) -> void:
	_effect = definition
	_level = at_level
	_journal = writes


func consume(source: AbilitySystemComponent) -> GameplayEffectSpec:
	if _consumed or source == null or _effect == null or _journal == null or not _journal.is_valid():
		return null
	_consumed = true
	var context: GameplayEffectContext = GameplayEffectContext.new(source.get_effect_target())
	var spec: GameplayEffectSpec = GameplayEffectSpec.new(_effect, context, _level)
	spec.source_asc = source
	spec.cost_write_journal = _journal
	_journal = null
	_effect = null
	return spec
