## Native prediction compensation using exact-value rollback.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GodotPredictionReversal extends GameplayPredictionReversalPort

var _owner: AbilitySystemComponent = null
var _generation: int = -1


func _init(owner: AbilitySystemComponent) -> void:
	_owner = owner
	_generation = owner.effects.generation() if is_instance_valid(owner) else -1


func target_identity() -> int:
	return _owner.get_instance_id() if is_instance_valid(_owner) else 0


func target_generation() -> int:
	return _generation


func is_available() -> bool:
	return is_instance_valid(_owner) and not _owner._disposed and _owner.effects.accepts_generation(_generation)


func restore_attribute(
	name: StringName, identity: AttributeData, base: float, current: float, expected: float
) -> bool:
	if not is_available():
		return false
	var receipt: GameplayAttributeRollback = GameplayAttributeRollback.new()
	receipt.attribute_name = name
	receipt.identity = identity
	receipt.base_before = base
	receipt.current_before = current
	return receipt.restore_if_unchanged(_owner, expected)


## A delta alone cannot prove it belongs to the current authoritative base.
func reverse_delta(_name: StringName, _delta: float) -> bool:
	return false


func remove_effect(handle: GameplayEffectHandle) -> bool:
	return is_available() and _owner.remove_active_effect_by_handle(handle)


func tag_storage_identity() -> GameplayTagState.ReceiptIdentity:
	return _owner.tags.receipt_identity() if is_available() else null


func tag_revision() -> int:
	return _owner.tags.revision() if is_available() else -1


func tag_count(tag: StringName) -> int:
	return _owner.tags.count_exact(tag) if is_available() else 0


func restore_tag(
	tag: StringName, old_count: int, new_count: int,
	storage: GameplayTagState.ReceiptIdentity, revision: int
) -> bool:
	if not is_available() or not _owner.can_accept_gameplay():
		return false
	if tag_storage_identity() != storage or tag_revision() != revision or tag_count(tag) != new_count:
		return false
	if absi(old_count - new_count) > GameplayNetState.MAX_TAG_MUTATIONS:
		return false
	var epoch: int = _owner.effects.generation()
	_owner.set_tag_count(tag, old_count)
	return (
		is_available() and _owner.effects.accepts_generation(epoch)
		and tag_storage_identity() == storage and tag_revision() == revision + absi(old_count - new_count)
		and tag_count(tag) == old_count
	)


func add_tag(tag: StringName) -> void:
	if is_available():
		_owner.add_tag(tag)


func remove_tag(tag: StringName) -> void:
	if is_available():
		_owner.remove_tag(tag)


func stop_animation(claim: GameplayAnimationClaim) -> bool:
	if claim == null or not is_instance_id_valid(claim.surface_identity()):
		return false
	var mixer: AnimationMixer = instance_from_id(claim.surface_identity()) as AnimationMixer
	var held: GameplayAnimationOwnership = GameplayAnimationOwnership.holder_of(mixer)
	if held == null or not claim.matches(held.owner_instance_id, held.activation_id, held.animation):
		return false
	var surface: GameplayAnimationSurface = GameplayAnimationSurface.of(mixer)
	if surface == null:
		return false
	surface.halt()
	held.release()
	return true


func stop_cue(tag: StringName, handle: GameplayCueHandle) -> bool:
	if not is_available() or handle == null:
		return false
	_owner.deactivate_persistent_cue(handle, GameplayCueParams.for_target(tag, null, null, 0.0))
	return true
