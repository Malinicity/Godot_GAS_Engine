## When effects tick and when they expire.
##
## Real time and turns are separate axes on purpose. `advance_time` never
## consumes a turn, and `advance_turn` never consumes seconds, so a hundred
## frames advance a turn-based effect by exactly zero turns.
##
## Periodic ticks are derived from elapsed time rather than a decrementing
## accumulator. A frame long enough to span three periods owes three ticks and
## pays all three from their theoretical indices. An accumulator would pay one
## and silently drop two, and the drift would compound for the effect's life.
##
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayEffectScheduler extends RefCounted

## Ticks paid per effect per update. A backlog beyond this is carried, never
## discarded and never fast-forwarded: `completed_ticks` advances only by ticks
## actually executed, so the next update pays the rest before expiry is even
## considered. Without the cap, one enormous delta could run thousands of ticks
## in a single frame and freeze the game.
const MAX_PERIODIC_CATCH_UP_TICKS_PER_FRAME: int = 64
const TOTAL_CATCH_UP_BUDGET: int = 256

## Global automatic frame budget. Manual hosts retain deterministic local steps.
## Reserve for known outstanding debt first; unused claims are returned only
## after the corresponding scheduler step has finished.
class FrameBudget extends RefCounted:
	const GLOBAL_TICK_BUDGET: int = 1024
	var _known: Dictionary[int, WeakRef] = {}
	var _seen: Dictionary[int, int] = {}
	var _reserved: Dictionary[int, int] = {}
	var _claimed: Dictionary[int, int] = {}
	var _frame: int = -1
	var _available: int = 0
	var _rotation: int = 0

	func claim(scheduler: GameplayEffectScheduler, frame: int) -> int:
		if scheduler == null or frame < 0:
			return 0
		var id: int = scheduler.get_instance_id()
		if frame != _frame:
			_open_frame(frame)
		if not _known.has(id):
			_known[id] = weakref(scheduler)
		_seen[id] = frame
		if _claimed.has(id):
			return 0
		var reserved: int = _reserved.get(id, 0)
		_reserved.erase(id)
		var extra: int = mini(GameplayEffectScheduler.TOTAL_CATCH_UP_BUDGET - reserved, _available)
		_available -= extra
		_claimed[id] = reserved + extra
		return reserved + extra

	func release(scheduler: GameplayEffectScheduler, frame: int, unused: int) -> void:
		if frame != _frame or scheduler == null:
			return
		var id: int = scheduler.get_instance_id()
		var claimed: int = _claimed.get(id, 0)
		_claimed[id] = 0
		_available += clampi(unused, 0, claimed)

	func _open_frame(frame: int) -> void:
		_frame = frame
		_available = GLOBAL_TICK_BUDGET
		_reserved.clear()
		_claimed.clear()
		var debt: Array[int] = []
		for id: int in _known.keys():
			var reference: Object = _known[id].get_ref()
			var scheduler: GameplayEffectScheduler = reference as GameplayEffectScheduler
			if scheduler == null or _seen.get(id, -1) < frame - 1:
				_known.erase(id)
				_seen.erase(id)
			elif scheduler.last_tick_debt > 0 and not scheduler._suspended and scheduler.membership != null and scheduler.commands != null:
				debt.append(id)
		if debt.is_empty():
			return
		debt.sort()
		var count: int = debt.size()
		var start: int = posmod(_rotation, count)
		var share: int = maxi(1, floori(float(GLOBAL_TICK_BUDGET) / float(count)))
		for offset: int in count:
			var id: int = debt[(start + offset) % count]
			var reference: Object = _known[id].get_ref()
			var scheduler: GameplayEffectScheduler = reference as GameplayEffectScheduler
			if scheduler == null:
				continue
			var quota: int = mini(_available, mini(share, mini(scheduler.last_tick_debt, GameplayEffectScheduler.TOTAL_CATCH_UP_BUDGET)))
			_reserved[id] = quota
			_available -= quota
			if _available == 0:
				break
		_rotation = (start + maxi(1, GLOBAL_TICK_BUDGET % count)) % count


static var _automatic_budget: FrameBudget = null


var membership: GameplayEffectActiveRegistry = null
var commands: GameplayEffectLifecyclePort = null

