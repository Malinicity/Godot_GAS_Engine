## Semantic reason for retiring an active effect. Ordinals preserve the existing public contract.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectRemovalReason extends RefCounted

enum Code {
	NATURAL_EXPIRATION,
	EXPLICIT,
	CLEANSE,
	SOURCE_REMOVED,
	STACK_OVERFLOW,
	ASC_CLEANUP,
	GRANT_FINALIZATION_FAILED,
}
