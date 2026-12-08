# Master forensic backlog — 2026-12-07

> **Status / evidence:** Current checkpoint: source-level API audit and documentation synchronization only. The S1 coordinator split remains unverified by a fresh local run; no GAP closure or progression to S2 is implied. For game integration use the root master skill and specialized guides. See [Master LLM skill / public API](../../../llms.md).


Source: Continuity Anchor and Master Forensic Audit, 2026-12-07 (20 pages), superseding the earlier 37-finding status while retaining every ID and acceptance criterion. Parent: `15c12396d5c46f9144c65bd9f3766cab547853de`; last complete PASS `827eed8931e389833ea4c314535d4dd373286901`. The previous [forensic audit](runtime-forensic-audit-17490a24.md), [gap audit](runtime-gap-audit.md) and [hexagonal audit](hexagonal-architecture-audit.md) remain historical evidence.

**Not certified.** S0 exact-SHA `e4adcf70fb23d5b75cf15204862c559a90417329`: user supplied GAS_ENGINE_LOCAL_VERIFY_PASS; import and GUT evidence current (Override 2), 241 self-tests, 15 receipts, all static gates and git diff check PASS, graph 415 scripts/1799 edges/0 of 63. 373 nonblocking duplication findings (25987 behavioral pairs omitted). S0 is verified in its scope; S1 is unlocked. This changeset implements an S1 captured-math/lifecycle batch, pending exact-SHA full PASS and graph remeasurement. No Godot run, gate run or graph run claimed for the new SHA. No test removal, gate weakening or Graph/UI work.

V = narrowly verified at recorded historical milestone; I = implemented, integral verification outstanding; A = open; B = blocked. C = static condition; D = documented dynamic failure; R = risk to reproduce; E = missing acceptance evidence. Mixed states retain outstanding criteria, not blanket closures.

## S0 evidence and acceptance

- FA-REG-01: capture once in a scoped dispatch session before tasks; independent readings, retained explicit/empty tags, sender compatibility, nested dispatch and rejection of invalid contexts. Original `test_the_whole_ability_contract_walks_and_leaves_nothing_behind` unchanged. New tests in `test_event_activation_payload.gd`: task mutating world/payload, empty capture, explicit tags, nested one-shot, invalid/uncopyable event, actor without ASC and freed actor.
- FA-REG-02: weak external task subscriptions with individual copies, rechecked membership, finish/dispose release; local plus external delivery retained, public signal signature/cardinality retained. New cross-ASC mutation and source-disposal cases; existing disconnect test now observes real subscription rather than requiring the defective signal hookup.
- Port-order test adds waiting-task phase to its expected trace without relaxing any existing phase. No UID added/changed; no source files removed. Two separate static reviews: source signatures/callers/port boundaries; diff scope/ownership/reentry/tests/LOC/policy integrity. These reviews are not engine verification.
- Public broadcast observers still share their signal copy; custom copy routines must be deterministic and independent. Native actor/optional-object identity stays opaque. No claim of universal immutability or atomicity.
- Required: original focal case + new cases PASS, full `python tooling/local_verify.py` ends with GAS_ENGINE_LOCAL_VERIFY_PASS, zero pending/orphans/unhandled, `python tooling/gates/tests/hexagonal_dependency_report.py` yields 0/N, clean diff and exact SHA. Retain logs. Any failure blocks expansion.

## All 43 forensic findings

| ID | Priority/evidence and actual state | Outstanding acceptance / evidence |
|---|---|---|
| FA-REG-01 | P0 D+C; V e4adcf70 | S0 exact-SHA full PASS; preserve regression coverage. |
| FA-REG-02 | P1 R; V e4adcf70 | S0 exact-SHA full PASS; preserve isolation and teardown. |
| FA-ARCH-01 | V ff6d17a3 | Membership getter/snapshot/dedup; index/model residual. |
| FA-ARCH-02 | A | Native coordinators, actual use cases and ownership, not LOC cosmetics. |
| FA-ARCH-03 | I/A | S1 frame epoch and recursive advance guards; remaining partial wiring/reset ingress/rebind acceptance. |
| FA-ARCH-04 | A | Dynamic dependencies, editor closure, ports/cycles, residual HEX acceptance. |
| FA-DEF-01 | V 7b4c1258, A deep | Costs/ref/query/trigger/Curve built-in freeze; custom and mutable effect children. |
| FA-DEF-02 | V clock 827eed89; V baseline e4adcf70; I S1 | Captured builtin math/layout, timing magnitudes, execution membership, LIVE/query readers; cue/events/chain, custom internals and version compatibility remain. |
| FA-DEF-03 | I/A | Captured spec/AoE reading and frozen built-in capture descriptors; custom and recursive Resource graphs/version acceptance open. |
| FA-TXN-01 | P0 R; I | Cost journal and revisions; indirect writes, ABA, storage/clamp, custom costs. |
| FA-TXN-02 | A; self-purge repair I | Typed purge rollback, failed restore, shared stage/commit/compensate/publish. |
| FA-TXN-03 | V outcome/revision, A | Legacy delta/tag ABA, shared transaction, reconciliation and resync. |
| FA-TXN-04 | I/A | Guards/one-shot virtual debit; callback visibility, terminal publication, shared transaction. |
| FA-LIFE-01 | C/R I/A | Contribution/tick mode and asset/grant compatibility guarded; full semantic version compatibility and latest-math/initial-lifecycle contract open. |
| FA-LIFE-02 | C/R I/A | Expiry checks membership and spec identity after evaluation; base write results/shared transactional rollback remain. |
| FA-LIFE-03 | R I/A | Eager capture for constructed specs, AoE sharing and captured stack type; resource cycle/custom handling remains. |
| FA-LIFE-04 | R A | Ambient owned-charge matching, reentrant overrides, explicit admission ownership. |
| FA-ACT-01 | A | Execution scope owns context/aim/cues/tasks; cancel/retrigger/old completion. |
| FA-ACT-02 | I/A | S0 event admission repair, broader context/custom-copy/execution ownership pending. |
| FA-TASK-01 | I | Exclusive weak group parent/nested claims; matrix ALL/ANY/cycles/lifetime. |
| FA-TASK-02 | I/A | Cancellation guard and S0 one-shot reentry; scope, typed result, churn/terminality. |
| FA-CMD-01 | A | Common ingress for remaining producers, receipts, temporal policy. |
| FA-CMD-02 | V ff6d17a3 | Receipt immutable fields; revalidate model, terminal states, causal trace. |
| FA-CMD-03 | A | FIFO delayed-head behavior, measured fairness/latency/global budget. |
| FA-NET-01 | P0 V ACK, A | Staged native writes, atomicity/publication, failure/resync. |
| FA-NET-02 | P0 V polling, A | Autonomous idle recovery, retry/ACK loss/reconnect. |
| FA-NET-03 | P0 V bounds | 1023/tag and 8192 aggregate/work; revalidate wire/direct/batch after transactions. |
| FA-NET-04 | P0 A | Session handshake, semantic intent dedup, reconnect/key reuse/replay/wrap. |
| FA-NET-05 | P0 A | Effective grant required; distinguish admission vs terminal activation success. |
| FA-NET-06 | A | Recipient privacy, batch preflight, ACK outside batch, 3 peers and partial sends. |
| FA-NET-07 | V outcome, A | Bounds/deadlines/eviction/per-entity/session, unresolved compensation. |
| FA-NET-08 | E A | Real authority + two clients, loss/reorder/dup/privacy/reconnect/late join. |
| FA-QA-01 | A | Existing queue seed 190713/128 and membership; independent transition models. |
| FA-QA-02 | A | Fuzz corpus/seeds/shrinking/overflow/NaN/version/replay; injected faults. |
| FA-TRACE-01 | A | Value-only 256 command trace; full causal IDs and bounded cross-runtime trace. |
| FA-CODE-01 | A | Scene/script/set/loadout/effect grants/network/prediction equivalence. |
| FA-DIST-01 | C A | Check all exit codes, artifact and launch; SKIPPED cannot certify, sealed-policy procedure. |
| FA-DIST-02 | E A | Clean standalone consumer/export/plugin lifecycle OP025. |
| FA-QUAL-01 | A | Classify 373 nonblocking findings and 25810 omitted behavioral pairs; dead code proof. |
| FA-QUAL-02 | R A | Measure linear membership/materialization/indices before changing. |
| FA-QUAL-03 | R A | Global scheduler catch-up budget/fairness and debt without lost ticks. |
| FA-QUAL-04 | E A | Reproducible p50/p95/p99, memory and hot-path profiling. |
| FA-QUAL-05 | E A | Tree, documentation, examples, licences, assets, evidence hygiene. |

