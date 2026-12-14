# HEX-002 — semantic runtime state

> **Status / evidence:** Historical evidence at efaa95a1, superseded for current status by the master forensic backlog. HEX-002 was subsequently closed at 3dca28b4 within the lexical boundary scope; no current graph measurement is implied. Current ASC and effect runtime package paths follow the later structural refactor. See [Master LLM skill / public API](../../../llms.md).


Baseline efaa95a12712de029a13a6035b102ac30f227b0e: user supplied GAS_ENGINE_LOCAL_VERIFY_PASS; 387 scripts, 1721 lexical edges, 17/49 roots reaching native boundaries. No revised measured graph is claimed.

Grant membership now stores GameplayAbilityGrantState. The existing native GameplayAbilitySpec inherits that state, so handle, level, input bindings, dynamic tags and lifecycle counters are not duplicated or synchronized. Native callers explicitly project specs or resolve a semantic row as a native spec. The registry's ordering, exact-row removal and monotonic identity sequence remain unchanged. Native definition and instance fields still live on the subclass.

ActiveGameplayEffect similarly inherits GameplayEffectTimingState, with one attachment flag, one granted-tag receipt and one seconds reading. Virtual policy and turn reads retain live authored semantics, including null-spec fallback. Timing queries consume the semantic base, not the native effect. Native array projection uses Array.assign; cooldown queries reuse one projection. This adds a shallow array allocation when querying time, to be profiled in the performance phase.

Lifecycle commands now carry a GameplayEffectHandle and a canonical semantic removal reason. Native adapter resolves the handle from the owning runtime immediately before invoking its existing remove/tick/expire operation. Invalid or expired handles are no-ops; the existing weak lifetime remains. Native callers and the scheduler substitution regression are updated. Public removal reason ordinals are unchanged. This intentionally changes internal registry, timing and lifecycle port signatures.

Added four GUT regressions and two graph/ownership tests. Existing public ASC-facing methods remain unchanged. No sealed policy files, Graph Core or new UI changes.

Remaining dependency families: native definition/commit validation, ability instancing and publication, effect active membership/index, requirement predicates, chain planning/submission, component context and prepared grants, evaluation/operations/purge publication. Some may disappear transitively in later migrations, but no complete closure or new test PASS is claimed. Full local validation and revised graph are required.

## Subsequent verification — 2026-12-14

This document records its original audit scope and findings; its historical measurements, dispositions and source references are not retroactively changed. The frozen GF-01–07 runtime at `89d8295` passed the four main CI lanes, and the independent OpenRPG host at `3a9fd2d` passed its automated GF-08 gate without modifying the addon. For current status, residual boundaries and exact evidence, use [Verification status](../verification-status.md) and the [master runtime backlog](runtime-forensic-backlog-2026-12-07.md). The historical audit is not a complete current API or production certification.
