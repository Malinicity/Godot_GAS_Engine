## Semantic mutable state of a grant; one identity and one set of runtime counters.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityGrantState extends RefCounted

var _identity_registry: int = 0
var handle: GameplayAbilityHandle = null:
	set(next):
		if _identity_registry == 0:
			handle = next
var level: float = 1.0
var input_id: int = -1
## The InputMap action this grant answers, when a game routes by name.
##
## Beside the slot rather than instead of it. A project that already routes by
## number keeps working, one that routes by action never has to invent numbers,
## and a grant may carry both - which is two ways of reaching it, not two
## grants, so one logical press activates it once.
var input_action: StringName = &""
var dynamic_tags: Array[StringName] = []
var active_count: int = 0
var remove_after_activation: bool = false
var activate_once: bool = false
var pending_remove: bool = false

## Classification of grants for policy dispatch. The semantic registry owns
## ordered membership; the native spec supplies a reading of its definition.
enum PolicyMembership {
	PASSIVE = 1,
	OWNED_TAG_ADDED = 2,
	OWNED_TAG_PRESENT = 4,
	UNCLASSIFIED = 8,
}

signal policy_membership_changed


func policy_membership_flags() -> int:
	return 0


## Admission owns the row identity; release permits an explicitly retired
## semantic row to be registered again under a newly issued handle.
func claim_identity(registry_id: int) -> bool:
	if registry_id == 0 or handle == null or (_identity_registry != 0 and _identity_registry != registry_id):
		return false
	handle.seal_identity()
	_identity_registry = registry_id
	return true


func release_identity(registry_id: int) -> void:
	if _identity_registry == registry_id:
		_identity_registry = 0
