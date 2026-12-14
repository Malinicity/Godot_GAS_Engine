## Ordered chain admission, reentry availability checks and removal routing.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectChainUseCase extends RefCounted


enum RemovalPhase { NONE, NATURAL, PREMATURE }


static func removal_phase(reason: GameplayEffectRemovalReason.Code) -> GameplayEffectChainUseCase.RemovalPhase:
	match reason:
		GameplayEffectRemovalReason.Code.ASC_CLEANUP, GameplayEffectRemovalReason.Code.GRANT_FINALIZATION_FAILED:
			return RemovalPhase.NONE
		GameplayEffectRemovalReason.Code.NATURAL_EXPIRATION:
			return RemovalPhase.NATURAL
	return RemovalPhase.PREMATURE


static func run(session: GameplayEffectChainPort) -> void:
	if session == null:
		return
	var index: int = 0
	while session.is_available() and index < session.count():
		if session.admits(index) and session.is_available():
			session.submit(index)
		index += 1