## Original defects and architectural milestones retained

| GAS | Residual |
|---|---|
| GAS-001 | Replay/window/schema3 implemented; session and semantic idempotence. |
| GAS-002 | Input actual grant/slot; all activation paths require effective grant and frozen policy. |
| GAS-003 | Single-entity staging; shared transaction, partial writes and postcommit. |
| GAS-004 | Recipient partition; real 3-peer privacy/channels. |
| GAS-005 | ACK/coalescing/retry polling; autonomous resync. |
| GAS-006 | Exclusive group/cancel ownership; churn/scope. |
| GAS-007 | Completion/cancel reason/ALL/ANY; typed outcomes, race/join/await. |
| GAS-008 | Execution identity/revoke; context/cue/task ownership, S0 verification. |
| GAS-009 | Revision/preimage/cost journal; indirect and legacy changes, shared transaction. |
| GAS-010 | Commit guards; full state machine, failure/callback publication. |
| GAS-011 | Deny-by-default exact remote policy; contextual policy and rate limits. |
| GAS-012 | Maintain the supported code-first authoring surface; inspect remaining writers and preserve the Graph/UI restriction. |

HEX-001 composition partial construction/ownership; HEX-002 closed at 3dca28b4 (documented 17490a24), parent 0/63, remeasure without reopening absent evidence; HEX-003 twelve direct cycles removed, transitives pending; HEX-004 tag state separated, redirects/I/O/ports; HEX-005 command port, all producers; HEX-006 composition lifecycle; HEX-007 activation receipt value-only, other contracts pending; HEX-008 dispose networking, sessions/rebind; HEX-009 33 relocated, UID/path compatibility; HEX-010 synchronous publication adapters, postcommit transaction pending.

## Master sequence (all GAP IDs)

| Stage | GAP | Status and next criterion |
|---|---|---|
| S0 | GAP-03/05/09 | V e4adcf70; exact-SHA full PASS and 0/63. |
| S1 | GAP-01/02 | I/A; composition frame guards; residual ownership/ports/cycles/facade. |
| S1 | GAP-04 | I/A; captured built-in math/timing magnitudes/execution layout and AoE; clock/cue/events/chain, custom/component/recursive definitions/version acceptance remains. |
| S2 | GAP-08 | A; shared transactional stages, conflict and postcommit publication. |
| S3 | GAP-03/05 | A; execution-owned contexts/cues/tasks, structured cancel and results. |
| S3 | GAP-09 | A; common typed ingress and deterministic receipts/epochs/backpressure. |
| S4 | GAP-06/07 | A; sessions, effective grants, authorization, idempotence, resync, atomicity, real multiplayer. |
| S5 | GAP-10 | A; independent models, reproducible adversarial/fuzz/regression tests. |
| S5 | GAP-11 | A; strict typing, clean checkout, fail-closed local verifier, seal/receipts. |
| S5 | GAP-13/14/15 | A; causal trace, code-first parity, distribution/export/plugin lifecycle. |
| S6 | Quality | A; whole-tree audit, duplication/dead code, profiling/docs. |
| S7 | Certification | A; all nonblocked acceptance in exact SHA, no SKIPPED. |
| S8 | GAP-12 | B; Graph Core/Compiler/Editor/new UI prohibited until S7 and explicit user authorization. |

S7 requires clean checkout strict import; full GUT, no unexpected diagnostics, leaks/orphans; independent models/fuzz with seeds; real 3-peer transport; reproducible performance and memory; standalone addon consumer, actual exports and launch, plugin disable/re-enable OP025, licence/dependency/docs/tree audit; every nonblocked finding accepted or evidentially justified. Historical receipts do not certify a new SHA. Keep GDScript, code-first, typed semantic interfaces, inward dependency direction, explicit ownership, no CI, no branch, no sealed-policy alteration. Continue in cohesive main commits with two pre-commit review perspectives.

## S1 captured-math and entity lifecycle batch

