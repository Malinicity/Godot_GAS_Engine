## Scene adapter for built-in effect component operations.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectComponentTarget extends GameplayEffectComponentTargetPort

var _owner: AbilitySystemComponent = null


func _init(owner: AbilitySystemComponent) -> void:
	_owner = owner


func is_available() -> bool:
	return is_instance_valid(_owner) and _owner.ability_runtime != null


func matches(query: GameplayTagQuery) -> bool:
	return is_available() and query.matches_runtime(_owner.tags)


func prepare_grant(
	scene: PackedScene, level: float, input_id: int, source: GameplayAbilitySource
) -> PreparedAbilityGrant:
	if not is_available() or not _owner.can_accept_gameplay():
		return super.prepare_grant(scene, level, input_id, source)
	return _owner.ability_runtime.prepare_ability_grant(scene, level, input_id, source)


func prepare_script_grant(
	script: GDScript, level: float, input_id: int, source: GameplayAbilitySource
) -> PreparedAbilityGrant:
	if not is_available() or not _owner.can_accept_gameplay():
		return super.prepare_script_grant(script, level, input_id, source)
	return _owner.ability_runtime.prepare_ability_grant(script, level, input_id, source)


func discard_grant(prepared: PreparedAbilityGrant) -> void:
	if is_available():
		_owner.ability_runtime.discard_prepared_grant(prepared)
	elif prepared != null:
		prepared.discard()


func commit_grant(prepared: PreparedAbilityGrant) -> GameplayAbilityHandle:
	return _owner.ability_runtime.commit_prepared_grant(prepared) if is_available() and _owner.can_accept_gameplay() else GameplayAbilityHandle.new()


func retire_grant(handle: GameplayAbilityHandle, after_active: bool = false) -> void:
	if not is_available():
		return
	if after_active:
		_owner.ability_runtime.remove_ability_on_end(handle)
	else:
		_owner.ability_runtime.remove_ability(handle)


func retire_failed_effect(active: ActiveGameplayEffect) -> void:
	if is_available():
		_owner.effects.call_deferred("remove", active, ActiveGameplayEffect.RemovalReason.GRANT_FINALIZATION_FAILED)


func cancel_matching(query: GameplayTagQuery) -> void:
	if is_available():
		_owner.cancel_abilities_matching(query)
