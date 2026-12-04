## Ordered preparation, reverse compensation and one terminal outcome.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayComponentPreparation extends RefCounted


static func prepare(session: GameplayComponentPreparationPort) -> bool:
	if session == null:
		return false
	for index: int in session.count():
		if not session.prepare_at(index):
			discard(session)
			session.clear_prepared()
			return false
	return true


static func discard(session: GameplayComponentPreparationPort) -> void:
	if session == null:
		return
	for index: int in range(session.prepared_count() - 1, -1, -1):
		session.discard_at(index)