- Parent verified: `e4adcf70` as above. Detach exact built-in modifier, scalable/caller/attribute/custom magnitude wrappers, typed attribute reference and capture descriptors; retain captured math layout and timing magnitudes across AoE copies. Evaluator, LIVE registry, execution slots and modified-attribute query consume the captured layout. Native effect identity remains the original resource for query/wire compatibility. Custom calculation identity is preserved, including external signals.
- Registered capture identity still keys each slot; a detached reading fixes its actor, policy and attribute. Alias mapping allows a built-in magnitude and a custom execution referring to the same authored capture to share the canonical slot.
- Composition rejects recursive frame advancement and stops old-generation stages after reset/disposal. Stack candidate checks prevent switching contribution to tick mode or vice versa and preserve existing stack policy tests; expiry rechecks membership/spec identity. No universal transaction or semantic version compatibility claimed.
- Eight new GUT cases in `test_effect_lifetime_definition.gd`: periodic edits, frozen runtime reading, incompatible stack write mode, captured query layout, capture descriptor, AoE sharing and composition reentry/reset epoch. Existing tests retained unchanged.
- Static review scope: native caller migration, capture identity, ownership, custom extension compatibility, test inventory, LOC and sealed-policy write set. No dynamic result claimed. Custom callbacks and custom subclasses remain opaque; their internals are not sealed by this batch. Native clock policy reads, remaining cue/event/chain semantics, recursive Resource graph handling and full residual architecture/ports are still S1 obligations. Require exact-SHA full local PASS and new graph measurement before the next batch. S8 stays blocked.


## S1 follow-up: migration and captured lifetime outputs

Canonical repository: this GitHub repository, main only; no branch creation, alternative branch changes, force push or GitLab writes. User's log at `039e2f435c77138634baf77c6065e3f6f3ccef71`: policy seal, 241 self-tests, 15 parity receipts, project/product, LOC, test location, magic-string and Godot import PASS; duplication FAIL (1 blocking finding, 374 total, new masked pair 0.903 between attribute/custom magnitude copy); GUT FAIL (no failing test details in supplied log); lexical graph 415 scripts, 1810 edges, 0/63. Do not certify this parent. Follow-up removes shared scalar-copy logic from the two magnitude wrappers through a typed common base, avoids capture script self-preload, captures clock policy/cues/events/direct additional-effect edges, guards periodic writes after reentrant evaluation and adds three regression cases. Existing custom callback identity, initial stack lifecycle policy and child admission semantics are retained. Native custom component internals, recursive definition graph and complete semantic stack versioning are not certified. No changes to gates or Graph/UI. New exact-SHA full verification remains required; GUT failure root cannot be confirmed without its detailed log.


## S1 follow-up: UID pairing, callback parameter ownership and predicate compatibility

Parent `6ccc76142c2ba131906b2639d750b35d4474e71a`: policy seal PASS; self-tests 240/241, missing tracked `gameplay_shaped_magnitude.gd.uid` is the sole reported failure. Remaining static gates did not run after that failure. Import PASS and GUT FAIL are recorded evidence, not newly completed stages; no per-test GUT detail supplied. Lexical graph 416/1814/0 of 63. New batch adds the missing stable UID and captures built-in chance, target predicates, cancel query, custom-requirement reference and grant descriptors while keeping custom callback identity. Component slot readers detach built-in parameters; authored resources remain editable. Built-in tag query snapshots break cyclic expressions and preserve fail-closed verdict; structurally different persistent predicates/effect filters cannot merge stack receipts. Stack growth/refresh/expiration and explicit restacking recheck current membership/spec/count after evaluation, and fresh apply checks availability after preparation and evaluation. Four regression cases added. Full custom component immutability, child graph versioning, complete stack semantic versioning and transactional callback/rollback guarantees remain open. Do not infer GUT PASS or duplication PASS. No policy edits, branches or Graph/UI work.


## S1 follow-up: reset admission and scheduler generation barrier

Parent `28fb5b1e3930982c7c6279d76cec370501a607c7`: policy seal PASS; 240/241 self-tests, sealed textual assertion in test_delivery_retries_and_captured_clock_rules failed because the guarded rollback used its original-spec alias instead of the required active.spec expression. UID pairing now passes. Graph 416 scripts/1819 edges/0 of 63. Static gates after self-tests and fresh Godot/GUT were not reached; recorded GUT still FAIL. This batch restores the real active.spec rollback only after identity/membership/count checks, retains the protected stale-spec branch, introduces explicit admission separation from teardown publication, refuses public effect/event/grant/activation/press admission during reset/disposal, makes command event receipts reflect actual admission, and suspends/rejects nested scheduler advances across reset generations. Three regression tests, all previous tests preserved. No policy/test alterations in tooling. In-flight application transactions crossing a completed reset, custom callbacks, full semantic versioning and residual direct runtime ingress require further work. S1 remains open; S2 and Graph/UI not started.


## S1 follow-up: generation ownership across provisional effect application

User receipt at `e01889de1280e5cb561378d22359f0d65b37c592`: policy seal, 241 self-tests and project invariants PASS; product identity FAIL on the old migration URL in this backlog. Documentation-only parent `02a59a616c8f60ca28c6674ee0e3b652bd293345` removes that forbidden token; README and backlog scanned against the sealed identity tokens. Later gates and fresh Godot/GUT were not reached. Last observed graph 416 scripts/1819 edges/0 of 63. This batch adds effect generation checks around callback-bearing preparation, capture and evaluation; registers provisional purges before staging; restores their rows silently before reset cleanup so old rollback cannot resurrect them; reserves contribution order before evaluation; guards overflow after callbacks. Two adversarial regression cases (purge reset and nested application order). Existing public begin/rollback entry points retained; no sealed policy or gate-test changes. Full atomic attribute writes and callback publication/compensation (including reset during commit publication), additional deep definition contracts and residual ingress still need acceptance work. No fresh full verification claimed.


## S1 structural refactor: coordinator packages and canonical query identity

User receipt at `2c2eea9a8bed8088b10e3557a0f8f3dfbd724c57`: policy seal, 241 self-tests, invariants, product identity, 15 parity receipts, parity self-test, LOC and test-location PASS; magic-string FAIL on the shared query class literal. The editor now references the native query identity constant. No duplicate literal, no editor behavior change. The two large coordinators are relocated into same-stem packages; the original script UIDs move with the public classes and the old script/UID paths are removed. ASC preserves its Node-facing signatures, exported fields, signals, virtual overrides and one composition through typed inherited API facets. The effect runtime keeps one state owner and delegates application and execution to focused stateless collaborators, with lifecycle/removal in the facade. Architectural test paths and dependency-report native boundary recognition follow the relocation; checks cover every runtime module and assert all package files are below 450 lines with a UID. The sealed gate implementations and policy remain unchanged, including obsolete path exceptions which no longer apply. Fresh full verification remains required, particularly the previous recorded GUT failure; no new runtime certification claimed.

