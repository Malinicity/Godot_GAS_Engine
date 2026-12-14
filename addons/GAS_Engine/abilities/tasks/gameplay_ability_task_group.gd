## ALL/ANY composition of already-started tasks in one activation.
## The common task registry remains the scheduler and cancellation owner.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayAbilityTaskGroup extends GameplayAbilityTask

enum Mode { ALL, ANY }

var _mode: GameplayAbilityTaskGroup.Mode = Mode.ALL
var mode: GameplayAbilityTaskGroup.Mode:
	get:
		return _mode
	set(value):
		if state == State.CREATED and (value == Mode.ALL or value == Mode.ANY):
			_mode = value
var _winner: int = -1
var winner: int:
	get:
		return _winner
	set(_value):
		pass
var _members: Array[GameplayAbilityTask] = []
var _claimed: Array[GameplayAbilityTask] = []


static func create(
	ability: GameplayAbility, members: Array[GameplayAbilityTask],
	composition: GameplayAbilityTaskGroup.Mode = Mode.ALL
) -> GameplayAbilityTaskGroup:
	if not is_instance_valid(ability) or members.is_empty() or (composition != Mode.ALL and composition != Mode.ANY):
		return null
	var unique: Array[GameplayAbilityTask] = []
	for member: GameplayAbilityTask in members:
		if member == null or member.owner_ability != ability or unique.has(member):
			return null
		if member.state == GameplayAbilityTask.State.CREATED or member._has_group_owner():
			return null
		if member._scoped != (ability.is_active and ability.activation_id > 0):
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
	# Revalidate at start: another prepared group may have started first.
	for member: GameplayAbilityTask in _members:
		if member.owner_ability != owner_ability or member._scoped != _scoped or member._activation != _activation or not member._claim_group(self):
			for claimed: GameplayAbilityTask in _claimed:
				claimed._release_group(self)
			_claimed.clear()
			_members.clear()
			cancel(CancelReason.MANUAL)
			return
		_claimed.append(member)
	for member: GameplayAbilityTask in _claimed:
		if not member.is_finished():
			member.finished.connect(_member_finished)
	_evaluate()


func _member_finished(_task: GameplayAbilityTask, _ok: bool, reason: GameplayAbilityTask.CancelReason) -> void:
	if _scoped and not belongs_to_current_activation():
		cancel(reason if reason != CancelReason.NONE else CancelReason.ABILITY_ENDED)
		return
	_evaluate()


func _evaluate() -> void:
	if is_finished():
		return
	if _scoped and not belongs_to_current_activation():
		cancel(CancelReason.ABILITY_ENDED)
		return
	var successes: int = 0
	var pending: int = 0
	var reason: GameplayAbilityTask.CancelReason = CancelReason.MANUAL
	for index: int in range(_members.size()):
		var member: GameplayAbilityTask = _members[index]
		if member.succeeded_for_activation():
			successes += 1
			if mode == Mode.ANY:
				_winner = index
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
	for member: GameplayAbilityTask in _claimed:
		if member.finished.is_connected(_member_finished):
			member.finished.disconnect(_member_finished)
	for member: GameplayAbilityTask in _claimed:
		if not member.is_finished():
			member.cancel(cancel_reason if state == State.CANCELLED else CancelReason.MANUAL)
		member._release_group(self)
	_claimed.clear()
	_members.clear()
