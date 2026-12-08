## One base mutation an effect is executing, threaded through the pre/post
## execute hooks around it.
##
## Distinct from AttributeBaseMutation: that one is the runtime's own staged
## write, opaque to gameplay code. This is the gameplay-facing view of the
## same write, with the effect/handle/ASC context a hook needs to react.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectExecuteData extends RefCounted

var spec: GameplayEffectSpec = null
var effect_handle: GameplayEffectHandle = null
var source_asc: AbilitySystemComponent = null
var target_asc: AbilitySystemComponent = null
var attribute_name: StringName = &""

var old_base: float = 0.0
var requested_base: float = 0.0
var proposed_base: float = 0.0
var committed_base: float = 0.0


## The only sanctioned way for a pre hook to change what gets clamped and
## committed - rejects a non-finite value rather than staging one that would
## just fail the finite check one step later with a less specific cause.
func set_proposed_base(value: float) -> bool:
	if not is_finite(value):
		return false
	proposed_base = value
	return true


## Explicit capability available only during this committed execute hook.
## A normal gameplay reaction is deliberately not adopted by the debit.
var _owned_writes: GameplayAttributeWriteJournal = null
var _owned_target: AbilitySystemComponent = null
var _owned_epoch: int = -1
var _owned_opened: bool = false


func begin_owned_dependencies(journal: GameplayAttributeWriteJournal) -> void:
	if _owned_opened or journal == null or not is_instance_valid(target_asc):
		return
	_owned_opened = true
	_owned_writes = journal
	_owned_target = target_asc
	_owned_epoch = target_asc.effects.generation()


func end_owned_dependencies() -> void:
	_owned_writes = null
	_owned_target = null
	_owned_epoch = -1


## Opt in to a dependent native debit rather than an unrelated callback write.
## The actual clamped write joins the same reverse-order compensation journal.
func write_owned_dependency(name: StringName, requested: float) -> bool:
	var journal: GameplayAttributeWriteJournal = _owned_writes
	var owner: AbilitySystemComponent = _owned_target
	if journal == null or not journal.is_valid():
		return false
	if not is_instance_valid(owner) or not owner.effects.accepts_generation(_owned_epoch):
		journal.refuse_dependency()
		return false
	var staged: AttributeBaseMutation = owner.attributes.stage_base_write(name, requested)
	if not is_instance_valid(owner) or not owner.effects.accepts_generation(_owned_epoch) or staged == null:
		journal.refuse_dependency()
		return false
	var writes: Array[AttributeBaseMutation] = [staged]
	if not GameplayAttributeWriteJournal.commit_batch(owner.attributes, writes, journal):
		journal.refuse_dependency()
		return false
	owner.effects.recompose_and_emit(spec)
	if not is_instance_valid(owner) or not owner.effects.accepts_generation(_owned_epoch) or not journal.owns_committed_writes(owner):
		journal.refuse_dependency()
		return false
	return true
