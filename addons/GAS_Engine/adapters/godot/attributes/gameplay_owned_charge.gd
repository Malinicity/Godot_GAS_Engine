## One-shot native admission for an explicitly journaled debit.
## The legacy overridable apply_gameplay_effect door remains authoritative.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayOwnedCharge extends RefCounted

var effect: GameplayEffect = null
var level: float = 1.0
var journal: GameplayAttributeWriteJournal = null
var consumed: bool = false


func _init(definition: GameplayEffect, at_level: float, writes: GameplayAttributeWriteJournal) -> void:
	effect = definition
	level = at_level
	journal = writes
