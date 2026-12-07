## Commit receipts. Attribute rollback restores actual pre-charge base values
## through the staged-write port, never a second gameplay effect.
## Custom costs must report whether compensation succeeded.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityCostTransaction extends RefCounted

var prepared_custom_costs: Array[GameplayAbilityPreparedCustomCost] = []
var committed_custom_costs: Array[GameplayAbilityPreparedCustomCost] = []
var applied_cooldowns: Array[ActiveGameplayEffect] = []

var _owner: AbilitySystemComponent = null
var _grant: GameplayAbilitySpec = null
var _activation: int = 0
var _was_active: bool = false
var _before: Dictionary[StringName, GameplayAttributeRollback] = {}
var _undoing: bool = false
var _finished: bool = false
var _rolled_back: bool = false
var _rollback_ok: bool = false


func begin(ability: GameplayAbility) -> void:
	_owner = ability.owner_asc
	_grant = ability.current_spec
	_activation = ability.activation_id
	_was_active = ability.is_active


func is_current(ability: GameplayAbility) -> bool:
	return (
		not _finished and not _undoing and is_instance_valid(_owner) and ability.owner_asc == _owner
		and _grant != null and ability.current_spec == _grant
		and ability.activation_id == _activation and ability.is_active == _was_active
	)


## Capture after cooldown observers and prepare hooks, before the first charge.
## Include dependent attributes: execute hooks may change more than the cost's
## own named attributes.
func capture_attributes() -> void:
	if not is_instance_valid(_owner):
		return
	for name: StringName in _owner.attributes.all_attribute_names():
		var receipt: GameplayAttributeRollback = GameplayAttributeRollback.capture(_owner, name)
		if receipt != null:
			_before[name] = receipt


func prepared(cost: GameplayAbilityPreparedCustomCost) -> void:
	if cost != null:
		prepared_custom_costs.append(cost)


func commit_custom_costs(ability: GameplayAbility) -> bool:
	for cost: GameplayAbilityPreparedCustomCost in prepared_custom_costs:
		if not is_current(ability) or not cost.commit():
			return false
		cost.committed = true
		committed_custom_costs.append(cost)
		if not is_current(ability):
			return false
	return true


## Reverse execution order, then check the restored values. A changed attribute
## set is not the original storage, so never overwrite a replacement.
func undo() -> bool:
	if _undoing:
		return false
	if _finished:
		return _rolled_back and _rollback_ok
	_undoing = true
	var restored: bool = true
	for index: int in range(committed_custom_costs.size() - 1, -1, -1):
		var cost: GameplayAbilityPreparedCustomCost = committed_custom_costs[index]
		if cost.rollback():
			cost.committed = false
		else:
			restored = false
	if not _restore_attributes():
		restored = false
	for index: int in range(applied_cooldowns.size() - 1, -1, -1):
		var started: ActiveGameplayEffect = applied_cooldowns[index]
		if not is_instance_valid(_owner):
			restored = false
			break
		if _owner.effects.contains_active(started):
			_owner.remove_active_effect(started)
		if is_instance_valid(_owner) and _owner.effects.contains_active(started):
			restored = false
	_rollback_ok = restored
	_rolled_back = true
	_undoing = false
	finish()
	return restored


func _restore_attributes() -> bool:
	if _before.is_empty():
		return true
	if not is_instance_valid(_owner):
		return false
	var restored: bool = true
	var changed: bool = false
	for receipt: GameplayAttributeRollback in _before.values():
		var mutation: AttributeMutationResult = receipt.restore_base(_owner)
		if mutation == null or not mutation.is_ok():
			restored = false
			continue
		changed = changed or mutation.base_changed
	if changed:
		_owner.effects.recompose_and_emit(null)
	for receipt: GameplayAttributeRollback in _before.values():
		if not receipt.restored(_owner):
			restored = false
	return restored


## The result does not retain the owner, grant, or rollback journal.
func finish() -> void:
	if _undoing or _finished:
		return
	_finished = true
	prepared_custom_costs.clear()
	committed_custom_costs.clear()
	applied_cooldowns.clear()
	_before.clear()
	_grant = null
	_owner = null
