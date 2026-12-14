## Synchronous scene-facing output for committed effect lifecycle operations.
## The caller owns mutation, membership, ordering and receipt disposal.
## No delayed queue, scene ownership or mutation belongs to this adapter.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotEffectPublication extends RefCounted


static func added(owner: AbilitySystemComponent, active: ActiveGameplayEffect) -> void:
	if is_instance_valid(owner):
		owner.active_effect_added.emit(active)


## Both notifications precede receipt disposal. A callback may free the owner.
static func removed(
	owner: AbilitySystemComponent, active: ActiveGameplayEffect,
	reason: ActiveGameplayEffect.RemovalReason
) -> void:
	if not is_instance_valid(owner):
		return
	owner.active_effect_removed.emit(active)
	if is_instance_valid(owner):
		owner.gameplay_effect_removal_finished.emit(active, reason)


static func refreshed(owner: AbilitySystemComponent, active: ActiveGameplayEffect) -> void:
	if is_instance_valid(owner):
		owner.active_effect_refreshed.emit(active)


static func stack_changed(
	owner: AbilitySystemComponent, handle: GameplayEffectHandle, before: int, after: int
) -> void:
	if is_instance_valid(owner) and handle != null:
		owner.active_effect_stack_changed.emit(handle, before, after)


static func overflowed(owner: AbilitySystemComponent, handle: GameplayEffectHandle) -> void:
	if is_instance_valid(owner) and handle != null:
		owner.active_effect_stack_overflowed.emit(handle)


static func inhibition_changed(
	owner: AbilitySystemComponent, handle: GameplayEffectHandle, inhibited: bool
) -> void:
	if is_instance_valid(owner) and handle != null:
		owner.active_effect_inhibition_changed.emit(handle, inhibited)


static func requirement_cycle_aborted(owner: AbilitySystemComponent, handle: GameplayEffectHandle) -> void:
	if is_instance_valid(owner) and handle != null:
		owner.effect_requirement_cycle_aborted.emit(handle)


static func magnitude_cycle_aborted(owner: AbilitySystemComponent, attribute: StringName) -> void:
	if is_instance_valid(owner):
		owner.live_magnitude_cycle_aborted.emit(attribute)


static func refused(
	owner: AbilitySystemComponent, status: AttributeEvaluationResult.Status, attribute: StringName
) -> void:
	if is_instance_valid(owner):
		owner.effect_application_refused.emit(status, attribute)


static func received(owner: AbilitySystemComponent, spec: GameplayEffectSpec) -> void:
	if is_instance_valid(owner):
		owner.effect_received.emit(owner.find_source_asc(spec), spec)


static func executed(
	owner: AbilitySystemComponent, spec: GameplayEffectSpec, active: ActiveGameplayEffect
) -> void:
	if is_instance_valid(owner):
		owner.gameplay_effect_executed.emit(spec, active)
