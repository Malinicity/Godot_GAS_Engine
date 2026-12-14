## Canonical semantic activation refusal codes.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityActivationVerdict extends RefCounted

enum Code {
	NONE,
	ALREADY_ACTIVE,
	ON_COOLDOWN,
	BLOCKED_TAG,
	MISSING_TAG,
	INSUFFICIENT_RESOURCES,
	INTERNAL_ERROR,
	## Marked for AFTER_ACTIVE_END removal.
	PENDING_REMOVAL,
	## Refused by another spec's block_abilities_query, or a block effect.
	BLOCKED_BY_ACTIVE_ABILITY,
	## Refused by a block somebody outside the ability system asked for -
	## a cutscene, a stun applied by game code, a menu. Distinct from the
	## one above because nothing about the granted abilities explains it,
	## and a UI saying "another ability is blocking this" would be wrong.
	BLOCKED_EXTERNALLY,
}