## Consumer API contract audit

At `5a45564ca6bae4c89b2e1842bef9a25abd74e855`, the public integration surface was statically audited for the root [master LLM skill](../../../llms.md). See [API forensic audit](public-api-forensic-audit-2026-12-07.md). Quickstart updated to script grants and typed outcomes. Documentation-only; S1 status and outstanding runtime verification unchanged.

## Documentation synchronization

Complete recursive documentation inventory aligned with the root master skill: 45 Markdown documents and six category configuration files. Current consumer contracts, code-first examples, typed outcomes, historical evidence boundaries and verification limits are documented. See [public API audit](public-api-forensic-audit-2026-12-07.md#full-documentation-alignment--follow-up). This is documentation-only; no S1 acceptance state, runtime source, gate, test or branch change.

## S1 follow-up: obsolete LOC exemptions and generation-scoped publication

User receipt at `5a45564ca6bae4c89b2e1842bef9a25abd74e855`: policy seal PASS; 240 of 242 self-tests passed, both failures were obsolete length exceptions naming the deleted flat ASC and effect runtime scripts. The graph measured 423 scripts / 1867 edges / 0 of 63 roots reaching native boundaries. Later gates and fresh Godot/GUT did not run. Documentation-only commits followed. This batch removes exactly the two dead length exceptions and updates only the corresponding policy hash, keeping the 450 LOC default, all other thresholds and allowances, the verifier and all existing tests unchanged. This is a tightening of policy, not a bypass.

Application and periodic publication now revalidate generation and admitted spec/row identity at stage boundaries. Effect event delivery uses a captured list and stops when reset retires the generation. Chain iteration and materialization retain the initial generation; the second removal chain cannot start in a newer generation. Two new regression cases exercise reset during added publication and the first event in a multi-event application. An already committed receipt is not retroactively treated as uncommitted merely because a listener removed it. Reentrant attachment/detachment internals, individual adapter callback loops and full transaction compensation remain open; no fresh runtime or complete gate certification claimed.

## S1 verification follow-up: chain materialization assertion

Receipt at `aa959104336ffb46e58ffa741f214c152ec7c4d0`: policy seal PASS; 241/242 self-tests passed. The only failure was the literal assertion for inline child construction/submission in the transitive architecture test. The runtime now materializes the child, checks its generation, then submits it. The assertion now requires that exact ordered guarded sequence and generation-aware availability, retaining the native adapter and inward dependency checks. No runtime or sealed policy changes. Graph: 423 scripts / 1868 edges / 0 of 63 roots reaching native boundaries. Fresh full verification still required; the historical GUT failure was not a new run.

## Local verification performance

The former local driver ran the complete static gate chain twice on success (including the expensive duplication comparison), and even launched Godot after a failed initial gate. The local driver now checks the policy seal and project invariants before running Godot, runs import and GUT in their required order, restores configuration as before, and calls the unchanged canonical full runner once against the final checkout. The full runner still checks every gate, all reports, engine fingerprints and the Git diff; an engine failure cannot short-circuit static diagnostics or produce a local pass. Preflight failure skips engine execution and retains canonical gate diagnostics. Prior engine logs and receipts are cleared before a run. Start/elapsed messages identify engine-stage time and total local time. The trade-off is that static findings beyond preflight are reported after the engine stages.

Duplication matching now uses exact set cardinality and multiset overlap identities, ordered owner combinations, and defers finding-category lookup until a finding is retained. Candidate coverage, comparison thresholds, kinds, suppression counts, sorting, exemptions and blocking semantics are unchanged. New equivalence and orchestration tests cover scoring, candidate caps/languages, failure and single-run paths. The seal is renewed for only the changed driver and matching module. Full repository timings and full verification await local execution; no fresh Godot/GUT result claimed.

## S1 follow-up: runtime regressions, documentation and verifier evidence (2026-12-07)

- Parent: `4b10bc8fa9cbfe2436dd2daccf87520853e9e448`. Latest supplied local run: 131.0 seconds, Godot import PASS, 249 gate self-tests PASS, 15 parity receipts PASS, duplication PASS (373 nonblocking findings), git diff check PASS; GUT FAIL with 41,754 passing assertions and 43 failed assertions/collection failures. One shard had unknown orphan count; the aggregate printed zero, so zero leaks is not established. Four documentation checks referenced obsolete README sections; another test script failed to parse after an attribute-set API change. Tests now validate the actual linked guides and direct-target script/scene grant examples.
- Corrected the stacking refusal setup to remove the live attribute using the typed API and assert a real evaluation refusal. S1 also separates stacks whose captured ability grant definitions no longer match, preserving each active receipt's handles and removal policy. Added regression tests; custom resource internals, recursive effect graphs and general transaction guarantees remain outstanding.
- Tooling: failure-only detail is printed by the GUT runner; duplicate summary lines are collapsed without changing the underlying diagnostic checks. Unknown shard counts stay unknown; failed shard output is retained unless explicit cleanup is requested, and fast mode cannot print the full-pass token. Only the modified driver hash is renewed; no gate configuration or threshold is relaxed.
- S1 remains the active block (GAP-01/02/04, FA-ARCH/DEF/LIFE). Full local verifier and lexical dependency measurement on this exact commit are mandatory before any S2 implementation or certification. S2/GAP-08 is the common transaction journal, atomic commit/compensation/publication, injected failures and FA-NET-01 integration. No Graph Core, UI or CI changes.

## S1 verification follow-up: diagnostic console and canonical identities

User receipt at `67f076c3b7ca27fa28fb04fad529168b727d1b9f`: Godot import PASS; GUT PASS (41,841 passing assertions, zero failures, pending and orphans); 251 gate self-tests, project invariants, identity, 15 parity receipts, LOC, test location and duplication PASS (373 nonblocking findings). Full verification FAIL solely on the two repeated literals in the magic-string gate. No fresh git-diff stage or dependency graph result supplied. This change centralizes the exact built-in scalar identity check and reuses the existing unknown token without changing the gate policy. The local driver requests compact static output: passing stages keep their complete receipts but print only headings/status; failing stages print full output. Failed Godot processes print complete captured diagnostics without an arbitrary line cap, with shard identity and exit code; timeouts retain partial output. Added console and mirror-detection regression coverage. No runtime certification on the new SHA, no S2 progression, no policy exceptions or relaxed checks.

## S2 / GAP-08 transaction migration (baseline 05cd6a77)

User verified `05cd6a777807aa0aec5e70c02f6b50a4bfcb5b1c`: GAS_ENGINE_LOCAL_VERIFY_PASS, 41,841 assertions, zero failed/pending/orphans, all static gates, import, git diff and current evidence PASS; lexical graph 423 scripts / 1868 edges / 0 of 63. This is a verified baseline, not complete semantic S1 closure. S2 is admitted; S8 remains blocked.

This changeset binds staged native base writes to storage identity and monotonic revision, validates whole batches before writing, rejects duplicate/nonfinite/stale rows, and routes fresh effects, periodic ticks, stack reapplications, expiration/restack and owned costs through the existing journal's common batch entry. Recomposition refuses to overwrite a value changed in its clamp callback. The native replication adapter stages all attribute rows before any write, checks storage revisions and tag counts, installs base/current and exact tag counts without signals, and publishes recorded mutations only after native commit. The application port refuses batches on adapters without an atomic implementation. Replication base-only previews use candidate base and current standing contributions; custom clamps reading sibling storage during preparation see precommit state. Added five GUT regression cases for ABA, nonfinite batch refusal, valid batch, native observer visibility and invalid replication rows. No gate/policy changes.

Remaining S2 acceptance (not closed): provisional purge publication and compensation across arbitrary callbacks, indirect/custom cost mutations, common journal for legacy prediction deltas and tag ABA, complete lifecycle/admission ownership, dependency-aware clamp and rollback semantics, network reconciliation/resync and failure injection after publication. Native callback side effects during preparation cannot be rolled back generically; postcommit callbacks may create later state. No fresh Godot or gate execution available for this SHA; exact-SHA full verification and graph required. FA-TXN-01/02/03/04, FA-LIFE-02/04 and FA-NET-01 remain I/A.

## S2 follow-up: substituted replication ports, typed purge settlement, tag ownership

User receipt at `e0fc6f0c4dfe4bf369b4b8812d98fdc0f724340a`: all static gates, Godot import and git diff check PASS; GUT FAIL with 41,840 passing assertions, 10 failures, zero pending/orphans. Shard 10 failed six assertions because MemoryReplication had not migrated to apply_atomic; shard 27 failed four assertions/diagnostics because Replica refused the new port and the test indexed an absent ACK. Lexical graph 423 / 1880 / 0 of 63. The existing adapter-substitution and ACK assertions are preserved; both in-memory adapters now implement the atomic capability, including fault injection before publication. The ACK test guards indexing after its original count assertion. No fail-open compatibility fallback.

Purges now distinguish no-work, committed, restored and failed compensation; reject failed provisional recomposition; do not recreate a tag reference that was absent at extraction; validate restored row and handle identity; propagate a distinct ROLLBACK_FAILED result. Tag state has a constant-space monotonic ownership revision, invalidated by authoritative equal readings; replication checks it across staging. A new guarded tag_write factory captures native storage identity/revision and refuses ABA and newer authority readings. The count-only tag and delta prediction constructors are retained for compatibility and still cannot prove ownership. Global tag revision deliberately conflicts conservatively across unrelated changes; dependent multi-operation prediction compensation remains open. Added five regression cases (including injected tag failure and repeat purge settlement). No changes to sealed tooling, thresholds or Graph/UI. Remaining S2 work includes complete purge publication ordering and cross-callback compensation, shared transaction for indirect/custom cost and legacy prediction operations, explicit owned-charge admission, reconciliation and broader failure injection. No fresh Godot or gate result claimed.

## S2 preflight regression correction

Local receipt for `eee53a06d2853cbe7c143b8dedd6cc7db9ff17fb`: engine stages not started because five own-enum Settlement annotations were unqualified; gate-self-tests and project-invariants refused the same issue. Duplication found one blocking masked pair (0.951) between guarded tag ABA and owned reversal tests. Other reported static gates PASS; lexical graph 423 scripts / 1881 edges / 0 of 63. Corrected all five annotations to GameplayEffectPurgeTransaction.Settlement and extracted one shared tag-prediction setup for all three existing regression scenarios, retaining their assertions. No gate changes, allowlist expansion or runtime feature removal. GUT remains unverified for this baseline and its correction; S2 stays open.

## S2 strict call-site regression correction

User receipt for `78d12bca6f4de2f00e6002254d5784e4851e7244`: Godot import PASS, but GUT collection mismatch (3/4 scripts, 85 passing assertions in the reported shard, one collection failure, orphans unknown). The accompanying parser trace identifies test_runtime_integrity_boundaries.gd:66, arguments 3 and 5 of write_attribute: Dictionary.get returns Variant, while the method requires float under unsafe_call_argument. The same call pattern existed in the MemoryReplication substitute in test_dependency_inversion.gd. Both test adapters now explicitly convert the validated numeric dictionary values to float before calling the typed port. No tests removed, warning suppression added, or gates changed. Reported lexical graph 423 / 1881 / 0 of 63. Runtime and full exact-SHA verification remain pending; S2 is not closed.

## S2 local identity and strict dictionary access correction

User receipt at `a1ca923c2980e4e87144e085ea15ea55d7991917`: all static gates and Godot import PASS, GUT FAIL 41,735 passing assertions / 3 failures / unknown aggregate orphans, graph 423 / 1881 / 0 of 63. Shard 9 detected ObjectID access in the prediction operation; shards 10 and 27 could not collect the substituted replication suites because float(Variant) also violates unsafe_call_argument. Both adapters now read typed dictionary entries only after has(), without Variant conversion. Tag receipts capture a typed opaque local identity allocated by the pure tag state, compared through the reversal port; the token retains no state or ASC and never travels. The existing reversal regression also verifies rejection of a different storage with an identical count and revision. The networking identity test and strict warning policy are unchanged. No new functionality outside these fixes, no claim of Godot execution or S2 closure.

## S2 admission commit ordering and explicit dirty-cost compensation

User verified `4aae7bd60c272b8e701023cddea7385740b320b7`: GAS_ENGINE_LOCAL_VERIFY_PASS; GUT 41,878 assertions, zero failed/pending/orphans, import and static gates PASS, 128.49 seconds total; lexical graph 423 scripts / 1884 edges / 0 of 63. This is the exact verified baseline. Fresh admissions now commit base mutations and register persistent rows before settling provisional purge and emitting its callbacks; a failed batch rolls back the still-open purge. A callback changing state after commit is not a retroactive refusal. Stack reapplication passes the purge receipt into the commit path, installs the replacement and clocks before purge publication, and defers external binding callbacks until after settlement. Existing overflow semantics retained; bindings and initial attachment/current recomposition still need full postcommit publication treatment. Cost transactions capture the effect runtime generation and refuse new debit admission across a reset; native compensation retains last-write ordering and binds synthetic rollback writes to exact storage/revision. Custom costs may explicitly report REFUSED_NEEDS_ROLLBACK through a typed commit_checked outcome; the refused dirty cost is compensated before earlier custom costs, native writes and cooldowns. The legacy bool contract remains compatible. Added two integration regressions for a cleanse observer that rewrites the charged attribute, and dirty custom cost refusal. No policy changes. Remaining S2 includes complete native current/tag/attachment publication atomicity, explicit nonambient owned-charge admission, custom legacy/indirect write reconciliation, legacy prediction, autonomous resync and failure injection. Fresh SHA not executed in Godot here.


## S2 native publication, explicit debit admission, guarded prediction and recovery

Verified parent `79ef52c31da4af015944da8d9462c65905f8d78a` from the user's local receipt: GAS_ENGINE_LOCAL_VERIFY_PASS, GUT 41,886 passing assertions / 0 failures / 0 pending / 0 orphans, 136.93 seconds, lexical graph 423 scripts / 1885 edges / 0 of 63 roots. No gate or seal changes.

Native effect attach, detach, cleanup, fresh admission and stack reapplication now stage tag counts, contributions, attachment identity and current recomposition before publication; purge/incoming current changes are coalesced, tag receipts carry ancestor counts, replication and explicit tag-count writes share the native receipt path. Publication checks generation and suppresses superseded attribute receipts; temporarily purged live bindings no longer resolve against detached storage. External pre/post hooks can still perform arbitrary writes; no claim of rollback for arbitrary callback side effects or full transaction isolation across independent gameplay callbacks.

Owned costs no longer use ASC ambient admission state. An explicit one-shot GameplayOwnedCharge constructs the exact journal-bearing spec; an ordinary application cannot consume the capability, even when effect and level match. Custom ASC subclasses that intercepted debits through apply_gameplay_effect must migrate that policy to admits_owned_charge(effect, level). The normal effect API is unchanged for ordinary applications.

Prediction factories predict_base, predict_cost and predict_tag capture native storage and actual committed revisions. Native legacy delta/count-only inverses refuse rather than overwriting authority; explicit injected ports retain their own reversal contract. Adjacent proven receipts rebase after successful compensation, and the journal retires operations before callbacks, routes nested windows to their recorded entities and returns the unresolved entity set. Existing native example/test callers that performed blind inverse writes are migrated. Arbitrary custom costs and callbacks still require an explicit compensation contract.

Wire schema is now v4 (five kind bits, eight presence bits); STATE_RESYNC carries a positive correlation ticket, echoed by a full authoritative snapshot. Unresolved prediction debt requests a recipient-scoped snapshot, rejects unrelated readings/deltas while awaiting recovery, and retries on a paced local clock. Authenticated authority requests are scoped to the requesting peer's visibility; repeated tickets and ACKs do not apply state twice. Transport-backed missing baselines and failed writes request recovery; active ASC frame processing drives periodic retry and headless/manual hosts can call state.poll_recovery(). Recovery does not replay arbitrary external side effects or guarantee delivery without an active transport/poll. Both peers must upgrade together; v3 packets are rejected. Added codec and end-to-end recovery regressions plus native atomic publication, explicit debit and guarded prediction tests. No local Godot execution available for this SHA. Exact-SHA verification and semantic stress/failure injection remain required; S2 is not certified closed.


## S2 publication subscription and preflight regression correction

User receipt for `a46c22da69e20904391ee8ca324c5f576032fb4e`: Godot import PASS, project invariants, seal, parity, magic-string, duplication and test-location PASS. Gate-self-tests failed one of 252 because the routed settlement renamed the local reversal target and expanded the outcome constructor; LOC refused tag_write's sixth parameter. GUT reported 41,912 passing assertions, 1 failing assertion, 0 pending/orphans; shard 8 failed the existing indirect LIVE magnitude cycle diagnostic. Lexical graph 423 scripts / 1907 edges / 0 of 63 roots. Total local verification 176.15 seconds.

The shared journal settlement retains the actual checked target name and the three-argument value-only outcome for unrouted/no-entity cases, while preserving routed entity debt. tag_write retains its five-argument API; predict_tag validates the before/after revision and records the preimage explicitly. Native LIVE subscriptions are installed after tag/contribution/current state is committed but before incoming tag/attribute publication; cues and clocks remain afterward. Stack refresh uses the same ordering. External dependency discovery is checked for retained row/spec ownership before attaching handlers. The existing indirect-cycle test is unchanged, and a regression covers a new live capture changed during tag publication. No sealed tooling, thresholds, gate assertions or existing tests were removed or weakened. Fresh full Godot and gate results are not available here; S2 certification remains open.


## S2 adversarial settlement and recovery verification block

Exact verified baseline `2d1995ccb1bc24ee793fe421fa047b1e7d770c8a`: GAS_ENGINE_LOCAL_VERIFY_PASS, 41,915 passing assertions, 0 failed/pending/orphans, 179.64 seconds; lexical graph 423 scripts / 1907 edges / 0 of 63 roots. All reported gates and import passed.

The follow-up identified and addresses these concrete faults:
- FA-TXN-01 / FA-LIFE-04: a post-execute hook now has a short-lived explicit write_owned_dependency capability for dependent native debits. These writes share the original journal, use actual clamped bases, and cannot be reused after the hook. An admission refusal is separate from failed compensation. Owned writes are checked again after effect/custom-cost callbacks so success cannot silently adopt a superseding write. Arbitrary unowned listener writes remain outside the debit by design, rather than being blindly restored.
- FA-TXN-02: purge compensation restores tag references only for successfully restored row ownership, not for a conflicting row already registered. Terminal restoration failure remains explicit.
- FA-TXN-03: regression coverage for three adjacent native receipts and independent predictions conflicting on the same storage, with no blind inverse.
- FA-TXN-04 / FA-LIFE-02: a superseded attribute signal cannot execute its old dependency hook after a nested write/reset. Native replication uses the same checked publication adapter. Stack expiration settles native state and clocks before external binding discovery and publication.
- FA-NET-01: a failed correlated reading rotates its ticket and defers the request until the retry clock, avoiding a synchronous retry loop and a permanently frozen invalid snapshot. Recovery requested during native publication is not discarded by the outer commit. A no-ACK transport can recover a lost response with the same ticket, whereas a completed ACK ticket does not restart delivery. Idle pending retry preserves the exact sequence and ticket.

Added focused failure-injection cases to existing suites; no tooling, gate thresholds, policies, Graph Core or UI changed. The full Godot/GUT and static-gate verification of this commit is still required. This is not a blanket certification of arbitrary hook side effects, dependency-aware clamp transactions, every cross-entity recovery/session case or all forensic acceptance criteria. Retain S2 open pending verification and review of those residual contracts; do not mark S3 or Graph Core authorized by this commit.


## S2 residual guarantees: dependency planning, callback ownership and entity isolation

Verified baseline `5d5fe543953b04946c5fe00be55deb4dbcdc1b95`: GAS_ENGINE_LOCAL_VERIFY_PASS; 41,967 passing assertions, 0 failed/pending/orphans; 182.49 seconds; lexical dependency report 423 scripts, 1912 edges, 0 of 63 roots.

- Declarative AttributeSet.dependent_upper_bounds defines dependent-to-limiting attribute relations. A topological plan validates missing names, ambiguous references, cycles, finite results and storage revisions before committing. The new dependency plan resolves transitive limits from planned currents, with independent pure clamp hooks; direct writes publish only after all planned base/current values are installed. Effect admission and stack replacement preflight projected contributions. Implicit durable clamp writes from native cost batches join the cost journal. Provisional purge recomposition does not trim durable bases. Authoritative replication rejects readings inconsistent with declared bounds rather than silently deriving a different local projection. Scalar prediction receipts with additional sibling base writes demand authoritative reconciliation.
- Storage write fences detect sibling mutation or replacement during pre-base/pre-execute hooks, and unauthorized durable writes during explicitly owned post-execute hooks. The dependency capability is one-shot; compensation restores only still-owned writes. Arbitrary external side effects, legacy post-attribute repairs, custom code outside these checked boundaries and deliberate direct access to public resources are not sandboxed. Legacy sets remain compatible; migrating sibling-dependent clamps to the declarative contract is required for its guarantees.
- Routed prediction rejection pins destination identity/generation before compensation callbacks, checks it again before using the destination, and does not transfer unresolved debt to a replacement occupant. Recovery tickets are per entity; retiring an unrelated entity no longer invalidates the active publication. Requests for another entity during publication are retained for polling. This is not a wire-level session/incarnation protocol; authenticated session and entity reuse replay protection remains S4 scope.
- New regression tests cover transitive bounds, cycle rejection, owned implicit debits, unauthorized pre/post writes, scalar prediction sibling debt, cross-entity recovery tickets, unrelated entity retirement and occupant replacement.

No sealed tooling, gate thresholds, wire schema, Graph Core or UI changes. Full local verification of the new commit remains mandatory. No claim of universal isolation from arbitrary gameplay code or complete S2 certification before that evidence. Verify the new paths against the project invariants, typing, dependency gates and Godot/GUT before proceeding to S3.


## S3 activation, task, command and performance hardening block

Exact user-verified S2 baseline `bd08c0f610ad48325aefb88312679f45f93d2d7b`: GAS_ENGINE_LOCAL_VERIFY_PASS, 42,038 passed, 0 failed/pending/orphans, 260.75 s total / 239.43 s GUT; graph 425 scripts / 1929 edges / 0 of 63 roots. S2 verified within the declared native/legacy contracts.

- GAP-03 / FA-ACT-01/02: a native activation scope owns context, aiming connections, persistent-cue identities and independent terminal outcome across PER_ACTOR reuse. Scoped cooperative commands guard end/commit/target delivery after authored suspension. Cancelability override resets on new execution. Admission rechecks grant identity after custom context copying and gates; instantiation checks registration after scene callbacks. Native activation-owned tag changes stage together before publishing. Tag cancellation snapshots activation identities across callback churn. Multi-target effect application stops after the captured activation retires.
- GAP-05 / FA-TASK-01/02: prepared tasks retain their creation-time activation identity; registry refuses stale registration, dispatch checks current scope, and target data is independently copied. Terminal receipts preserve state/reason/activation ID. Nested group cancellation retains the reason and rejects invalid composition modes. External event task dispatch checks scope. Existing inactive legacy tasks remain supported; arbitrary raw authored callbacks must use the cooperative scope contract.
- GAP-09 / FA-CMD-01/02/03: new captured context/event/target payloads through typed port envelopes, scoped cancellation, immutable receipt timing/epoch fields, next-flush causal cutoff, explicit strict FIFO and ready-first delivery, per-flush cap and rotating global automatic frame allocation. Existing immediate input/network/tag/effect calls retain synchronous semantics; they are not all routed through a deferred queue or counted in its global budget. Full producer-wide causal trace and immediate ingress unification remain acceptance work under FA-CMD-01/FA-TRACE-01, S4/S5. No claim that the queue is a transaction over arbitrary callbacks.
- Performance: storage index reads native attribute data directly and supplies one storage projection per fence boundary; packed revision arrays replace one RefCounted per attribute. Exact identity, current/base revisions, ABA, sibling mutation and explicit ownership checks remain. Idle automatic queues skip frame allocation. This removes duplicated lookup/allocation work in a plausible hotspot; wall-clock regression recovery must be measured on the user's Windows/Godot environment, not inferred from a source review.
- Regression cases: same-scope terminal outcomes, retired scope commands, reentrant activation-owned tag cancellation, stale prepared tasks, immutable task terminal reason, 100-cycle task churn, copied captured events and contexts, target/cancel against ended or replaced activation, ready-first latency/ordering, deterministic rotating global cap over 260 queues, equal-value ABA and storage replacement fence detection.

No policy seal, gates, wire schema, CI, Graph Core/Compiler/Editor/UI changes. Full exact-SHA Godot/GUT and static gates required. S3 implementation block is pending evidence; do not certify complete S3 or measured performance recovery before local verification and review of remaining immediate-ingress/trace and arbitrary authored cooperative-scope boundaries.

## S3 verification and compatibility regression repair

User receipt for `92adcba60d55429e221f252e5d8b2667ef80b810`: all static gates and Godot import PASS, GUT FAIL 42,419 passing assertions / 4 failures / 0 pending / 0 orphans, 147.09 s GUT and 152.52 s total; lexical graph 427 scripts / 1952 edges / 0 of 63 roots. Two commit watchers were bound to a synthetic zero activation identity; a legacy direct target handover lost its object identity; manual frame advancement consumed a shared automatic frame quota. Preserve all existing assertions. Scope tasks only to issued positive execution IDs, preserve legacy synchronous target identity outside a real active execution while isolating real execution listeners through a captured baseline and per-listener copies, and route manually driven ASC steps through their explicit local cap. Two additional regression cases cover multiple manually stepped entities and independent scoped target readers despite callback mutation. No policy or gate changes. The 41.5% shorter total verification is provisional because GUT failed. S3 remains open until exact-SHA PASS and residual acceptance review; S4 and Graph/UI remain blocked.

## S3 regression verification checkpoint — 2026-12-08

User-supplied full local receipt after the correction at expected HEAD `53ee8650c6f89e2a57e5a18ee1be1125a39a0653`: GAS_ENGINE_VERIFY_PASS and GAS_ENGINE_LOCAL_VERIFY_PASS; Godot import and GUT current; GUT 42,432 passed / 0 failed / 0 pending / 0 orphans in 162.13 s; full local verification 167.64 s. Remote main was independently confirmed at this SHA; the pasted local receipt does not include git rev-parse HEAD, so exact local SHA association remains based on the preceding pull instructions. Lexical dependency report: 427 scripts / 1952 edges / 0 of 63 roots reaching native boundaries; not a proof of dynamic isolation. Against the user-verified S2 baseline bd08c0f, elapsed full verification fell 35.71%, GUT fell 32.28%, and passing assertions increased by 394. This validates observed suite-time recovery, not isolated runtime latency/memory or reproducible percentile profiling. Four reported regression assertions no longer fail; original checks and new regression cases retained.

S3 verified implementation checkpoint, not blanket GAP closure: common typed immediate ingress and producer-wide causality (FA-CMD-01, FA-TRACE-01), scheduler latency and fairness under mixed workloads (FA-CMD-03 / FA-QUAL-03), task/activation lifecycle adversarial acceptance and cooperative raw-await limitations (FA-ACT-01/02, FA-TASK-01/02) remain subject to residual review. Preserve existing immediate synchronous semantics and documented legacy contracts; do not claim arbitrary callback sandboxing. S4 remains gated by S3 residual review; S5/S6/S7 remain open; S8 stays blocked. This entry changes documentation only and does not claim fresh verification of the documentation commit.

## S3 residual guarantees implementation block — 2026-12-08

Parent documentation checkpoint `d573ea502f470b8b159a9c63fbe87f8a8ac56004`; last user-observed dynamic PASS 42,432/0/0/0, 167.64 s, 427 scripts/1952 edges/0 of 63. Changes below form one cohesive main changeset; no claim of execution of Godot or the sealed verifier in the connector environment.

- FA-ACT-01/02: admission distinguishes actual new execution from a failed preparation; rechecks grant ownership/removal after custom context copying; releases an unused execution instance; separate legacy context reading from retained canonical scope; scope reads detach captures; guard freed/foreign targeting providers. Cooperative scope origin identifies later commit/end; arbitrary uncooperative GDScript cannot be sandboxed.
- FA-TASK-01/02: task state/reason and group winner are observational, mode cannot change after start, synthetic zero-id legacy groups retain compatibility, task dispatch checks generation and post-copy scope, recursive task clock cannot consume another step. Existing terminal receipts and group ownership remain intact.
- FA-CMD-01/FA-TRACE-01: common bounded typed ingress ledger is wired once by the composition root. Existing synchronous activation/removal/input/remote input/events/target/task/commit/end and tag/passive activation and tick/expiry now record process-local causal spans; deferred requests reserve causal identity and enter it at execution, preserving local receipt/trace semantics. Event and input generation checks stop old operations after reset; input snapshots exclude newly granted work from the old edge. This is a shared admission/observation boundary, not a wire-level authorization or atomic transaction over all arbitrary native callbacks. Cross-process correlation/session protocol remains S4.
- FA-CMD-03: actual ready demand, protected rotating reservations and unreserved late work; no duplicate frame claim. STRICT_FIFO and READY_FIRST semantics preserved. Deterministic allocation tests are not p95/p99 latency measurements.
- FA-QUAL-03: per-effect 64 and entity 256 real-time tick limits, rotating local traversal, shared automatic frame cap 1024 with prior debt reservations and unused quota return. Logical time/debt is retained even with zero allocation; explicit turn axis remains synchronous, manual simulation uses entity-local budget. New counters expose paid ticks and outstanding debt. Global wall-clock and memory profiling still belongs to S6; sustained work arriving faster than capacity can produce growing debt.

Added adversarial coverage for detached activation reads, task reentry and observation immutability, cross-entity causal linkage and bounded trace, sparse/late queue demand, local tick debt preservation and shared automatic allocation. Existing test bodies and sealed tooling are retained. Required next: exact-SHA full local verifier with logs, graph remeasurement and elapsed comparison, evaluate every residual finding from the supplied audit before advancing S4. Do not declare S3 certified or start Graph Core, Compiler, Editor or UI before evidence. S4 session/authorization/replication and S5/S6 independent adversarial models and performance percentile evidence remain in sequence.

## S3 residual implementation verification and static-gate repair — 2026-12-08

Exact local HEAD `9a365874f23c485b439412eadd30728aa48ef1c5`: Godot import PASS (5.73 s); GUT PASS 42,772 assertions, zero failures/pending/orphans (175.83 s); total verification 182.25 s. Overall FAIL: one of 252 tooling self-tests matched a read-only receipt equality comparison as an assignment; duplication gate found two blocking pairs (slot input press/release 0.911 masked; scheduled effect tick/expiry 1.000 structural). All other reported gates passed. Lexical dependency report 428 scripts / 1963 edges / 0 of 64 roots; this is not proof of dynamic isolation. Compared with prior PASS checkpoint, GUT has 340 additional passing assertions and full elapsed time is 14.61 s higher (+8.71%).

Repair at source: expose a semantic read-only success query on the receipt; unify numeric slot and named action ingress through one generation-pinned dispatcher; consolidate scheduled effect tick/expiry handle lookup and causal settlement through a typed coordinator. Preserve synchronous ordering, held-slot semantics, both effect operations, receipt immutability and causal history. No gate policy, baseline, test assertion, or exception changed. The last GUT PASS verifies the residual implementation at its exact original SHA, not the new corrective commit. Repeat complete local verification before marking S3 closed or starting S4.