## Effects that reported a backlog last update, so the diagnostic is emitted
## once per effect rather than once per frame for as long as it lasts.
var _reported_backlog: Array[ActiveGameplayEffect] = []
var _advancing: bool = false
var _suspended: bool = false
var _epoch: int = 0
var _advance_epoch: int = 0
var _rotation: int = 0
var _remaining_ticks: int = 0
var last_paid_ticks: int = 0
var last_tick_debt: int = 0


#region Real time
## Advance every real-time effect by `delta` seconds.
##
## A negative or non-finite delta is an invalid update and is refused outright.
## Accepting one would run the catch-up loop backwards or forever.
func advance_time(delta: float, frame: int = -1) -> void:
	if not is_finite(delta) or delta < 0.0:
		push_error("GAS_Engine: refused a non-finite or negative delta of " + str(delta))
		return
	if not _can_advance():
		return
	_advancing = true
	_advance_epoch = _epoch
	var snapshot: Array[ActiveGameplayEffect] = membership.snapshot()
	var quota: int = TOTAL_CATCH_UP_BUDGET
	var shared: bool = frame >= 0 and not snapshot.is_empty()
	if shared:
		if _automatic_budget == null:
			_automatic_budget = FrameBudget.new()
		quota = _automatic_budget.claim(self, frame)
	_remaining_ticks = quota
	last_paid_ticks = 0
	last_tick_debt = 0

	# Snapshot identities. A callback may remove an earlier element, remove
	# itself, or add a new effect. Each identity present at the beginning is
	# considered at most once; new effects begin on the next update.
	var count: int = snapshot.size()
	for offset: int in count:
		if _advance_epoch != _epoch:
			break
		var index: int = count - 1 - posmod(_rotation + offset, count)
		var active: ActiveGameplayEffect = snapshot[index]
		if not _contains(active):
			continue
		_advance_one(active, delta)
	if count > 0 and _advance_epoch == _epoch:
		_rotation = posmod(_rotation + 1, count) if _remaining_ticks == 0 else 0
	_prune_backlog()
	if shared:
		_automatic_budget.release(self, frame, _remaining_ticks)
	_advancing = false


func _advance_one(active: ActiveGameplayEffect, delta: float) -> void:
	if not _contains(active):
		return

	if active.get_effect_def() == null:
		return

	var policy: GameplayEffectTimingState.Policy = active.duration_policy()
	if policy == GameplayEffectTimingState.Policy.TURN_BASED:
		return

	# A finite effect may only create ticks inside the part of this delta where
	# it is logically alive. Existing backlog remains payable with tick_delta=0.
	var tick_delta: float = delta
	if policy == GameplayEffectTimingState.Policy.DURATION:
		tick_delta = minf(delta, maxf(active.time_remaining, 0.0))

	var backlog: int = _pay_ticks(active, tick_delta)
	if not _contains(active):
		return

	if policy != GameplayEffectTimingState.Policy.DURATION:
		return

	# Lifetime advances independently from the per-frame work cap.
	active.time_remaining = maxf(0.0, active.time_remaining - delta)

	# If a pre-expiry backlog is larger than the cap, the active object remains
	# only long enough to pay that already-created debt. Later updates pass a
	# zero tick horizon, so no post-expiry tick can be invented.
	if active.time_remaining <= 0.0 and backlog <= 0:
		commands.expire(active.handle)


## Run the ticks this effect owes, up to the per-update cap. Returns only debt
## that was already due inside the logical lifetime.
func _pay_ticks(active: ActiveGameplayEffect, delta: float) -> int:
	if not _contains(active):
		return 0

	if not active.is_periodic():
		active.advance_clock(delta)
		return 0
	if not is_finite(active.spec.period) or active.spec.period <= 0.0:
		push_error("GAS_Engine: periodic effect with a non-positive period; not ticking.")
		return 0

	var owed: int = active.advance_clock(delta)
	if active.inhibited:
		_skip_ticks_while_inhibited(active, owed)
		return 0

	var payable: int = mini(owed, mini(MAX_PERIODIC_CATCH_UP_TICKS_PER_FRAME, _remaining_ticks))
	var paid: int = 0

	for _tick: int in payable:
		if not _contains(active):
			return 0
		if active.inhibited:
			_skip_ticks_while_inhibited(active, owed - paid)
			return 0

		_remaining_ticks -= 1
		last_paid_ticks += 1
		commands.tick(active.handle)

		# The callback may remove/inhibit this effect.
		if not _contains(active):
			return 0

		active.consume_ticks(1)
		paid += 1

		if active.inhibited:
			_skip_ticks_while_inhibited(active, owed - paid)
			return 0

	var backlog: int = owed - paid
	last_tick_debt += backlog
	_diagnose_backlog(active, backlog)
	return backlog


