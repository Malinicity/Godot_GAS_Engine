## Shared exact-value compensation: preserve the original storage identity.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAttributeRollback extends RefCounted

var attribute_name: StringName = &""
var identity: AttributeData = null
var base_before: float = 0.0
var current_before: float = 0.0
var base_revision_before: int = -1


static func capture(owner: AbilitySystemComponent, name: StringName) -> GameplayAttributeRollback:
	if not is_instance_valid(owner):
		return null
	var found: AttributeData = owner.attributes.find(name)
	if found == null:
		return null
	return capture_storage(name, found)


static func capture_storage(name: StringName, found: AttributeData) -> GameplayAttributeRollback:
	if found == null:
		return null
	var receipt: GameplayAttributeRollback = GameplayAttributeRollback.new()
	receipt.attribute_name = name
	receipt.identity = found
	receipt.base_before = found.base_value
	receipt.current_before = found.current_value
	receipt.base_revision_before = found.base_revision()
	return receipt


func matches_storage(owner: AbilitySystemComponent) -> bool:
	return is_instance_valid(owner) and identity != null and owner.attributes.find(attribute_name) == identity


## Exact preimage through the existing staged-write port.
func restore_base(owner: AbilitySystemComponent) -> AttributeMutationResult:
	if not matches_storage(owner):
		return null
	var staged: AttributeBaseMutation = AttributeBaseMutation.new()
	staged.attribute_name = attribute_name
	staged.storage = identity
	staged.storage_revision = identity.base_revision()
	staged.old_base_value = identity.base_value
	staged.requested_base_value = base_before
	staged.committed_base_value = base_before
	return owner.attributes.commit_base_write(staged)


func restored(owner: AbilitySystemComponent) -> bool:
	return matches_storage(owner) and is_equal_approx(identity.base_value, base_before) and is_equal_approx(identity.current_value, current_before)


## A newer authoritative value must not be overwritten by prediction rollback.
func restore_if_unchanged(owner: AbilitySystemComponent, expected_base: float) -> bool:
	if not matches_storage(owner) or not is_finite(expected_base):
		return false
	if not is_equal_approx(identity.base_value, expected_base):
		return false
	var revision: int = identity.base_revision()
	var mutation: AttributeMutationResult = restore_base(owner)
	if mutation == null or not mutation.is_ok():
		return false
	if mutation.base_changed:
		revision += 1
		owner.effects.recompose_and_emit(null)
	return restored(owner) and identity.base_revision() == revision
