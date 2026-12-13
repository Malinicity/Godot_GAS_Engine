## Regression contracts for the empty-cohort hot paths found by GF A/B.
## @meta_license: GAS_Engine Community Use License 1.0
extends GutTest

const POLICY = GameplayAbilityGrantState.PolicyMembership


func test_empty_policy_cohort_tracks_replacement_and_retirement() -> void:
	var registry: GameplayAbilityGrantRegistry = GameplayAbilityGrantRegistry.new()
	registry.bind_owner(913)
	assert_false(registry.has_policy_candidates(POLICY.PASSIVE))
	var spec: GameplayAbilitySpec = GameplayAbilitySpec.new()
	spec.handle = registry.issue_handle()
	var manual: ProbeAbility = ProbeAbility.build(&"Ability.GF.Manual")
	spec.definition = GameplayAbilityDefinitionSnapshot.from_probe(null, manual)
	manual.free()
	assert_true(registry.register(spec))
	assert_false(registry.has_policy_candidates(POLICY.PASSIVE))
	spec.definition = GameplayAbilityDefinitionSnapshot.new()
	assert_true(registry.has_policy_candidates(POLICY.PASSIVE))
	assert_true(registry.has_policy_candidates(POLICY.OWNED_TAG_ADDED))
	var passive: ProbeAbility = ProbeAbility.build(&"Ability.GF.Passive")
	passive.activation_policy = GameplayAbility.ActivationPolicy.PASSIVE
	spec.definition = GameplayAbilityDefinitionSnapshot.from_probe(null, passive)
	passive.free()
	assert_true(registry.has_policy_candidates(POLICY.PASSIVE))
	assert_false(registry.has_policy_candidates(POLICY.OWNED_TAG_ADDED))
	registry.forget(spec)
	assert_false(registry.has_policy_candidates(POLICY.PASSIVE))
	assert_true(registry.policy_snapshot(POLICY.PASSIVE).is_empty())
	registry.close()


func test_empty_replication_cohorts_do_not_hide_one_sided_changes() -> void:
	var empty: GameplayNetState = GameplayNetState.snapshot()
	var populated: GameplayNetState = GameplayNetState.snapshot()
	assert_true(GameplayReplicationUseCase.delta_between(empty, empty).is_empty())
	populated.abilities.assign([3, 2, 3])
	populated.running_abilities.assign([2])
	populated.cues.assign([&"Cue.GF.First", &"Cue.GF.First"])
	var appearance: GameplayNetState = GameplayReplicationUseCase.delta_between(empty, populated)
	assert_eq(appearance.abilities, populated.abilities)
	assert_eq(appearance.running_abilities, populated.running_abilities)
	assert_eq(appearance.cues, populated.cues)
	var retirement: GameplayNetState = GameplayReplicationUseCase.delta_between(populated, empty)
	assert_eq(retirement.revoked_abilities, populated.abilities)
	assert_eq(retirement.stopped_abilities, populated.running_abilities)
	assert_eq(retirement.ended_cues, populated.cues)