## No policy runs a tick while inhibited - they only differ in what happens
## on uninhibit (see GameplayEffectInhibitionRuntime._resume_periodic_clock),
## and none of them needs to be told from here whether a tick went by.
## The whole backlog is consumed at once, uncapped: an effect inhibited for
## a long time must not arrive at uninhibit still owing thousands of ticks.
func _skip_ticks_while_inhibited(active: ActiveGameplayEffect, owed: int) -> void:
	if owed <= 0:
		return
	active.consume_ticks(owed)


## One diagnostic per effect per backlog episode, not one per frame.
func _diagnose_backlog(active: ActiveGameplayEffect, backlog: int) -> void:
	if backlog <= 0:
		_reported_backlog.erase(active)
		return
	if _reported_backlog.has(active):
		return
	_reported_backlog.append(active)
	push_warning(
		"GAS_Engine: periodic effect is " + str(backlog)
		+ " ticks behind; the backlog will be paid over the following updates."
	)
#endregion


#region Turns
## Advance turn-based effects by whole turns.
##
## Called by an external turn manager, never by the frame loop.
func advance_turn(turns: int = 1) -> void:
	if turns <= 0 or not _can_advance():
		return
	_advancing = true
	_advance_epoch = _epoch
	var epoch: int = _epoch
	for _turn: int in turns:
		if _suspended or epoch != _epoch:
			break
		_advance_single_turn()
	_prune_backlog()
	_advancing = false


func _advance_single_turn() -> void:
	var snapshot: Array[ActiveGameplayEffect] = membership.snapshot()
	for index: int in range(snapshot.size() - 1, -1, -1):
		var active: ActiveGameplayEffect = snapshot[index]
		if not _contains(active):
			continue
		_advance_one_turn(active)


func _advance_one_turn(active: ActiveGameplayEffect) -> void:
	if not _contains(active):
		return

	if active.get_effect_def() == null or active.duration_policy() != GameplayEffectTimingState.Policy.TURN_BASED:
		return

	# tick_on_turn_start=true means before consuming the turn.
	if active.is_periodic() and active.clock_rules().ticks_on_turn_start() and not active.inhibited:
		commands.tick(active.handle)
		if not _contains(active):
			return
		active.consume_ticks(1)

	active.spec.remaining_turns -= 1

	if not _contains(active):
		return

	# tick_on_turn_start=false is explicitly the end-of-turn tick.
	if active.is_periodic() and not active.clock_rules().ticks_on_turn_start() and not active.inhibited:
		commands.tick(active.handle)
		if not _contains(active):
			return
		active.consume_ticks(1)

	if active.spec.remaining_turns <= 0:
		commands.expire(active.handle)
#endregion


## A callback can retire the entity between two ticks.
func _contains(active: ActiveGameplayEffect) -> bool:
	return not _suspended and (not _advancing or _advance_epoch == _epoch) and membership != null and commands != null and membership.contains(active)


func _prune_backlog() -> void:
	for index: int in range(_reported_backlog.size() - 1, -1, -1):
		if not _contains(_reported_backlog[index]):
			_reported_backlog.remove_at(index)


func _can_advance() -> bool:
	return not _advancing and not _suspended and membership != null and commands != null


## Reset is a generation barrier, including for a direct scheduler caller.
func begin_reset() -> void:
	_suspended = true
	_epoch += 1


func end_reset() -> void:
	_suspended = false


func reset_diagnostics() -> void:
	_reported_backlog.clear()
	_rotation = 0
	last_paid_ticks = 0
	last_tick_debt = 0


func dispose() -> void:
	begin_reset()
	reset_diagnostics()
	membership = null
	commands = null
