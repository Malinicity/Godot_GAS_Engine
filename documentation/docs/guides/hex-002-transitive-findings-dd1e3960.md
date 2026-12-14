# HEX-002 — forensic transitive boundary review

> **Status / evidence:** Historical inventory at dd1e3960; the listed outward routes are not the current graph. HEX-002 was subsequently closed within its measured scope. Use the master backlog for residual architecture, definition and transaction acceptance. See [Master LLM skill / public API](../../../llms.md).


Validated source: dd1e39609ea46432edac1b31377dac2ca937a3b8. User supplied full local verifier PASS and 384 scripts / 1718 lexical edges / 23 of 46 roots with routes to native boundaries. This inventory accounts for every reported root. It is not a second measured graph of the new revision.

| Root | First problematic seam | Disposition in this change |
| --- | --- | --- |
| AbilityCommitContract | Effect definition / native component request | Open: semantic authored-effect contract, preserving fail-closed legal cooldown/component policy |
| GameplayAbilityGrantRegistry | GameplayAbilitySpec owns instance and frozen definition | Open: split semantic grant state and native instance registry; migrate lifetime ownership atomically |
| GameplayEffectActiveRegistry | ActiveGameplayEffect / GameplayEffectSpec | Open: split application row from native effect spec and callbacks |
| GameplayEffectChainRuntime | GameplayEffectSpec | Open: immutable chain plan plus native child-spec construction |
| GameplayEffectRequirementDependencies | GameplayEffect / GameplayEffectQuery | Open: project authored requirements and redirect semantics into an inward predicate model |
| GameplayEffectTimingQueries | ActiveGameplayEffect | Open: independent timing view and duration policy, preserve attached/inhibited and infinite/turn distinctions |
| GameplayEventDispatcher | GameplayAbility | Migrated to scoped handle delivery |
| GameplayAbilityInstancingPort | GameplayAbility | Open: separate instance identity, lifetime and native node ownership |
| GameplayAbilityRulePort | GameplayTagQuery / GameplayTagOwner | Open: typed predicate and cost projections |
| GameplayActivationPublicationPort | GameplayAbility | Open: value notifications and native legacy signal mapping |
| GameplayCostPricingPort | GameplayEffect | Open: semantic cost charge vs native effect materialization |
| GameplayEffectChainPort | GameplayEffectSpec | Open: chain plan and application envelope |
| GameplayEffectComponentContextPort | Native compatibility request/context | Open: distinct semantic component state/authoring bridge |
| GameplayEffectComponentTargetPort | PreparedAbilityGrant / GameplayAbility | Open: opaque prepared-grant receipt owned by native instancing adapter |
| GameplayEffectEvaluationPort | GameplayEffectExecuteData | Open: value evaluation contract and native execution/hook bridge |
| GameplayEffectLifecyclePort | ActiveGameplayEffect | Open: effect identity and membership command contract |
| GameplayEffectOperationsPort | Component apply request / native context | Open: segregate semantic operations and authored callback envelope |
| GameplayEvaluationReadPort | GameplayTagQuery | Removed query dependency; reader supplies current tags; caller evaluates authored predicate |
| GameplayEventDispatchPort | GameplayAbilitySpec | Migrated to scoped handle delivery; payload and native candidates remain at adapter |
| GameplayNetExchangePort | Replication entity port live rows | Migrated to value readings; transitive graph gate |
| GameplayPredictionReversalPort | GameplayAnimationOwnership | Migrated to copied scalar local animation claim; native attribute Resource remains a compatibility seam |
| GameplayPurgePublicationPort | ActiveGameplayEffect | Open: semantic removal receipt and native callback adapter |
| GameplayReplicationEntityPort | GameplayAbilitySpec | Migrated to scalar grant/effect/cue readings |

## Invariants and acceptance

- Public GameplayNetReplication snapshot_of, delta_between and apply retain their existing signatures. Snapshot projection uses no native registry; mode ordinals remain unchanged. The adapter registers only visible effect definitions, and only the owner receives running-ability readings. Wire schema remains unchanged.
- Event dispatcher takes a scoped session. Candidates are captured before publish, in order; nested dispatches own separate snapshots. Adapter preserves native payload, eligibility, callbacks and disposal checks. Internal dispatcher/port signatures and replication snapshot_from changed. No new global state.
- Prediction captures local mixer/ability/activation/animation identity by value. The native adapter checks the current holder before halting; releasing a claim after halt still checks ownership.
- Evaluation reads no authored predicate. LIVE values and tag queries retain existing hierarchy and redirect behavior at the caller.
- New graph checks cover actual reachable paths for migrated application roots; old checks were updated to target the extracted use case. No changes to graph algorithm or sealed policy.
- New local Godot, GUT and complete dependency report mandatory. Remaining native grant/effect/authoring seams are not closed.

The major remaining work is semantic separation of GameplayAbilitySpec and GameplayEffectSpec/ActiveGameplayEffect, and definition/callback separation. A lexical zero alone would not prove engine-independent semantics: inspect Resource/Node references, native ownership, dynamic callbacks, and compatibility paths. Graph Core and new UI remain blocked.

## Subsequent verification — 2026-12-14

This document records its original audit scope and findings; its historical measurements, dispositions and source references are not retroactively changed. The frozen GF-01–07 runtime at `89d8295` passed the four main CI lanes, and the independent OpenRPG host at `3a9fd2d` passed its automated GF-08 gate without modifying the addon. For current status, residual boundaries and exact evidence, use [Verification status](../verification-status.md) and the [master runtime backlog](runtime-forensic-backlog-2026-12-07.md). The historical audit is not a complete current API or production certification.
