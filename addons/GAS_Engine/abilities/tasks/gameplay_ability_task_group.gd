## ALL/ANY composition of already-started tasks in one activation.
## The common task registry remains the scheduler and cancellation owner.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityTaskGroup extends GameplayAbilityTask

enum Mode { ALL, ANY }

var mode: GameplayAbilityTaskGroup.Mode = Mode.ALL
var winner: int = -1
var _members: Array[GameplayAbilityTask] = []


static func create(
	ability: GameplayAbility, members: Array[GameplayAbilityTask],
	composition: GameplayAbilityTaskGroup.Mode = Mode.ALL
) -> GameplayAbilityTaskGroup:
	if not is_instance_valid(ability) or members.is_empty():
		return null
	var unique: Array[GameplayAbilityTask] = []
	for member: GameplayAbilityTask in members:
		if member == null or member.owner_ability != ability or unique.has(member):
			return null
		if member.state == GameplayAbilityTask.State.CREATED:
			return null
		if member._scoped != ability.is_active:
			return null
		if member._scoped and member._activation != ability.activation_id:
			return null
		unique.append(member)
	var group: GameplayAbilityTaskGroup = GameplayAbilityTaskGroup.new()
	group.owner_ability = ability
	group.mode = composition
	group._members = unique
	return group


func _on_start() -> void:
	for member: GameplayAbilityTask in _members:
		if not member.is_finished():
			member.finished.connect(_member_finished)
	_evaluate()


func _member_finished(_task: GameplayAbilityTask, _ok: bool, _reason: GameplayAbilityTask.CancelReason) -> void:
	_evaluate()


func _evaluate() -> void:
	if is_finished():
		return
	var successes: int = 0
	var pending: int = 0
	var reason: GameplayAbilityTask.CancelReason = CancelReason.MANUAL
	for index: int in range(_members.size()):
		var member: GameplayAbilityTask = _members[index]
		if member.succeeded_for_activation():
			successes += 1
			if mode == Mode.ANY:
				winner = index
				succeed()
				return
		elif not member.is_finished():
			pending += 1
		else:
			if member.cancel_reason != CancelReason.NONE:
				reason = member.cancel_reason
			if mode == Mode.ALL:
				cancel(reason)
				return
	if successes == _members.size():
		succeed()
	elif pending == 0:
		cancel(reason)


func _on_finish() -> void:
	for member: GameplayAbilityTask in _members:
		if member.finished.is_connected(_member_finished):
			member.finished.disconnect(_member_finished)
	for member: GameplayAbilityTask in _members:
		if not member.is_finished():
			member.cancel(cancel_reason if state == State.CANCELLED else CancelReason.MANUAL)
	_members.clear()
