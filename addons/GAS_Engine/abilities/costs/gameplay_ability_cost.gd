## One priced entry in an ability's cost list: what it charges, and how the
## price is computed.
##
## Three ways to price an entry:
##
##     ABSOLUTE            a fixed amount, optionally scaled by level
##     PERCENT_OF_BASE      a fraction of the reference attribute's durable base
##     PERCENT_OF_CURRENT   a fraction of the reference attribute's derived value
##
## This Resource only describes intent. `GameplayAbilityCostResolver` turns a
## list of these, read against a live ASC, into one frozen amount to charge. It
## does no arithmetic itself and touches no attribute.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityCost extends Resource

var _frozen: bool = false

enum Mode {
	ABSOLUTE,
	PERCENT_OF_BASE,
	PERCENT_OF_CURRENT,
}

@export var mode: GameplayAbilityCost.Mode = Mode.ABSOLUTE:
	set(next):
		if not _frozen:
			mode = next

## The attribute this entry actually spends, said so it cannot mean two of them.
@export var target: GameplayAttributeRef = null:
	set(next):
		if not _frozen:
			target = next

## The bare name of the spent attribute, read only when `target` names nothing.
@export var target_attribute: StringName = &"":
	set(next):
		if not _frozen:
			target_attribute = next

## For a percent mode, the attribute the percentage is computed against. Must
## stay empty for ABSOLUTE: nothing is referenced when nothing is a fraction.
@export var reference: GameplayAttributeRef = null:
	set(next):
		if not _frozen:
			reference = next

## The bare name of that attribute, read only when `reference` names nothing.
@export var reference_attribute: StringName = &"":
	set(next):
		if not _frozen:
			reference_attribute = next

## ABSOLUTE: the amount itself. Percent modes: the fraction - `0.10` for 10%,
## `1.00` for 100%. Never negative, never over 1.00 for a percent mode.
@export var amount: GameplayScalableFloat = null:
	set(next):
		if not _frozen:
			amount = next


## What this entry spends, whichever way it was authored.
func resolved_target_attribute() -> StringName:
	return GameplayAttributeRef.name_of(target, target_attribute)


## What a percentage is priced against, whichever way it was authored.
func resolved_reference_attribute() -> StringName:
	return GameplayAttributeRef.name_of(reference, reference_attribute)


## Seal a detached definition copy; ordinary authoring stays editable.
func freeze_definition() -> void:
	if _frozen:
		return
	_frozen = true
	if target != null:
		target.freeze_definition()
	if reference != null:
		reference.freeze_definition()
	if amount != null:
		amount.freeze_definition()
