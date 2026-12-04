## Pure commit rules, cost math and scoped chain sequencing.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest


class ChainProbe extends GameplayEffectChainPort:
	var available: bool = true
	var visited: Array[int] = []
	var submitted: Array[int] = []

	func is_available() -> bool:
		return available

	func count() -> int:
		return 4

	func admits(index: int) -> bool:
		visited.append(index)
		return index != 0

	func submit(index: int) -> void:
		submitted.append(index)
		available = false


func test_chain_skips_refused_children_and_stops_after_disposal() -> void:
	var probe: ChainProbe = ChainProbe.new()
	GameplayEffectChainUseCase.run(probe)
	assert_eq(probe.visited, [0, 1] as Array[int])
	assert_eq(probe.submitted, [1] as Array[int])


func test_chain_removal_policy_has_no_gameplay_children_on_teardown() -> void:
	assert_eq(
		GameplayEffectChainUseCase.removal_phase(GameplayEffectRemovalReason.Code.ASC_CLEANUP),
		GameplayEffectChainUseCase.RemovalPhase.NONE
	)
	assert_eq(
		GameplayEffectChainUseCase.removal_phase(GameplayEffectRemovalReason.Code.GRANT_FINALIZATION_FAILED),
		GameplayEffectChainUseCase.RemovalPhase.NONE
	)
	assert_eq(
		GameplayEffectChainUseCase.removal_phase(GameplayEffectRemovalReason.Code.NATURAL_EXPIRATION),
		GameplayEffectChainUseCase.RemovalPhase.NATURAL
	)
	assert_eq(
		GameplayEffectChainUseCase.removal_phase(GameplayEffectRemovalReason.Code.CLEANSE),
		GameplayEffectChainUseCase.RemovalPhase.PREMATURE
	)


func test_commit_semantic_rules_refuse_irreversible_charge_and_cooldown() -> void:
	assert_true(GameplayCommitRules.charge_header(GameplayEffectTimingState.Policy.INSTANT, 0, true))
	assert_false(GameplayCommitRules.charge_header(GameplayEffectTimingState.Policy.INSTANT, 1, true))
	assert_false(GameplayCommitRules.charge_header(GameplayEffectTimingState.Policy.DURATION, 0, true))
	assert_false(GameplayCommitRules.charge_header(GameplayEffectTimingState.Policy.INSTANT, 0, false))
	assert_true(GameplayCommitRules.fixed_debit(-7.0))
	assert_false(GameplayCommitRules.fixed_debit(1.0))
	assert_false(GameplayCommitRules.fixed_debit(-INF))
	assert_true(GameplayCommitRules.cooldown_header(false, true, true, true))
	assert_false(GameplayCommitRules.cooldown_header(false, true, false, true))
	assert_false(GameplayCommitRules.cooldown_header(true, true, true, true))
	assert_false(GameplayCommitRules.cooldown_header(false, false, true, true))
	assert_true(GameplayCommitRules.cooldown_duration(GameplayEffectTimingState.Policy.DURATION, 2.0, 0))
	assert_true(GameplayCommitRules.cooldown_duration(GameplayEffectTimingState.Policy.TURN_BASED, 0.0, 2))
	assert_false(GameplayCommitRules.cooldown_duration(GameplayEffectTimingState.Policy.INFINITE, 3.0, 3))


func test_cost_math_keeps_fraction_and_non_finite_refusals_distinct() -> void:
	var quote: GameplayCostMath.Quote = GameplayCostMath.price(0.25, 80.0, true)
	assert_eq(quote.status, GameplayCostMath.Status.OK)
	assert_eq(quote.amount, 20.0)
	assert_eq(GameplayCostMath.price(1.01, 0.0, true).status, GameplayCostMath.Status.PERCENT_OUT_OF_RANGE)
	assert_eq(GameplayCostMath.price(0.5, INF, true).status, GameplayCostMath.Status.NON_FINITE_VALUE)
	assert_eq(GameplayCostMath.price(NAN, 0.0, false).status, GameplayCostMath.Status.NON_FINITE_VALUE)
	assert_eq(GameplayCostMath.price(-3.0, 0.0, false).amount, 0.0)
	assert_eq(GameplayCostMath.price(3.0, 999.0, false).amount, 3.0)
