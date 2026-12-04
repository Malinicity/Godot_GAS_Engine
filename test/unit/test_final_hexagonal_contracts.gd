## Semantic retirement, preparation, grant policies and effect write mode.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


class PreparationProbe extends GameplayComponentPreparationPort:
	var prepared: Array[int] = []
	var discarded: Array[int] = []
	var fail_at: int = 2

	func count() -> int:
		return 4

	func prepare_at(index: int) -> bool:
		if index == fail_at:
			return false
		prepared.append(index)
		return true

	func discard_at(index: int) -> void:
		discarded.append(prepared[index])

	func prepared_count() -> int:
		return prepared.size()

	func clear_prepared() -> void:
		prepared.clear()


func test_preparation_compensates_in_reverse_order() -> void:
	var probe: PreparationProbe = PreparationProbe.new()
	assert_false(GameplayComponentPreparation.prepare(probe))
	assert_eq(probe.discarded, [1, 0] as Array[int])
	assert_true(probe.prepared.is_empty())
	probe.fail_at = -1
	probe.discarded.clear()
	assert_true(GameplayComponentPreparation.prepare(probe))
	assert_eq(probe.prepared, [0, 1, 2, 3] as Array[int])
	assert_true(probe.discarded.is_empty())


func test_retirement_preserves_exact_row_identity() -> void:
	var port: GameplayGrantLifecyclePort = GameplayGrantLifecyclePort.new()
	port.registry = GameplayAbilityGrantRegistry.new()
	port.registry.bind_owner(19)
	var row: GameplayAbilityGrantState = GameplayAbilityGrantState.new()
	row.handle = port.registry.issue_handle()
	row.active_count = 2
	assert_true(port.registry.register(row))
	watch_signals(port)
	assert_true(port.begin_retirement(row))
	assert_true(row.pending_remove)
	port.notify_if_retired(row)
	assert_signal_not_emitted(port, "retirement_ready")
	row.active_count = 0
	var foreign: GameplayAbilityGrantState = GameplayAbilityGrantState.new()
	foreign.handle = row.handle
	foreign.pending_remove = true
	port.notify_if_retired(foreign)
	assert_signal_not_emitted(port, "retirement_ready")
	port.notify_if_retired(row)
	assert_signal_emitted(port, "retirement_ready")
	port.dispose()
	assert_null(port.registry)


func test_preparation_consumes_only_once_and_refuses_invalid_grants() -> void:
	var state: GameplayPreparedGrantState = GameplayPreparedGrantState.new()
	assert_true(state.can_commit())
	state.validation.status = AbilityGrantValidationResult.Status.INVALID_DEFINITION
	assert_false(state.can_commit())
	state.validation.status = AbilityGrantValidationResult.Status.OK
	assert_true(state.consume())
	assert_false(state.consume())
	assert_false(state.can_commit())


func test_grant_policy_and_write_mode_values() -> void:
	assert_false(GameplayGrantPolicy.accepts_instancing(true, true))
	assert_true(GameplayGrantPolicy.accepts_instancing(true, false))
	assert_true(GameplayGrantPolicy.accepts_instancing(false, true))
	assert_false(GameplayGrantPolicy.accepts_source(false, true, false))
	assert_true(GameplayGrantPolicy.accepts_source(false, true, true))
	assert_true(GameplayGrantPolicy.accepts_source(true, true, false))
	assert_true(GameplayGrantPolicy.accepts_source(false, false, false))
	assert_eq(
		GameplayEffectWritePolicy.mode_for(GameplayEffectTimingState.Policy.INSTANT, 0.0),
		GameplayEffectWritePolicy.Mode.BASE_MUTATION
	)
	assert_eq(
		GameplayEffectWritePolicy.mode_for(GameplayEffectTimingState.Policy.DURATION, 1.0),
		GameplayEffectWritePolicy.Mode.BASE_MUTATION
	)
	assert_eq(
		GameplayEffectWritePolicy.mode_for(GameplayEffectTimingState.Policy.INFINITE, 0.0),
		GameplayEffectWritePolicy.Mode.CONTRIBUTION
	)
	assert_eq(int(GameplayEffectEvaluator.Mode.BASE_MUTATION), 0)
	assert_eq(int(GameplayEffectEvaluator.Mode.CONTRIBUTION), 1)
