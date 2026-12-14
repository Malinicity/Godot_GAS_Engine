## Committed scalar effect outputs and purge publication.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectStatePublicationPort extends GameplayPurgePublicationPort

func is_available() -> bool:
	return false


func publish_stack_changed(_handle: GameplayEffectHandle, _before: int, _after: int) -> void:
	pass


func publish_overflow(_handle: GameplayEffectHandle) -> void:
	pass


func publish_inhibition(_handle: GameplayEffectHandle, _inhibited: bool) -> void:
	pass


func publish_requirement_cycle(_handle: GameplayEffectHandle) -> void:
	pass


func dispose() -> void:
	pass

