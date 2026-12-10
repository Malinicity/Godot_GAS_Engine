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

## S3 residual verification PASS — 2026-12-08

User-supplied final verifier receipt after the correction at expected HEAD `b7f2bac552deab170c476a5586192edea83dc86d`: GAS_ENGINE_VERIFY_PASS and GAS_ENGINE_LOCAL_VERIFY_PASS; Godot import current; GUT 42,772 passed / 0 failed / 0 pending / 0 orphans in 161.28 s; full verification 167.01 s. Remote main was independently confirmed at the expected SHA; pasted local output does not include git rev-parse HEAD, so local SHA association follows the preceding pull instructions rather than an explicit SHA in this receipt. Dependency measurement: 428 scripts / 1963 edges / 0 of 64 roots reaching native boundaries (lexical evidence only). The previously reported static blockers no longer prevent overall PASS. Compared with the S2 baseline: +734 assertions, -93.74 s total (-35.95%); compared with the initial S3 PASS: +340 assertions and -0.63 s total. These are observed suite durations, not controlled runtime benchmarks.

S3 implementation and local verification milestone accepted for progression to S4 (GAP-06/07). FA-ACT-01/02, FA-TASK-01/02, FA-CMD-01/03, FA-TRACE-01 and FA-QUAL-03 have implemented residual repairs and passing existing/new regression coverage. This does not certify arbitrary uncooperative authored callbacks, exhaustive producer-wide authorization or cross-process correlation, fairness under every workload, or reproducible percentile latency/memory targets. Preserve those explicit acceptance obligations in S4 (wire sessions, authorization, network causality), S5 (independent adversarial models and producer coverage), S6 (mixed-load fairness, profiling and latency/memory evidence) and S7 (final exact-SHA acceptance); no finding should be marked exhaustively certified on the strength of aggregate GUT alone. S8 remains blocked. Documentation-only checkpoint; no claim of fresh validation of this documentation commit.

## S4 cohesive implementation candidate — 2026-12-08

Baseline: S3 full verifier 42,772 passing assertions / zero failed, pending and orphans; 167.01 s; 428 scripts / 1963 edges / 0 of 64 roots. S4 candidate addresses all eight network findings together; local acceptance has not been executed in the authoring environment.

| Finding | Implemented change | Acceptance obligation |
|---|---|---|
| FA-NET-01 | Pin registration, generation and attribute runtime; reject inconsistent or oversized materialized state before publication/ACK; detached notification; recover instead of claiming rollback of native callbacks. | Fault injection across every participant and publication boundary. |
| FA-NET-02 | Pending state invalidation schedules full snapshot recovery; bounded delivery/recovery work; host poll and strict connection re-establishment request reconciliation. | Loss/ACK/reconnect under real transport, convergence and idle-host clock. |
| FA-NET-03 | Per-list 1023, total 8192 entries, aim 31, packet 65536 bytes, batch group 64 and gathered 256; recheck atomic merge and codec boundaries. | Boundary matrix, abuse/fuzz and sustained work measurements. |
| FA-NET-04 | Strict connection envelope with 128-bit client/server nonces, challenge/proof/ready, connection-incarnation isolation; semantic intent result cache (1024 keys per peer, 256 peers); retired entity IDs cannot be reused in strict runtime lifetime. | Peer reuse, reordered/duplicate packets, reconnect and transport replacement. |
| FA-NET-05 | Strict admission resolves unique effective grant, frozen policies, and actual ASC start receipt; cached answer identifies the admitted run. Legacy callback-driven activation remains available explicitly; not an equivalent security contract. | Denied/revoked/ambiguous grant, real activation failure and targeting timing. Confirm means admitted/started, not terminal success. |
| FA-NET-06 | Capture encoded bytes, destinations, generation and recipient visibility before publication callbacks; preflight batches by recipient; strict private state/answer routing. | Recipient mutation, partial sends and real third-party privacy. |
| FA-NET-07 | Strict client intent leases (128 pending, 500 ms retry, 10 s deadline, 32 retries per poll), answer correlation, compensation and resync on expiration or disconnection. | Loss/reorder/duplicate settlement, nested predictions and independent journal model. Raw caller-authored journal operations are not a general bounded transactional sandbox. |
| FA-NET-08 | New real ENet loopback test using three independent SceneMultiplayer runtimes, owner and late observer, strict handshake, correlated replication and private effect visibility; existing simulated three-peer loss/reorder/duplicate suite retained. | Execute on supported Godot/Windows; independent-process fault/reconnect matrix remains unverified. |

### Strict profile migration

Call `runtime.enable_strict_authority()` on authority and clients before attaching entities or binding a transport. Strict transports must support the session contract; the SceneMultiplayer adapter enables it automatically. The legacy profile remains the default for existing callback-driven games, direct receipts and wire compatibility. Do not deploy that legacy profile as the strict security profile. Strict and raw transports are not interoperable; the session envelope is independently versioned and does not encrypt or authenticate accounts. Trust the authenticated transport peer and configure account authorization at the host boundary. Do not reuse retired entity identifiers during a strict runtime lifetime. Host-driven strict runtimes without processed ASCs must call `poll_network()`. For transport replacement, detach the old transport before rebinding its SceneMultiplayer. In strict mode the ASC executes the admitted grant; do not duplicate the start in a legacy activation_requested listener. Targeting providers registered only after later asynchronous suspension still require cooperative association with the admitted activation. Batch atomicity is scoped to one staged entity state or one operation, not a rollback of arbitrary authored callbacks or a distributed transaction across recipients.

New source tests: `test/unit/test_network_s4_guarantees.gd` (effective grants, duplicate intents, connection incarnation, handshake retry, intent expiry, materialized limits) and `test/unit/test_network_enet_three_peers.gd` (real socket three-peer owner/observer). No sealed gate, CI, existing assertion, Graph Core, Compiler, Editor or UI changes. All S4 findings remain awaiting exact-SHA local verifier and explicit acceptance review; S5/S6/S7 are not advanced by this implementation alone.

### S4 verification failure and correction — 2026-12-08

User-provided local receipt at exact HEAD `84f04c0fc3edcd605ebc0c29836c24baf19bd155`: Godot import PASS, policy seal PASS, gate self-tests PASS, project invariants PASS, product identity PASS, LOC/test-location/magic-string/duplication PASS. Parity receipt F6.6 failed due to the relocated `_recipients` function; GUT reported 42,876 passed, 1 collection failure, 0 pending, orphans unknown (180.02 s; total verifier 186.25 s). The new three-peer ENet script did not parse under strict GUT warnings because `Array.back()` returns Variant; it was not executed. Lexical dependencies: 432 scripts, 1989 edges, 0/64 roots reaching native boundaries. Correction updates the receipt to the real publication adapter and uses typed state locals with explicit scalar conversion in the ENet test, retaining every assertion and all gates. S4 remains unverified until the corrected exact SHA passes, including actual ENet execution; no claim of zero orphans or completed multiplayer acceptance.

### S4 second verification and strict dictionary access repair — 2026-12-08

Exact local HEAD `240d45929de23ba815910bf4de80363309edf901`: all static gates including parity receipts PASS; Godot import PASS (5.82 s); GUT 42,876 assertions passed, one collection failure, zero pending, orphans unknown (181.77 s); full local verification FAIL (188.28 s). Shard 3/36 could not load the ENet test because the explicit float constructor still received a Variant from Dictionary.get() at lines 126–127. Replace both with checked typed dictionary subscripts and typed float locals, preserving the original -1.0 missing-key sentinel, all 13 assertions, strict warnings and collection verification. No production runtime change. The earlier static and aggregate results do not establish real ENet acceptance. Exact-SHA validation remains required.

### S4 third verification — custom ENet root initialization — 2026-12-08

Exact local HEAD `51a7df3f1d4e17414c48e9e442bec63ffacb7905`: all static gates PASS, import PASS (4.99 s); GUT 42,880 passing assertions, 2 failures, 0 pending and 0 orphans (169.10 s); total verifier 174.76 s. Collection now succeeds (5/5 scripts in shard 3), and the sole failing test is the real ENet three-peer test. It stops at the owner handshake with ten unhandled Godot diagnostics: `root_path.is_empty()` in SceneMultiplayer._process_packet. This proves a missing custom SceneMultiplayer root, not a handshake cryptographic failure. Each test peer now has its own actual in-tree Node root; assign its absolute path to SceneMultiplayer.root_path before attaching the socket or polling. Parent the fixture under that peer's root. Keep the three distinct SceneMultiplayer instances, real loopback sockets, manual polling, original assertions and teardown. Add explicit checks of root configuration, transport bind and runtime attachment. No production code or quality policy changes. Reference: Godot SceneMultiplayer root_path API (https://docs.godotengine.org/en/latest/classes/class_scenemultiplayer.html). Corrected dynamic receipt is still required; no declaration of successful multiplayer test execution in the authoring environment.

## S4 residual implementation — 2026-12-08

Baseline user-supplied receipt following expected HEAD `978d71125a16fcd08d6ae2870734ee3352765729`: full verifier PASS, GUT 42,902 assertions, zero failures/pending/orphans, 176.97 s GUT and 183.29 s total. The pasted receipt did not repeat git rev-parse HEAD, so SHA association follows the preceding pull. This proves the original three-peer ENet acceptance test ran and passed, not the additional changes below.

- FA-NET-04: bounded unproved challenge lifetime and cleanup at capacity; old proofs cannot establish a replacement challenge, established peer sessions cannot be reset by HELLO. Binding an identical strict carrier is idempotent; unbind notifies departure of established peers; a new runtime cannot adopt a carrier with established sessions and a fresh replay ledger. Reconnect both ends through a fresh transport incarnation. Strict envelope version 2 (strict v1 peers intentionally incompatible); existing raw codec field layout unchanged. Per established peer, DATA admission is limited to 512 packets and 4 MiB per one-second window; excess traffic is refused before codec work. This is a bounded fixed-window admission policy, not a network-level DDoS defense. Session tokens are not encryption/account authentication.
- FA-NET-05: authenticated wrong-owner refusals consume the semantic intent; retry never starts a refused key after transfer. Freeze request scalars before authored callbacks and read the immutable activation receipt. Capture the exact native execution scope before start publication. Late target providers inherit the network run. Confirmation still means admission, not success; FINISHED/CANCELLED carry the exact admitted run and intent. The authority caches the actual terminal scope outcome; clients retain a bounded lease and recover terminal outcomes by repeating the semantic request. Reordered terminal-before-admission settles admission once. Cancellation after admission is not an activation refusal and does not blindly reverse committed server work. Terminal observation timeout (60 s after admission) reports uncertainty and requests reconciliation, rather than inventing an outcome. Raw legacy callback mode remains the compatibility default; strict authority is explicitly enabled on both peers and is the only mode with the terminal contract.
- FA-NET-06: route epoch fences guard synchronous publication across registry ownership/mode changes, including ABA; invalid gathered member poisons the batch instead of silently publishing a subset. Strict admission/terminal replies bypass batching and are unicast. Rotating state delivery detects changed visibility and refreshes the recipient projection; failed ordinary delivery does not reuse a previously settled recovery ticket. Already disclosed information cannot be revoked from a remote machine.
- FA-NET-07: rotating bounded work for recovery/delivery/intent retries; internal recovery renewal also respects its cap. Prediction chains terminate on cycles and have bounded traversal, strict admission backpressure at 4096 journal entries, separate parent/child acceptance and descendant reconciliation after rejected ancestor. Raw caller-authored journal writes can still exceed the admission high-water mark; a hard pre-mutation reservation contract for every authored predictive producer is a remaining S5 acceptance item. Terminal leases share the existing capacity 128; no claim of indefinite terminal retention, unrestricted throughput, or bounded total memory of arbitrary game content.
- FA-NET-08: deterministic challenge expiry/replay, sustained retry fairness, wrong-owner transfer, terminal wire correlation/reordering and actual cancelled scope result tests; extend the real ENet authority/owner/late observer test with delayed/duplicated snapshot, deliberately lost ACK, real observer disconnection/reconnection, and ownership transfer with automatic privacy projection refresh. Fault injection at the carrier seam means delivered bytes still traverse real ENet and strict envelope, not a simulated socket. Independent OS-process three-peer fault/reconnect harness remains outstanding; existing separate two-process harness is not equivalent. No test or gate removed, no sealed tooling changes.

Exact-SHA full verification, dependency report, real ENet fault acceptance and remaining independent process acceptance required. No S5/Graph Core/Compiler/Editor/UI progression claimed by this commit.

### S4 residual verification failure and corrective commit — 2026-12-08

Local receipt at explicitly verified HEAD `93031fb0f9ed395fb735a77b4224453693a890ec`: Godot import PASS (5.54 s), all static gates and seal PASS; GUT FAIL 43,605 passed, 9 failed, zero pending and orphans (178.31 s), total 184.57 s. Three failing shards (3, 10, 25). A typed empty Array cast in multiplayer _unbind aborted cleanup and bind in both legacy and strict paths. Replace with a genuinely typed local and assign established peer IDs only when applicable. Guard peer identity, send, enumeration and session polling with live connection state; a disconnected ENet peer cannot supply its unique ID. The ENet test also exposed a race: an ACK arriving after ownership transfer erased the recipient stream before the poll could refresh it. Reject the stale ACK without promoting the old projection or erasing its delivery stream; retire its recovery ticket only for the exact old pending sequence. Retry a visibility replacement even if a fresh snapshot is temporarily unavailable. Add a clock-driven regression test for the old-visibility ACK ordering, including duplicate ACK and correlated ticket retirement. Preserve the actual ENet reconnect/ownership assertions and all diagnostics, gates and seal. Corrected dynamic verification still required.

### Final S4 implementation candidate — 2026-12-08

User-reported baseline following expected HEAD `6bbec8e65277cc954c08c949eb8ceb542323ad83`: full local verifier PASS, 43,620 assertions, 0 failed/pending/orphans, GUT 158.45 s and total 164.26 s; dependency report 432 scripts, 1,996 edges, 0/64 roots reaching native boundaries (lexical evidence only). SHA association follows the previous pull, not an explicit SHA in this receipt.

FA-NET-07: the journal now enforces 4096 recorded operations globally, 256 per entity, 128 windows, a bounded routing map, a synchronous single-operation reservation and indexed occupancy. Strict prediction factories for native base/cost/tag writes acquire a reservation before mutation and append the actual receipt themselves; legacy record() is not an admission path in strict mode. For custom producers, cooldowns, cues and animation use journal.transact(key, entity, reversal_port, producer); the synchronous producer receives the reserved key and returns its reversible operation or null only when no mutation occurred. Reservations refuse reentry, settle/expiry cannot consume the lease while the producer is active, cancellation/detach revokes the active reservation and compensation uses the captured reversal port. Unprovable compensation requests reconciliation. Ordinary native writes and arbitrary caller-authored code outside the reservation API are not sandboxed. Legacy post-mutation record calls cannot retroactively guarantee pre-mutation admission. Added native capacity/refund, global capacity, and reentrant cancellation regressions; strict mode remains explicit.

FA-NET-08: added test/integration/s4_peer_main.gd and test/integration/run_s4_multiplayer.py. Three independent Godot OS processes, real ENet, deliberate initial activation-request and ACK loss, terminal-before-confirm reorder and duplicate, observer disconnect/reconnect, captured old session frame retransmitted over a new socket, separate raw/authenticated ingress counts, ownership transfer, private effects projection and 63 HP convergence. A fresh ignored directory contains per-process logs, checkpoint files and receipt.json with checkout SHA, three distinct PIDs, exit codes, final readings, and failures. The host chooses an ephemeral port; the runner uses the same Godot discovery and diagnostic classifier as local_verify, a clean tracked checkout and bounded timeouts/kill-and-wait cleanup. Control markers coordinate phases only; state/activation data travels over ENet.

Run the full verifier first, then the independent harness (do not erase its fresh receipt by subsequently cleaning artifacts/gates/full), then the hex dependency report. No sealed gate changes, no Graph Core/Compiler/Editor/UI work. Neither the new full-suite receipt nor the three-process receipt has been executed in the authoring environment; S4 cannot be certified until both pass on the exact candidate checkout.

### S4 final-candidate preflight correction — 2026-12-08

Exact reported HEAD `74592713da6a1c2f42fd52b6ebcc5c14922246b3`: the full verifier refused preflight before any Godot stage because the standalone integration-test launcher was placed inside the sealed `tooling/*.py` namespace without authorization to reseal. Relocate the independent scenario launcher beside its integration fixture, `test/integration/run_s4_multiplayer.py`; it is not a policy gate, and still explicitly checks the existing seal before running. No sealed file or coverage glob changes. The separate harness also refused a dirty tracked checkout before spawning any peer. The actual modified paths were absent from the supplied output; retain the fail-closed rule and report each path and a distinct preflight phase, without cascading missing-process or missing-checkpoint diagnostics. Do not restore or discard user changes automatically. Dependency report: 432 scripts, 1997 edges, 0/64 native-boundary roots (lexical only). No dynamic scenario was executed by either failed command.

### S4 final-candidate correction 2 — 2026-12-08

Reported checkout `ec1b7950e4c13bfd493830660992e23780d74f9c`: import PASS 5.10 s; policy seal, parity receipts, LOC, test-location and magic-string PASS. Duplication FAIL for the identical native prediction admission wrappers (masked 0.877); GUT 43,924 passing assertions, one failure, zero pending/orphans, 156.94 s. The sole failing test is the networking guide's no-text-wire contract, which also matches the spelling of the local evidence file extension. Describe the evidence directory without conflating its serialization with network packets. Keep the documentation assertion unchanged. Route both native prediction producers through one shared admission boundary; retain typed mutation implementations and legacy receipt behavior.

The independent harness refused before starting any peer: staged `artifacts/parity/PERFORMANCE_F6.md` and unstaged `project.godot` were reported. They are not discarded or committed. Run the scenario in a temporary detached Git worktree at the exact source HEAD, verify its original seal, import with the established engine flags, restore only the isolated project's committed configuration after editor import (preserve rewrite evidence), verify tracked cleanliness before/after the scenario, and remove only the temporary checkout. Preserve the source status in the evidence. No new branch, no weakened gate or seal, and no acceptance of modified runtime sources as committed evidence. Full dynamic verification and independent scenario still required. Dependency report remains 432 scripts, 1997 edges, 0/64 roots (lexical only).

## S4 acceptance and S5 integrated implementation candidate — 2026-12-08

S4 baseline: exact SHA `7db535ff827694ec12cf1c92642bdf99055c863f` was supplied by the isolated multiprocess receipt: verdict PASS, authority PID 20052, owner PID 24352, observer PID 24360, all exit codes zero, no faults; owner_terminal 1|1|2, owner_final 63|0, observer_final 63|1, authority_final 63|1|2|1|1|1. Local full verifier after pulling that SHA: 43,925 assertions, 0 failures/pending/orphans, GUT 160.30 s, full 166.24 s; every static gate and import passed, final engine evidence current. Source checkout changes were explicitly reported for project.godot and PERFORMANCE_F6.md and not used by the isolated harness. Dependency report 432 scripts / 1998 edges / 0 of 64 roots reaching native boundaries (lexical only). Accept the implemented strict S4 contracts as the S5 entry baseline, not a guarantee over uncooperative authored mutations.

S5 is implemented as a cohesive candidate, not certified by source inspection:

| Finding | Changes | Evidence still required |
|---|---|---|
| FA-QA-01 / GAP-10 | Four deterministic seeds, 128 transitions per seed per model: tag multiset, replication map, pending-intent deadlines. Existing queue model and differential corpus retained. | Run the full suite; broader scheduler, task, transaction and multi-entity independent models remain acceptance work. |
| FA-QA-02 / GAP-10 | Four seeds of 128 packet mutations, decode/encode safety invariant, bounded predicate-preserving byte deletion with seed, index and reduced hex in failures; explicit NaN/infinity/float32 overflow and oversized-frame cases. Finite checks in both bit codecs and direct state bounds. | Execute the new corpus; expand coverage of all message families, allocation failure and transactional fault matrices. |
| FA-TRACE-01 / GAP-13 | Process-local numeric ingress ledger now correlates receive, publication and decode refusal with transport epoch, entity, peer, recipient, packet sequence, definition, prediction and activation run; adapter timestamps; detached bounded readings. Parent causality uses the existing ledger across synchronous execution. | Execute trace regression and retain exact correlation evidence; asynchronous arbitrary callbacks and globally unique distributed spans are not claimed. |
| FA-CODE-01 / GAP-14 | Script source support in loadout entries and effect-owned grants, exact-one-source validation and same preparation/commit/retire contracts. Scene/script lifecycle, ambiguity refusal, strict network admission and prediction tests. | Execute parity cases; persisted resource round-trips, every authored grant policy and multi-process code-first parity require broader acceptance. |
| FA-DIST-01 / GAP-11/15 | Independent exact-HEAD acceptance runner uses tracked Git archive, original seal, strict cold import, all shipped script loading, standalone smoke, actual process exits/logs, required export artifacts and launches. Missing templates or stages fail; no SKIPPED can certify. | Execute on the workstation with matching Windows export templates; any strict typing or export failure must be repaired before certification. |
| FA-DIST-02 / GAP-15 | Standalone consumer contains the addon, generated game and no GUT/test fixtures; separate scratch editor lifecycle drives real plugin enable/disable with both manual and plugin-owned autoload. Both all-resources and selected-scenes presets must export and launch successfully. | Run the independent harness and inspect its per-stage receipts. |

S5 acceptance commands after the normal pull: full local verifier with retained logs, S4 isolated harness regression, then `python test/integration/run_s5_acceptance.py` and dependency report. The new runner writes fresh logs and receipt in artifacts/gates/full/s5-*/. It does not modify sealed tooling, original project settings, or local staged/unstaged edits; no CI or new branch. Do not clean the receipt directory between acceptance runs. The old distribution tool is unchanged (its exploratory SKIPPED behavior is not certification). The strict consumer harness activates the existing nine warning settings including addon coverage; no vendored GUT tree is copied. Do not declare S5 closed from a successful permissive import alone. Neither Godot nor the Windows export templates were available to the authoring environment, so the new dynamic evidence is pending. S6/S7 remain gated; S8 remains prohibited.

### S5 strict consumer and collection correction — 2026-12-08

Exact reported HEAD `bc14c29b70c2b9078b6904ddfc86dee2670780f9`: normal import PASS (5.13 s); static policy, identity, invariants, receipts, test-location, magic-string and duplication PASS; LOC FAIL on two six-parameter methods. GUT FAIL with 45,565 passing assertions, three failures, zero pending, orphans unknown (155.25 s; total 161.0 s). The empty loadout test expected the superseded scene-only diagnostic, and the independent transition model was not collected because a Variant dictionary result was passed to the assertion. Isolated S4 multiprocess regression PASS, three exits zero and no faults. S5 strict cold import failed despite exit zero: seventeen unique runtime typing diagnostics, plus dependent compilation errors; none of the later S5 stages ran. Hex report 433 scripts / 2003 edges / 0 of 64 roots (lexical evidence only). Source changes to project.godot and PERFORMANCE_F6.md were reported and are not overwritten.

Correction: preserve weak-reference null and subtype handling through typed Object intermediates, use the native get_script contract with typed Script locals, validate the legacy producer result before returning a typed prediction operation, read the replay high-water mark and model counts into typed integers, synchronize the loadout test with the exact-one-source diagnostic without removing its atomicity assertions, and group runner evidence and timeout into an immutable step policy. Keep strict warnings, all mandatory stages, timeout values, collection checks, seal and existing gates unchanged. No new branch, CI or Graph Core/Compiler/Editor/UI. Source-level correction only: workstation verification and all S5 acceptance stages are required again on the new exact SHA. S5 remains open, including the broader model, adversarial, persisted round-trip and multiprocess code-first coverage listed above.


### S5 second regression: forensic dependency and typed-boundary repair — 2026-12-08

Exact checkout `48de4270b5dc4f647e08a26220c7170b160e3d6e`. All static checks PASS, including the previously failing LOC gate; normal import FAIL (4.99 s), GUT not executed, total verification 14.45 s. S4 isolated exact-revision import FAIL before spawning any peer. S5 strict cold import FAIL despite process exit zero. The remaining ten mandatory acceptance stages did not run. Lexical dependency evidence unchanged: 433 scripts, 2003 edges, 0/64 roots. Existing local edits to project.godot and PERFORMANCE_F6.md were not overwritten.

The normal and isolated imports report failure resolving AbilitySystemEffectApi; its source and five-level ASC inheritance chain exist and were unchanged by the previous commit. Plugin -> debugger -> ASC/history/snapshot is an affected load path. The strict consumer exposes seventeen unique primary warnings in nine networking files, plus dependent compile failures: two chained Variant dictionary reads in activation admission/terminal publication; one Variant-to-ASC weak cast in entity bindings; one finite-value diagnostic in replication; two journal warnings (dynamic producer cast and routed destination argument); one state merge argument; six settlement, two publication, one command and one exchange weak-reference cast. These are proven defects; the precise cause of the earlier normal-import resolution failure cannot be isolated from this log alone. The previously added self-class Variant type check in the prediction operation is also replaced by a native Object boundary to remove that potential parser dependency while preserving null/type refusal. No speculative inheritance rewrite.

Plan and repair: normalize weak-reference resolution locally in native adapters, preserve weak ownership and null behaviour; re-read the current semantic-intent entry after callbacks, never reuse a stale local dictionary; retain finite-value and atomic replication checks with float locals; normalize callable results once for legacy and reserved prediction paths, reject non-operation results and release reservations; use the typed destination subscript only after the route map is populated for every route and keep the post-compensation identity recheck; type the prior state before merging without changing absent-baseline semantics. Add regression for scalar and unrelated object producer results (both promise no mutation), then valid reservation and settlement. Existing producer contract still forbids unreported mutation; this is not a sandbox for arbitrary callbacks. Review all nine primary files and the related registry, replication, runtime, ASC inheritance and debugger paths. No seal, warning setting, existing test assertion, CI, Graph Core, Compiler, Editor or UI changes. No claim that the normal import or full suite now passes until dynamic evidence exists.

Acceptance order: normal verifier first, isolated S4 and full S5 harnesses next, dependency report last. S5 remains open: no skipped stage can count as PASS; the broader S5 residual evidence requirements remain unchanged.

Additional prepublication review: all 433 shipped GDScript files were retrieved at the corrective candidate revision and scanned for the specific direct dynamic casts from dotted get_ref/get_script/call expressions, chained dictionary get/has/size/is_empty calls and direct dictionary lookups in the checked numeric built-ins. No remaining matches for those lexical patterns; this is not a full type checker, transitive semantic proof or Godot execution. Both boundary-sized runtime files remain 449 physical lines; the new regression file is 438 lines. No tracked source outside the ten runtime files, the regression test and this backlog is changed.

### S5 compile regression: experimentally isolated root cause — 2026-12-08

Godot 4.7.2 forensic probe receipt from checkout `3357ac325f3c45754384c04ca6cd1c83d2729980`: 34 executions, baseline `bc14c29b70c2b9078b6904ddfc86dee2670780f9` normal import PASS, first bad `48de4270b5dc4f647e08a26220c7170b160e3d6e` and current HEAD normal import FAIL. Delta reduction isolated exactly `adapters/godot/effects/gameplay_effect_scheduler.gd`; the baseline plus that single modified file reproduced the ASC resolution failure. Direct check-only of that file (normal and strict consumer) returned exit 1: line 87, Expected statement, found "Indent" instead. The five generic candidate variants did not pass and no candidate was established by the probe.

Root defect verified against the exact Git blobs: in FrameBudget._open_frame, the second scheduler declaration at line 86 was dedented to two tabs instead of three, prematurely closing the allocation loop. Its following if at line 87 is consequently an invalid indentation. This was introduced by the first strict typing repair. The cascade is scheduler -> entity contract -> state API -> cue API -> effect API -> ASC -> debugger -> plugin. The strict consumer's inferred Variant advance_turn error is secondary to the unresolved scheduler type.

Correct only the missing tab, preserving both Object-typed weak reads. Exact textual inverse of the two typed reads in the corrected file equals the known-compiling baseline blob; no other scheduler semantics or source lines are changed. Review combined diff of all 22 runtime files changed since baseline with whitespace made visible, including all typed weak-reference replacements; no other comparable misindentation found in those hunks. No changes to existing guards, tests, gates or warning settings. This is an evidence-based source correction, not yet a dynamically passing candidate. Re-run normal import/GUT, isolated S4 and full strict S5 acceptance on the new HEAD; the previously masked diagnostics and all unexecuted stages remain subject to actual validation. Keep S5 open.

### S5 standalone distribution and plugin lifecycle follow-up — 2026-12-08

Local evidence at `66290f61595d3a34edf7d0d86a708a867436be77`: full verification PASS (52,745 assertions, 0 failures/pending/orphans; 161.22 s), S4 three-process PASS, strict consumer import and execution PASS, all 433 shipped scripts loaded, dependency report 0/64 roots reaching native boundaries (lexical only). S5 8/11 stages PASS; plugin lifecycle and both exported executable launches FAIL. AllResources export produced executable/PCK but runtime parser rejected EditorInterface in GameplayCueCatalog. SelectedScenes export produced executable/PCK but omitted GDScript-only dependencies, including cue autoload and consumer ability script. Lifecycle marker false without detailed checkpoints.

Root investigation: exact Godot engine revision ed1daf0bf, editor/settings/editor_autoload_settings.cpp autoload_add stores "*" + ResourceUID::path_to_uid(p_path), not necessarily a res:// path. The plugin compared literal paths, so its ownership removal and original driver rejected a correctly registered UID. Recognize registered UID identity without loading resources, preserve disabled/manual/conflicting/unresolved declarations, mark ownership only on successful registration. Add GUT UID cases and per-transition lifecycle evidence including ownership. The runtime catalog no longer statically references editor-only classes; lookup is conditional on editor hint and uses a typed Object boundary. The selective fixture now obeys the documented include-filter contract for addon and consumer GDScript-only dependencies; the executable must prove the autoload exists and the unrelated scene is excluded only in SelectedScenes. No acceptance stage or warning policy removed. These source repairs still require actual Windows Godot verification; nonempty authored cue registry behavior in exported tokenized scripts is not certified by this fixture. S5 remains open.

### S5 policy-seal preflight regression — 2026-12-08

At `fafbd63fad12a8ccac34ec90709e4875a8ec248e` all three executable verification paths refused preflight with exactly one policy drift: tooling/distribution_check.py (changed). No engine validation ran. The protected legacy tool was inadvertently edited for the S5 selective export fixture. Restore its exact blob from the last passing revision `66290f61595d3a34edf7d0d86a708a867436be77` (blob `91e041947d1c3d0e9067f540eabe937c8572cc94`), with the original policy seal and other protected files unchanged. Adapt only the scratch export_presets.cfg inside the unsealed S5 runner, using a unique exact anchor and refusing an unexpected baseline rather than silently proceeding. AllResources remains unchanged and the selective scene exclusion proof remains mandatory. No gate, manifest hash, warning policy, or required acceptance stage changed. The runtime and new UID regression tests from the preceding commit are preserved. Dynamic verification remains required.

### S5 lifecycle driver strict typing correction — 2026-12-08

Evidence at `c4dd8520e2ed865a713dfff697248fdbf014e01d`: policy seal PASS, normal import PASS, full local verification PASS (52,764 assertions, zero failed/pending/orphans, 166.59 s), S4 multiprocess PASS; S5 nine of eleven stages PASS, including both Windows exports, their artifacts and actual executable launches. The only reported primary failure is in the temporary lifecycle driver, line 40: unsafe Variant argument to _checkpoint(bool) from comparing ProjectSettings.get_setting directly. The driver never ran, so strict-script-coverage also failed and the editor timed out after 300 s. Restore the same typed String boundary already used for the owned-enabled checkpoint; review all seven checkpoint arguments. No semantic predicate changed, no runtime file changed, no gate or seal changed, no stages skipped. Both lifecycle and full-script coverage still require execution; nonempty authored cue registry export behavior and remaining S5 backlog are not certified by these results.

### S5 standalone acceptance milestone — 2026-12-08/09

Exact validated SHA `d8a3ab0681d329720eb628627116b92700c196b0` (Windows, Godot 4.7.2.stable.steam.ed1daf0bf): local verifier PASS, every static gate PASS, import 5.02 s, GUT 52,764 passing assertions / 0 failed / 0 pending / 0 orphans, GUT 152.98 s, total 158.63 s. S4 isolated three-process receipt s4-0f32fae668d149eb919fb4f8f742d6bf PASS, authority/owner/observer exit 0, no faults; owner_terminal 1|1|2, owner_final 63|0, observer_final 63|1, authority_final 63|1|2|1|1|1. S5 receipt s5-81ac6acf02ad45cd81395fd9d1638ad4 PASS with all eleven mandatory stages and no faults: strict-cold-import, headless-consumer, lifecycle-import, plugin-lifecycle, strict-script-coverage, export/artifact/launch-AllResources, export/artifact/launch-SelectedScenes. Dependency report: 433 scripts, 2003 edges, 0/64 roots reaching native boundaries (lexical evidence only). Existing local project.godot and PERFORMANCE_F6.md changes reported, not included in the isolated consumer/process scenarios.

Accept FA-DIST-01/02 standalone fixture and lifecycle milestones, including both executable launches and selective exclusion proof; this is not exhaustive certification of arbitrary game content. The broader S5 acceptance obligations remain open: nonempty authored cue registry and actual cue playback in release/tokenized exports; independent scheduler/task/transaction/multi-entity models; full wire-family adversarial corpus and injected allocation/transaction faults; broader producer correlation and explicit asynchronous/distributed trace limits; persisted script/scene authoring round-trips, all grant policies and multiprocess code-first equivalence. Audit predictive producer reservations and uncooperative authored mutation limitations against the earlier findings; do not infer exhaustive closure from aggregate assertions. Next S5 implementation should be a cohesive residual block, retaining the exact-SHA passing baseline as reference. S6/S7 remain gated and S8 prohibited. Documentation-only checkpoint: the evidence applies to the named SHA, not a newly executed verification of this documentation commit.

### S5 residual acceptance implementation — 2026-12-09

Reference passing runtime: `d8a3ab0681d329720eb628627116b92700c196b0`. This block is an implementation candidate, not a new execution receipt.

| Finding | Added acceptance surface |
|---|---|
| FA-QA-01 | Independent integer-clock models for periodic effects across interleaved entities, wait-task deadlines and cancellation, and per-entity snapshot/delta sequences with stale delivery refusal. Four deterministic seeds of 128 operations per model. |
| FA-QA-02 | Every declared wire message kind has a concrete seed and bounded reproducible mutation corpus, including truncation, bit corruption, trailing data and schema refusal; canonical re-encoding and predicate-preserving shrink. Allocation admission tests cover batch, target data and payload count/depth/text limits. Staged writes cover valid, nonfinite, ABA, foreign storage, null and duplicate rows at both positions. Actual host exhaustion is not induced; existing reservation, compensation and publication tests remain mandatory. |
| FA-TRACE-01 | Actual local ingress producers and nested/deferred ledger identity, plus accepted activation request and terminal wire identity correlation between real authority and owner processes. Correlation uses wire entity, sequence, definition, prediction peer/value and run, not process-local span IDs. This is not globally unique distributed tracing or arbitrary asynchronous context propagation. |
| FA-CODE-01 | ResourceSaver/ResourceLoader round trips for scene/script loadouts and effect grants, all three removal policies, and an independent three-process script-grant run of the existing network fault scenario. |
| FA-DIST-01 | Nonempty authored registry with real scene and handler execution, ancestor fallback and override suppression. Runtime compiled-constant path for remapped tokenized scripts when source text is absent. Both Windows release launch stages must prove the registry source is absent and the authored cues executed; selective export explicitly includes the cue scene. |
| FA-DIST-02 | Preserve eleven mandatory stages and existing strict lifecycle checkpoints; the expanded fixture must pass again. |

Required exact-revision acceptance: full local verifier, S4 scene scenario, S4 `--code-first` scenario, full S5 acceptance, and dependency report. No gates, policy hashes or existing assertions removed. No changes to local project settings, performance artifacts or branch layout. Do not mark these new acceptance obligations dynamically certified until the exact revision passes. Bounded tests are not exhaustive proofs; arbitrary user-authored side effects and operating-system allocation failure remain outside the claims of this suite. S6/S7 remain gated until acceptance; S8 stays prohibited.

### S5 residual candidate preflight and S4 harness repair — 2026-12-09

Evidence for `cfa90843865abe4edcb7539ca41d9a2674e33103`: Policy Seal and LOC/magic-string/duplication/test-location gates PASS. Gate self-tests 251/252 pass; project-invariants FAIL because the newly tracked test_s5_residual_models.gd lacks its tracked UID. Local engine stages did not start. Both S4 modes fail at authority script parse, line 425: undeclared identifier scene in _close(), a missed reference after the source Resource refactor; owner and observer never launched. These are two primary defects, not evidence of a network runtime failure.

S5 acceptance independently PASS 11/11, receipt s5-99ee089fecca41ad9f68d40044583599, zero faults, including both release executable launches with mandatory cue playback and tokenized registry checks. FA-DIST-01/02 acceptance for that exact revision and fixture is established. Dependency report 433 scripts / 2003 edges / 0 of 64 lexical roots reaching native boundaries. No GUT result or multiprocess parity certification can be inferred.

Track the missing UID with a stable, positive 63-bit identity encoded using the exact Godot 4.7.2 ResourceUID alphabet; verify no matching tracked UID blob (with or without newline) in the preceding tree. Replace the stale cleanup field with source, preserving resource ownership and both authoring modes. Inspect every occurrence of scene/source and verify script/UID pairing across the candidate tree. No runtime, assertions, acceptance markers or policy gates changed in this repair. Repeat all required exact-SHA validation; S5 remains gated on GUT and both S4 modes.

### S5 BATCH fuzz regression and hosted verification — 2026-12-09

Evidence at `b7efc51532d87504044312bfc7719ad2c8be72bc`: all static checks and import PASS; GUT 79,691 passed / 3 failed / 0 pending / 0 orphans. Both S4 scene-first and script-first three-process scenarios PASS with matching request and terminal identities, and expanded S5 acceptance PASS 11/11, including both tokenized release cue scenarios. Dependency report 433 scripts, 2003 edges, 0/64 lexical roots. GUT's three failures reduce to two distinct packets: `04004e02c3640092404001` and `04004e02c364c092404001`. Independent low-bit-first parsing confirms BATCH (kind 14), atomic, one member, member kind 8 or 11 (TARGET_DATA or GAMEPLAY_EVENT), entity 9, sequence 20, presence mask 0x08 (sequence only). The nested member is missing its required body. The old decoder checked top-level completeness but did not check members; the encoder rejects incomplete members. Fix at the batch reader before publishing any member, regardless of atomicity. Keep the original fuzz predicate and all previous cases. Add exact minimized packets and non-atomic counterparts as explicit refusal tests and positive complete-batch controls. No wire layout/version change, no gate alteration.

Owner explicitly authorized GitHub Actions on the public repository, superseding the earlier no-CI constraint. Add a Windows standard hosted runner workflow for main pushes and manual dispatch, exact revision checkout, read-only permissions, official Godot 4.7.2 editor/templates pinned by release asset SHA256, Python 3.13, full local verifier (four workers, 600-second process timeout), S4 scene and code-first, S5 eleven-stage acceptance, dependency report and seven-day logs/receipts. The same sealed tools remain the authority; independent checks run after failures and nonzero exits fail the job. No deployments, secrets or paid larger runners. Official editor build is not the Steam build; record actual engine version in run log. Dynamic closure requires a successful exact-SHA run; configuring CI is not itself evidence of PASS.


### S5 exact-SHA acceptance and S6 integrated quality implementation — 2026-12-09

Hosted GitHub Actions run #2 (ID `48346639676`)
at `23548f0b91bd01f3deafba6ccbd88678d954b5c9` completed successfully:
79,814 GUT assertions, zero failed/pending/orphans, both isolated S4 peer modes
PASS, S5 11/11 mandatory stages PASS, three uploaded artifacts, 433 scripts /
2,003 edges / 0 of 64 lexical roots reaching native boundaries. S5 may progress
to S6 within this acceptance scope. GUT 259.25 s, full verifier 276.70 s,
workflow wall duration 5m12s. The earlier console-wrapper PID failure is resolved.
The owner removed the 15-minute commit interval; direct main, no branches,
double review, and all mandatory CI jobs passing plus owner authorization
before progression remain required.

S6 implementation in this changeset:
- FA-QUAL-01: independent canonical duplication extraction with the report cap
  removed, every emitted pair routed by scope and kind, full exact-SHA tracked
  tree and lexical low-reference inventory. The original sealed gate and its
  matching thresholds are untouched. A report is not semantic equivalence:
  each candidate requires disposition; no removal based on a lexical count.
- FA-QUAL-02: preserve ordered effect membership and rollback positions while
  indexing membership by row identity; deduplicate tag requirement candidates
  with a local identity set rather than repeatedly scanning results; borrow
  internal buckets for read-only iteration; index scheduler backlog diagnostics.
  The ordered snapshots and actual removal/restore indices remain deliberate.
  Retain all existing assertions and extend the ordered-array differential model.
- FA-QUAL-03: mixed seven-entity workload with finite periodic debt, shared
  tick cap, command allocation and sparse late arrival; compare paid ticks plus
  remaining debt to independent fixed obligations and require all queues to drain.
- FA-QUAL-04: same-process linear-scan versus indexed membership comparison,
  101 samples at each of four scales, raw times and p99; existing ten-load and
  21-load performance suites retain their workloads and runs, now recording
  observed static-memory deltas and sampled peaks. Sampled Godot static memory
  is not process peak RSS. No machine-dependent timing gates or claimed speedup
  without the resulting evidence.
- FA-QUAL-05: stop overwriting the historical tracked PERFORMANCE_F6 receipt;
  publish fresh performance receipts with CI artifacts, record the pinned
  official Godot distribution and Node24 action entrypoints, check tracked
  notices and vendored GUT drift against the verified parent. Inventory UID
  anomalies and low-reference classes without silently discarding them.

New fourth independent standard Windows lane produces the uncapped S6 quality
inventory; all original three lanes and every required validation remain.
Action revisions are pinned to checkout v5.0.1, setup-python v6.0.0 and
upload-artifact v6.0.0, verified from their official Node24 action manifests.
No runtime version/wire layout/API change, no gate or seal alteration, no
Graph/Compiler/Editor/UI work. New candidate requires exact-SHA hosted PASS.
S6 is open until the uncapped candidate dispositions, observed benchmark
comparison, memory/hot-path analysis and remaining tree/documentation findings
are reviewed and accepted; S7/S8 remain blocked.

S6 initial hosted run #3 (ID `48350013495`, SHA `ac239de5994eed8c8a0e40612651d0e73aa2d0e9`): multiplayer, distribution and uncapped quality inventory PASS; full verifier FAIL on one forbidden product identity in the documentation link and one GUT diagnostic-tracking failure. Import and remaining reported static gates PASS; 81,021 passing assertions, one failure, zero pending/orphans. The mixed-load test generated exactly fifteen expected 64-tick backlog warnings; its single assertion consumed only one. Assert each of the fifteen independently derived warnings, keeping every existing load/causality/debt assertion and strict unhandled diagnostic checks. The uncapped report found 25,226 behavioral pairs with no suppressed findings and no blocking duplication; semantic review is still outstanding. No progression to S7; require a fresh four-lane PASS.


### S6 residual implementation checkpoint — 2026-12-09

Hosted run #4 (ID `48351144690`) at `a4ee9ae4eddf37614bcc9ac35e4cf93a228b1fe3`:
all four lanes PASS, 81,035 GUT assertions, zero failures, pending or orphans,
S4 both peer modes PASS, S5 11/11 PASS, 433 scripts / 2,003 edges / 0 of 64
lexical roots. Workflow 147 s, verifier 111.30 s, GUT 91.37 s; no Node20
deprecation annotations. Runner variance is not runtime performance evidence.
The same-process membership benchmark recorded 10,000-row p50 9,896 us
(linear) versus 25 us (indexed), 32 queries per sample; at 10 rows the index
was slightly slower. This is a measured operation, not a whole-engine speedup.

Uncapped inventory: 25,349 pairs, 25,226 behavioral / 98 masked / 25 structural,
no suppressed output and zero blocking pairs. Of 750 addon/addon pairs, 101
are structural/masked (82 task/task; 19 others) and 649 behavioral. Typed
task constructors are not interchangeable: activated, ended, committed,
attribute/tag/effect signals and result payloads have distinct contracts.
The identical activated/ended handle-or-query filter is shared through the
existing tag semantics adapter; other typed factories are retained. No
generic Variant factory or 2D/3D merger. Prioritize review of remaining
behavioral pairs and other strong pairs individually; no blanket dismissal.
The three low-reference classes are public authoring/animation/targeting
surfaces, not established dead code. Keep them pending API review.

Residual changes:
- Avoid scanning auxiliary membership buckets for fresh, never-filed effects;
  test absent drop, refresh of changed requirements/immunity, and repeated drop.
- Keep all 31 benchmark workloads. General workloads now create and tear down
  independent fixtures per sample, exclude warmup/setup/teardown from timed
  work, record post-teardown residuals; scale 10 uses 101 samples, larger
  workloads keep five descriptive samples (not robust tail estimates).
- Grant/revoke timings exclude the wait for deferred Node destruction; verify
  registry and child count after the frame boundary. Add repeated mixed
  grant/effect churn with weak Node identities and CSV evidence, no arbitrary
  byte threshold. Distinguish static allocator bytes from process RSS.
- Add sustained real periodic load with independent per-frame tick obligations,
  and sustained command overload with bounded service, no double claims,
  conservation, terminal receipts and complete drain.
- Retain existing gates, workload scales, assertions, public signatures and
  exact-SHA four-lane CI. No graph/UI changes or branch creation.

S6 remains open: this is a residual implementation candidate, not exhaustive
semantic review, proof of no leaks, full hot-path profiling, or final S7
certification. Remaining behavioral review, strong-pair dispositions beyond
the extracted filter, broader API/docs/assets and historical LOC exceptions,
long-duration RSS/allocator measurements and high-load tail sampling require
evidence and review. Do not advance until all jobs pass for the candidate.

Hosted run #5 (ID `48353957153`, SHA `073f60a25370f750748d2eb2d4919707056668f3`): multiplayer, distribution and quality audit PASS; full verifier FAIL. The extracted observer helper introduced a forbidden scene-facade dependency in the tag semantics collaborator. Resolve the observed grant at the existing task boundary and pass its typed spec, preserving query precedence and exact-handle matching. The churn test also passed two untyped weak-reference readings directly into GUT assertions, rejected by strict GDScript parsing. Bind both readings to Object locals before asserting null; do not cast away a live object or suppress diagnostics. All other reported static gates and import PASS; GUT reported 95,769 passing assertions, one failure and unknown orphan count because the performance script could not load. No tests or gates removed; revalidate the complete candidate before further residual work.


### S6 extended lifecycle and quality checkpoint — 2026-12-09

Hosted run #6 (ID `48355302992`) at `a376c2ae9f5797e3599d26e40f54b5e1b0a33432`:
4/4 lanes PASS; 96,469 assertions, zero failed/pending/orphans; GUT 65.24 s,
full verifier 80.50 s; S4 both modes and S5 11/11 PASS; 433 scripts /
2,004 edges / 0 of 64 lexical roots. No Node20 warnings in job logs.
The 21 isolated general benchmark rows all report zero additional objects.
At 1,000 components the sampled static peak is 69,218,340 bytes; after
teardown only 152 bytes remain relative to measurement start. The earlier
337.9 MiB figure accumulated five samples and is not comparable as a peak.
The 12-round churn grows from 2,854 to 3,031 objects and 108,334,398 to
109,217,974 static bytes. Every ability Node was freed, but this is not
yet proof of a plateau: each removal writes one numeric causal span and
the trial stopped at 192, below the history cap of 256.

This candidate extends the same churn to 101 rounds (1,616 grants and
1,616 effects), checks released spec and active-effect instance identities
as well as Nodes, clears test-owned references before recording, and
asserts the causal history count through saturation. CSV now includes the
causal record count. Run #6 retained 1 object at the 1,000-grant workload
after deferred cleanup versus 5,000 in run #4; smaller workloads retain
bounded diagnostic history. Review new post-saturation measurements before
claiming memory closure; static allocator measurements are not RSS.

The causal ledger replaces front-shifting at capacity with circular overwrite,
preserving settlement order and detached snapshots. A separate FIFO model
covers multiple wraps and nested settlement. Completed passive evaluation
cycles release attempted spec references; physics sweep deduplication uses
a local identity dictionary rather than a linear membership scan, retaining
first encounter order and existing 2D/3D coverage. No trace loss or capacity
change. The quality lane now inventories relative documentation links,
asset import sources and exact current LOC exceptions; requires script/UID
pairing. Existing policy/gates unchanged. Strong similarity source review
and the three low-reference API dispositions are recorded in the public API
audit. Run #6 inventory: 25,385 pairs, 749 addon/addon, 101 structural/masked
and 648 behavioral within addon; no suppressed or blocking findings.

S6 remains open pending exact-SHA CI, post-saturation memory results,
remaining behavioral dispositions, current LOC exception remediation,
broader documentation findings and high-load profiling. No S7 or graph
work until evidence supports closure.


### S6 LOC remediation and independent churn measurement — 2026-12-09

Hosted run #7 (ID `48356768200`) at `c61d33eb96a79a2fe458bfa1d065586b58b94a2b`:
4/4 lanes PASS, 109,701 assertions, zero failed/pending/orphans; GUT 94.16 s,
full verifier 111.10 s, both S4 modes and S5 11/11 PASS, 433 scripts /
2,004 edges / 0 of 64 lexical roots. Audit examined 231 relative links,
zero unresolved link or import-source candidates, no missing script UIDs,
no orphan UIDs, no suppressed or blocking duplication. 25,141 total similarity
pairs, 749 addon/addon (648 behavioral). Behavioral dispositions remain open.

Run #7 churn artifact proves that object count remains exactly 3,062 from
round index 15 to 100 inclusive (86 observations), with 256 causal records.
All 1,616 ability Nodes, 1,616 specs and 1,616 active-effect identities were
released. Static allocator bytes still grew from 109,700,898 to 114,387,958
after saturation (+4,687,060 bytes); the harness retains assertion text
and CSV rows, so object-count stability alone is not memory certification.
An additional quiet churn profile uses preallocated numeric samples and no
per-operation GUT assertions, checks every identity and registry, and writes
its CSV after measurement. Original churn assertions and workload remain.

All seven historical over-length runtime files are now split into typed
facets at the existing paths, retaining the consumer-visible class names,
constructor, method, field, signal and enum declarations. Ability separates
authoring/activation state, commit transaction, execution and public helpers;
spec separates application state/caches from capture and copy; grant runtime
separates registry/teardown from activation/input; evaluator separates
calculation stages from admission; attributes separate evaluation from writes;
cue autoload separates catalogue/pooling from playback using a cold-load-safe
script path; networking separates receive admission/dispatch from transport
and wiring. New scripts carry tracked UID sidecars. Each file is under 450
lines; the existing sealed policy is unchanged. The independent quality lane
now rejects any nonzero excess in the historical LOC inventory and repeats
the sealed lexical boundary checks over the new facets. Existing gates are
not removed or relaxed. The public facade script paths and UIDs are retained.

This is a candidate: only exact-SHA import, runtime tests, multiplayer, export
and quality lane can establish that inherited declarations and public behavior
remain compatible. Do not declare S6 closed until those pass and remaining
behavioral candidates, quiet memory measurements and high-load tail profiling
are adjudicated. S7 and S8 remain blocked.

Hosted run #8 (ID `48358788018`, SHA `e9a484ebdc383f41012f2d17ae3db7e7127c6597`): Godot import and GUT PASS (109,847 assertions, zero failed/pending/orphans), both S4 modes and S5 distribution PASS, 442 scripts / 2,077 edges / 0 of 64 lexical roots. Full verifier and quality lane FAIL because the refactor invalidated seven LOC allowances and two exact duplication pins. Magic string gate also detected two repeated fragments of the same non-finite attribute diagnostic across the extracted files. Retire all seven now-obsolete LOC allowances, relocate only the two existing translator pins to their actual file, preserve their reasons, thresholds and cardinality, and renew only the changed policy digest. No gate implementation, test or unrelated sealed digest is changed. The independent historical LOC inventory now uses explicit historical identities and requires all seven paths to exist, have no exceptional allowance and remain within the standard. Share the existing attribute seed/diagnostic rule for both full initialization and incremental adoption, preserving its text, repair and ordering. All four lanes must pass before further S6 work.


### S6 high-load profiling and source review checkpoint — 2026-12-09

Hosted run #9 (ID `48361680176`) at `2d2518ce905888ea2315058256b255dd99af1a7a`: four lanes PASS, 109,847 assertions, zero failed/pending/orphans; verifier 62.99 s, GUT 52.93 s; 442 scripts / 2,077 edges / 0 of 64 lexical roots. No LOC exceptions, no blocking duplication, 231 relative links resolved, no missing import sources or UID defects. Quiet churn plateau: 118,750,634 static bytes and 3,095 objects for rounds 15–100 inclusive, while all gameplay identities retire. This closes the defined churn scenario, not every possible workload or process RSS leak. The original high-load general effects row at 1,000 with modifiers is 1,312,773 us p50 (five samples); the separate no-modifier apply-and-cleanup workload is 644,086 us. Do not conflate them.

Candidate changes: index effect IDs and grant-ID membership for replication delta comparisons, preserving first-occurrence lookup, duplicate outputs, order and detached readings. Channel-folded attribute math partitions contributions once without changing channel order, policy selection or override identity. Passive reevaluation uses the registry's detached snapshot directly, avoiding its redundant projection and linear attempted-membership scan. No cache over mutable authoring state and no skipped callbacks. The prior unpartitioned math and linear effect lookup are retained as independent traversal references in tests. High-load general effects, recomposition and snapshot/delta workloads now use 101 independent measured samples at 100 and 1,000, in addition to the existing small-scale samples and all prior workloads. Additional profiles measure 1,000-row binary snapshot encode/decode, indexed versus linear delta, 1,000 contributions, and 1,000 scene grants and retirements separately on fresh entities, with excluded warmup and raw sample arrays. The 10,000-effect existing batch remains five descriptive samples; 101 samples give empirical p99, not a population guarantee. No timing threshold is used to waive correctness.

Behavioral review: exact-SHA packets enumerate current candidates with excerpts and hashes, explicit source-bound reasons for the reviewed families and unresolved status otherwise. Public facade inventory checks old names, class and UID against pre-split source; llms and API audit aligned with hosted evidence. The 643 baseline candidates are not all semantically adjudicated; the candidate's new review receipt will state exact disposition counts. No claim of comprehensive API signature or documentation example execution, nor of measured speedups before CI. Remaining semantic dispositions and high-load evidence must be reviewed before S6/S7 closure.

- Source continuity follow-up: 291 original top-level method headers across the seven split facades were compared with zero mismatches (only the documented inherited enum-owner aliases normalized). The receipt now repeats that check and fails on changed or missing signatures. This is lexical continuity, not a full exported-property or behavioral proof.


### S6 run #10 evidence and reviewed parser/registry remediation

Hosted run #10 (ID `48370439936`) at `33097207cf20f9f070e40618629c2bea145ad634`: 4/4 PASS, 111,499 GUT assertions, zero failed/pending/orphans; GUT 164.12 s, verifier 178.64 s; 442 scripts / 2,078 edges / 0 of 64 lexical roots. All 291 original method signatures match. Uncapped behavioral addon pairs: 640; 70 retained as distinct contracts, 569 unadjudicated, one shared parser investigation. Same-run 101-sample profiles at load 1,000 (microseconds): linear delta p50/p95/p99 200299/255820/291371; indexed 3862/35859/36819; unpartitioned channel fold 1813/12948/34574; partitioned 1340/12261/31211. Wire encode 6631/32200/38365, decode 10140/44817/51314; grants 84629/132308/174426, retirement 281765/382298/433470. General effect application 741260/1361225/1720384, recomposition 35281/36163/41496; all 21 general scenarios have zero post-cleanup object delta. Runner load affects tails; these are observed samples, not universal frame-time guarantees.

Candidate: shared generated declaration reader and delimiter extraction in existing GDScriptSource utility remove the duplicated tag/cue parser loops. Whole declaration-name matching now protects tag metadata from a longer backup declaration, matching the already-established cue behavior. The scratch registry regression covers redirects and comments, and the existing cue tests still exercise cold-load-safe preloaded utility. Grant registry uses ordered identity dictionary keys instead of scanning/shifting an array on retirement; handle lookup stays independent, detached snapshots retain order, and duplicate registration of the same row is refused. Interleaved removal/reinsert regression compares against an array oracle. The passive reevaluation scan still traverses the registry; no claim of a measured whole-retirement improvement before CI.

Additional explicit source-reviewed groups from the run #10 excerpts retain separately typed constructors, failure receipts, lifecycle, event, attribute and network contracts; their dispositions are tied to the run #10 source and not applied after file changes. The exact count is produced by the next uncapped inventory. The parser fix is a concrete remediation, not a blanket duplicate waiver. Remaining pairs and current performance evidence still require adjudication; S6 remains open, S7/S8 blocked.

Hosted run #11 (ID `48372656366`, SHA `3cb5a54f12025c36c08ea85728f2b5275e017c81`): multiplayer, distribution and quality audit PASS; full verifier FAIL only at GUT collection. Strict parsing rejected direct Dictionary.get() Variant arguments to assert_eq at test_tag_registry.gd lines 307 and 309. GUT reported 112,248 passed, one failed, zero pending and unknown orphans; shard 10 collected 13 of 14 scripts. All static gates, policy seal and Godot import passed; lexical roots reaching native boundaries 0/64. Bind each reading to its declared StringName or String local, supply an empty typed fallback, and additionally require the exact keys to exist. Keep all original regression expectations. No runtime, policy, gate, GUT or workflow change; require 4/4 PASS at the new SHA before further S6 work.


### S6 exact-pair review and public integration probes

Hosted run #12 (ID `48373992678`) at `631f7e6f9c4f2018e0928b663e8e7a7dd98bee5a`: 4/4 lanes PASS, 112,314 assertions, zero failures/pending/orphans; GUT 135.39 s, full verifier 149.20 s, 442 scripts / 2,078 edges / 0 of 64 lexical roots, both S4 modes and S5 distribution PASS. No signature changes among 291 methods. Current behavioral addon pairs 636, retained 131, unresolved 505, no outstanding shared parser investigation. At load 1,000 the run #12 grant p50/p95/p99 is 66,875/82,642/99,069 us; retirement 262,409/349,845/405,606 us. Same-run delta linear/indexed p50 150,455/4,067 us, channel unpartitioned/partitioned p50 1,745/1,115 us. Runner CPU differs between runs; no controlled causal whole-grant speedup claim.

Reviewed the highest scoring 115 previously unresolved pairs from the exact run #12 artifact: 112 explicit retain reasons, three investigation dispositions (reference cancellation, targeting traversal, source/target query qualification). Separate review module indexes pairs by content-bound fingerprint and checks both entire source files against the reviewed revision before reusing a disposition. No new exception or similarity-based waiver. Actual next-run counts must be verified. Expanded facade continuity to export annotation/default and signal declaration lines, with 36 matching lines in GameplayAbility inspected before publication. This is lexical evidence only, not runtime property metadata certification. New GUT consumer probes exercise Node grant-source identity, animation cue dispatch and real 3D trace selection/optional impact retention, the three prior low-reference public entrypoints. Existing tests and performance scenarios remain intact. No runtime changes in this block; S6 remains open until all residual dispositions and documentary evidence are resolved and CI passes.


### S6 shared behavior remediation and exact-pair review — run #13

Hosted run #13 (ID `48376076946`) at `1df457cf2b895e9f857f77e2112342e1830251a5`: 4/4 lanes PASS, 112,328 assertions, zero failed/pending/orphans, GUT 160.57 s, verifier 174.31 s, both S4 modes and S5 distribution PASS; 442 scripts / 2,078 edges / 0 of 64 lexical roots. All seven facade authored-line checks and 291 method headers match. Behavioral inventory: 636 pairs, 243 retained, three investigations, 390 awaiting review. The three low-reference public integration probes passed.

Candidate resolves the investigated targeting traversal through one typed base traversal with separate script and tag predicates. Existing early no-op guards and inversion are preserved; new regression checks order, locations and unconfigured filters. Source-snapshot and target-live predicates are shared in GameplayMagnitudeContext; the magnitude still resolves its capture before gates and obtains a target reader only after a passing source and configured target query; execution still rejects null modifiers and keeps its original target-read acquisition. New read-port regression checks hierarchical tags, absence, availability and repeated live reads. Reference ability pair is retained explicitly because CostlyStrike aborts the activation while InstantDamage returns false and relies on the auto-end policy; test disables auto-end to distinguish the two. No changes to reference scripts, commit payment or cooldown rules.

Exact run #13 review adds 40 content-bound dispositions (39 previously unadjudicated pairs and the reference pair). The reviewed pairs compare actual source fragments, not similarity scores; full-file revision checks remain mandatory. New pair precedence applies only to identical fingerprints and source revisions. A changed source invalidates earlier dispositions; the next inventory must establish actual counts. Two candidate refactors require dynamic confirmation and the previous investigation fingerprints should disappear if similarity no longer flags them. Remaining pairs and documentation example completeness still open. No policy, gate, GUT vendor or workflow changes. S7/S8 blocked.


### S6 run #14 corrective and source-review batch

Hosted run #14 (ID `48378448682`, SHA `3be844962b4cc052ab25f1c4d383545bce63701e`): multiplayer and distribution PASS; full verifier and quality audit FAIL. GUT recorded 112,348 passed, one failed, zero pending/orphans. The failure is the untyped conditional Array assigned to Array[Node] at test_targeting_presets.gd:372; build the expected typed array explicitly, preserving every expectation and both inversion branches. The sole blocking duplication is a masked score 1.0 between the two Python review manifests (whole-file data dictionaries). Move both unchanged batches (115 and 40 dispositions) into one declarative JSON ledger; one loader validates revision, fingerprint and reason shape and uses newest applicable source-bound disposition. No duplication threshold, exclusion, allowlist, gate implementation or vendor change. This is data, not duplicated executable logic; the two obsolete Python data-only modules are removed, all 155 historical records retained.

Run #14 quality artifact records 630 behavioral addon pairs, 279 retained and 351 awaiting review, no outstanding investigation disposition. Neither this receipt nor the failed GUT result constitutes certification. As explicitly requested, review work proceeds in the same corrective batch: 40 exact additional unresolved pairs from the run #14 source packet are recorded, including re-adjudication of fragments whose complete source changed. These decisions distinguish actual input/output contracts and lifetimes, not scores. Total ledger records across the three revision batches: 195, including historical overlaps; current adjudication counts require the next CI. No additional runtime change. S6 remains open; further runtime work, S7 and S8 require the corrected exact-SHA CI to pass.


### S6 complete runtime behavioral review candidate and exact documentation execution

Hosted run #15 (ID `48380127642`, SHA `ebc117c1843b5de227337b6631dadba087ac1892`): four lanes PASS; 112,357 GUT assertions, zero failed/pending/orphans; GUT 217.68 s, verifier 234.49 s; 442 scripts / 2,078 edges / 0 of 64 lexical roots. Both S4 modes and all 11 S5 stages passed, no blocking duplication, all 291 original method headers and authored declaration comparisons matched. The behavioral artifact has 630 addon/addon pairs across 432 units; 319 retained and 311 unresolved.

Reviewed the remaining 311 exact pairs, comprising 312 distinct source excerpts. Each pair has a content-bound fingerprint and an explicit disposition contrasting the two inspected units' inputs, outputs, side effects or lifetimes. Related cases have additional contract-specific reasoning: confirm vs remote-aware cancellation, speculative evaluation vs durable mutation, precommit staging vs committed hooks, separate wire schemas, typed equality and existing delegated prediction factories. These are retention decisions based on the reviewed excerpts, not a proof of equivalence or a general duplicate waiver. The ledger now carries 506 historical pair records across four source revisions; earlier records remain unchanged. The new batch's 311 keys were compared against the exact unresolved run #15 artifact set. No runtime source was modified. Quality audit now fails if the current addon/addon behavioral review is incomplete, and emits a separately scoped runtime_behavioral_review_complete flag. The global semantic_review_complete flag remains false: the other similarity categories and non-addon pair scopes have not been individually adjudicated by this batch.

For R06, the new documentation inventory enumerates all fenced examples from the user-facing documentation, root README and LLM contract with exact source hashes and path classifications. It distinguishes complete script-shaped blocks from contextual fragments and does not claim every fragment is executable. The existing S5 consumer/export runner gains two required stages: materialize the four named quickstart scripts directly from the committed Markdown, without altering their code, then strict cold import and execute in a separate consumer project with a small external test driver. The driver exercises the documented input path and checks the 100-to-70-to-40-to-10-to-0 health sequence, durable base/current agreement, independent hero health, valid grants and no persistent instant effects. The artifact includes the four script hashes; required positive markers include actual successful activation and applied target output. All previous 11 S5 stages remain required. Added a dynamic GUT reflection probe on the concrete GameplayAbility checking all 31 historical exported property names, type codes, storage/editor visibility, policy defaults and ability_ended signal argument type. This augments but does not replace lexical continuity and distribution tests.

Closure conditions: exact candidate SHA must pass all four CI lanes, including the now-strict runtime behavioral review, the two new documentation stages and the reflection probe. This is a candidate for closing the specifically scoped S6 runtime behavioral residual, not proof that every documentation fragment, non-runtime similarity pair, exported metadata detail or arbitrary custom integration is certified. Remaining global scope must be explicitly adjudicated before unconditional S6 certification. S7 and S8 remain blocked until the evidence is reviewed.


### S6 run #16 verified and complete strong-pair review candidate

Hosted run #16 (ID `48385622036`, SHA `97d4bb2c37f368e1e912a32ef3e6d14191ce6850`): four lanes PASS; GUT 112,464 passed, zero failed/pending/orphans, 215.07 s; verifier 229.84 s; 442 scripts / 2,078 edges / 0 of 64 lexical roots. Both S4 modes, all 13 S5 stages (including exact Quickstart import/run) and strict runtime behavioral review PASS. All 630 behavioral addon/addon pairs are retained with source-bound dispositions, 432 units, zero pending. No low-reference candidates in this receipt; the previous three public surfaces have direct tests. Seven facade identities and all 291 method headers and authored declaration checks pass; 31 ability property metadata checks were exercised in GUT. Documentation inventory: 47 documents, 216 fenced blocks, 231 relative links resolved, no missing import source; no blocking/suppressed duplication.

The uncapped run #16 inventory contains 25,314 pairs: 25,191 behavioral, 98 masked and 25 structural. Of 731 addon/addon pairs, 630 are already adjudicated and 101 are strong. This candidate adds explicit source-bound dispositions for all 123 strong pairs across the entire repository, including 101 addon/addon and 22 pairs involving tests. The exact pair identity set was checked against the hosted artifact. Reviewed source units include distinct typed task constructors, enum translation boundaries, debugger schemas, runtime vs removal context, directional wire contracts, 2D/3D physics/reticle/radius providers, separate test oracles for activation/end, stacking/clock/inhibition, migration, capture and native physics. No runtime extraction justified solely by these similarities; retention preserves typed semantics and independent test coverage. No new gate exception. The new strong review receipt records source excerpts, hashes and explicit dispositions, invalidates on source changes and fails the quality lane if an extant strong pair is unresolved. All remaining behavioral non-addon scopes (24,561 pairs at the verified parent) are still separate review work; no global semantic-complete claim.

Documentation acceptance expands from 13 to 15 required stages. The damage tutorial labels four script files and one append-only attribute hook; the runner assembles their original GDScript blocks in a scratch consumer, retains fragment and assembled hashes, imports strictly and drives the actual documented strike ability. Checks 86 normal / 62 critical HP, shield and meta reset, subsequent critical hits 14 / 0 / 0, four critical events and exactly one death event, independent attacker health and cleanup. No change to the tutorial's gameplay implementation, no copied substitute of the documented calculation. The optional UI fragment and other guide examples remain outside this execution contract. The next exact-SHA CI must pass before counting these stages or strong dispositions as certified. S6 remains open until remaining scope is resolved; S7/S8 blocked.


### S6 run #17 verified; external behavioral scope and turn-based documentation candidate

Hosted run #17 (ID `48388192222`, SHA `98d1388f48af13398b71c070577a76be5cc85c57`): four lanes PASS; 112,464 GUT assertions, zero failed/pending/orphans; GUT 216.48 s, verifier 232.92 s; 442 scripts / 2,078 edges / 0 of 64 lexical roots. Both S4 modes and all 15 S5 stages PASS. Exact damage log: HP 86, 62, 14, 0, 0; critical events 4, death events 1. All 630 internal behavioral and all 123 structural/masked pairs adjudicated, including 101 internal strong pairs; 731/731 internal pairs and 753/25,314 global findings reviewed. No blocking or suppressed pairs, no low-reference candidates, all seven facade checks PASS, 47 documents / 216 fences / 231 relative links, no unresolved relative links or import sources.

This candidate reviews all 91 non-test behavioral pairs in other/runtime (63) and other/other (28) at the verified SHA. Actual source ranges for 90 unique units inspected; identity set matched against the exact hosted artifact. The shared source-bound review engine records reasons for each pair and fails on any unresolved pair in these scopes. Existing strong and runtime review remain required. Example recipes and public runtime services are not interchangeable; client and server role checks, complementary UID directions and independent sealed validator entrypoints remain separate. No runtime or sealed tooling changes. Remaining behavioral scopes at parent: runtime/test 628, other/test 117, test/test 23,725 (24,470 total). The separate file-pair inventory groups every remaining finding without pretending grouping is adjudication; global semantic completeness remains false.

The RPG tutorial now labels four source files and two append fragments, retaining their original code. The isolated consumer assembles those exact fragments and adds a concrete game-owned DamageAbility choreography plus test driver. Its assertions cover scene-authored cost and turn cooldown, direct script grant, insufficient energy, independent attributes from one resource, bounded energy, damage 100 -> 40 -> 0, exact turn expiry, one downed event, three completed act calls, max-energy reduction and cleanup. The round roster, asynchronous tween implementation and UI fragments are not part of this test. Distribution grows from 15 to 17 mandatory stages; no earlier stage or source-bound evidence removed. Fresh four-lane CI required. No S7/S8 advancement.


### S6 run #18 verified; first complete runtime/test cohort and standalone guide acceptance

Hosted run #18 (ID `48410480457`, SHA `1d6a56ef6ee326218fbda020d2c7862010f68809`): four lanes PASS; 112,464 GUT assertions, zero failed/pending/orphans; GUT 161.55 s, verifier 174.77 s; 442 scripts / 2,078 edges / 0 of 64 lexical roots. Both S4 modes and all 17 S5 stages PASS, including exact RPG source import/run. All 731 internal findings, 22 external strong findings and 91 non-test external behavioral findings are adjudicated (844 total); zero blocking duplication. Runtime unchanged. The timing difference between hosted runs is not proof of a runtime speedup.

The candidate reviews every one of the 199 runtime/test behavioral findings involving six selected fixture/test files: test_effect_factory (101), loopback_transport (19), test_attribute_evaluation (15), test_attribute_reference (16), test_entity_composition (15), test_typed_execution_output (33). These span 70 unique source units. Both reviewed identity sets were checked against the exact run #18 uncapped artifact. Distinct production constructors, evaluator adapters, transaction receipts, event delivery, editor and debugging functions are retained separately from authored fixture inputs and independent assertions. In particular, evaluator request fixtures cannot simply delegate to the adapter being verified, and chain/registry oracles cannot be replaced with production trace methods. The existing source-bound review engine validates the new manifest, and the quality lane now requires every finding in the six-file cohort to have a current disposition. No exclusions or gate threshold changes; if cohort review fails its findings remain in the pending inventory. At the parent inventory this would leave 429 runtime/test, 117 other/test and 23,725 test/test behavioral pairs (24,271 total). Global semantic completeness remains false.

For R06, six complete public guide scripts are selected by exact class declaration from five Markdown documents, materialized byte-for-byte in a strict isolated consumer and recorded with document, line and SHA-256. The consumer probes attribute instance independence and defaults, below-half-health admission at missing target/100/50/40 HP, missing-health magnitude 60 and missing target refusal, detached context payload copying, execution capture actor/policy and declared output, and task constructor ownership/description. The weapon execution's actual arithmetic and the custom task's landing transition are not exercised by this driver. All six scripts are subject to strict cold import. The quality inventory now records those acceptance contracts and rejects unclosed fences, unresolved relative inline links and missing import sources. Documentation stage count grows from 17 to 19; earlier stages retained. No runtime or sealed policy change. Candidate requires exact-SHA CI. S6 remains open, S7/S8 blocked.


### S6 run #19 corrective structure compliance

Hosted run #19 (ID `48416476779`, SHA `cfee33030f95d086c2573b6861c28ffd4c99917b`): quality audit, distribution (all 19 stages, including the six standalone guide scripts), and multiplayer PASS; full verifier FAIL solely at LOC/Structure Gate, `test/integration/s6_documentation.py:219: prepare_documented_project params 6 > 5`. GUT independently recorded 112,464 passed, zero failed/pending/orphans (211.02 s); Godot import and duplication PASS; verifier 226.61 s but overall FAIL. The quality receipt confirms all 199 runtime/test cohort dispositions, 70 units, no cohort pending, leaving runtime/test 429, other/test 117 and test/test 23,725. These are observed lane results, not an overall certification.

Corrective candidate removes the redundant optional stem argument and maps all four existing document identities to their unchanged output stems in the shared documentation module. The guide module imports the same document identity and invokes the five-parameter helper. All four consumer drivers, source fragments, evidence filenames and acceptance markers remain unchanged. No test removed, no new scope adjudicated, no changes to runtime, sealed policy, limits, exceptions, workflows or vendor. Exact-SHA full CI remains required before further S6 work; S7/S8 blocked.


### S6 run #20 verified; second runtime/test cohort and guide execution expansion

Hosted run #20 (ID `48430860541`, SHA `4355555d8794527ffc4d96cad7d371b3a7a0951a`): four lanes PASS; GUT 112,464 assertions, zero failed/pending/orphans, 215.96 s; full verifier and lexical roots 0/64 PASS; both S4 modes and S5 distribution PASS (actual job log reports S5_ACCEPTANCE_PASS despite inconsistent summary step metadata). Quality receipt has 630 internal behavioral, 123 strong, 91 non-test external and 199 runtime/test cohort findings adjudicated, zero blocking/suppressed duplication; remaining runtime/test 429, other/test 117 and test/test 23,725. Global semantic review remains incomplete.

Candidate expands the strict runtime/test cohort to 20 test files, adding 139 exact behavioral pairs across 14 additional files and 74 source units. Reviewed inputs and outputs are distinct: typed task constructors versus fixture factories, debugger trace publication versus independent assertions, grant/capture adapters versus test authoring, physics requests versus scene setup, and networking decoding versus activation cancellation assertions. The source-bound manifest retains the previous 199 reasons unchanged; the baseline advances only after checking that none of their runtime/test source files changed between run #18 and #20. Total 338 dispositions. Expected residual runtime/test 290; actual next-run counts govern. No similarity-based waiver or runtime source change.

Guide execution candidate additionally applies the exact documented WeaponDamageExecution through the public instant-effect path: 20 attack plus 10 weapon minus 8 armor yields 22 damage, then armor 100 yields the minimum one damage (HP 78 then 77), with base/current agreement, independent attacker and no persistent instant effects. The exact documented landing task now starts with null body, checks manual terminal cancellation and immunity to late advance. Real grounded transition remains untested. Required markers extend the existing guide stage; no stage removed. No sealed tooling, vendor or workflow edits. S6 remains open; S7/S8 blocked until fresh evidence.


### S6 run #21 verified; third runtime/test review cohort and remaining cross-scope source packet

Hosted run #21 (ID `48447487394`, SHA `3451b2cd35889f2cb990638762388cdd6dc3f3b5`): four lanes PASS; GUT 112,464 assertions, zero failed/pending/orphans, 226.58 s; verifier 243.07 s, lexical roots 0/64; distribution and multiplayer PASS. The exact quality artifact 16354488240 records 338/338 runtime/test cohort dispositions with 122 source units and no pending within that cohort. Remaining behavioral scopes: runtime/test 290, other/test 117, test/test 23,725. The expanded guide acceptance passed as part of distribution; actual grounded landing transition remains outside the tested scope.

Candidate adds 99 exact runtime/test dispositions across 20 additional fixture/test files and 98 distinct units, selected as complete file cohorts from the uncapped run #21 inventory. Reviewed distinct production versus oracle contracts cover effect inhibition, capture, transaction rollback, grant/activation, cue hierarchy, networking wire boundaries, deterministic RNG, performance probes, editor separation and causal receipt mutation. All 338 earlier reasons retained unchanged; baseline advances after confirming only integration review/documentation files changed since the prior baseline. Total 437 records across 40 test files. Candidate residual runtime/test 191, other/test 117, test/test 23,725, subject to next exact receipt. The quality audit now additionally emits pending-cross-review.json with exact SHA, individual unresolved runtime/test and other/test pairs and deduplicated source excerpts/hashes, without assigning dispositions or dropping any test/test inventory. Existing strict cohort validation and sealed gates remain intact. No gameplay runtime, vendor, workflow or public API change. S6 remains open; no S7 or S8 advancement.


### S6 run #22 verified; complete other/test behavioral adjudication candidate

Hosted run #22 (ID `48449102723`, SHA `012934cb0d9d913f6c1bb2c154aaa9025547749e`): four lanes PASS; GUT 112,464 assertions, zero failed/pending/orphans, 160.66 s; full verifier 173.72 s, lexical roots reaching native boundaries 0/64. Both S4 modes and S5 distribution PASS. Quality artifact 16356365449 confirms 437/437 runtime/test dispositions across 195 units, no cohort pending. The new pending-cross-review packet contains exactly 308 pairs across 284 units: 191 runtime/test and 117 other/test. Remaining test/test count 23,725. Different runner times do not establish a performance improvement.

Candidate reviews every other/test behavioral finding in the exact run #22 packet. All 90 unique source units inspected; the 117 sorted identities were cross-checked against the packet (FNV-1a 0x60f8bc72, non-cryptographic transcription check only). The new source-bound manifest records both reviewed contracts for every pair: example ability/effect authoring versus test fixtures, predicted sample network choreography versus refusal/isolation/wire assertions, independent targeting and capture oracles, and policy file discovery versus public declaration extraction. The quality lane requires all extant other/test pairs to have a valid revision-bound disposition, emits an other-test-review receipt with sources and hashes, and removes that scope from the pending inventory only when complete. Runtime/test selection, historical manifests, sealed gates, vendor and public runtime are unchanged. Expected remaining scopes runtime/test 191 and test/test 23,725; actual counts require fresh CI. This candidate closes one entire cross scope, not the full cross review. S6 stays open; S7/S8 blocked.


### S6 run #23 verified; residual cross-scope review and closure evidence

Hosted run #23 (ID `48450030175`, SHA `2cd261c097698b5bf6c1fe22a40fba52b0c657ba`): all four lanes PASS, GUT 112,464 assertions, 0 failed/pending/orphans, 214.77 s; full verifier 231.41 s; lexical roots 0/64. Quality artifact 16356500539 records 437/437 runtime/test cohort and 117/117 other/test dispositions, no unresolved in either reviewed scope. Exact remaining runtime/test packet: 191 pairs, 207 distinct units. Test/test: 23,725 pairs across 1,520 units in 187 files. Documentation inventory: 216 fences, 21 have explicit execution contracts (4 quickstart, 5 damage, 6 RPG, 6 guides), 195 not independently executed; this includes contextual and non-GDScript fences, not 195 runnable scripts.

Candidate records the 207 source-unit contract annotations of the exact residual packet and constructs individual pair dispositions from their reviewed production and fixture/oracle responsibilities. The complete sorted unit identity/source-hash and pair-identity packet is bound to SHA-256 62b9babe42687f33c48885382d4211328e6dcf45c6c6f35ae4c7293ac23d658d, with whole-file equality against the reviewed revision. Any change invalidates this residual review rather than silently applying annotations to another unit. Existing 437 cohort and 117 other/test dispositions remain required and unchanged. The new test/test artifact enumerates every current candidate with excerpts, SHA-256, exact-source comparison and grouped file pairs. Grouping and source equality are triage evidence, not semantic adjudication; the test/test scope remains open. No candidate is removed from inventory solely by similarity or naming. No runtime, policy, gate implementation, vendor or workflow modification.

Independent review of full-verifier artifact 16356028279: nearest-rank p50/p95/p99 recomputed from all 101 raw observations for each hot-path profile. At load 1,000, on AMD EPYC 7763, grant 133271/182245/196954 us; retire 395268/480989/585439; linear delta 277354/298172/308537; indexed delta 4828/31173/37286; unpartitioned channels 2417/21717/33344; partitioned 1713/8621/19332; encode 9494/41740/46748; decode 13290/44095/46814. General load-1000 effects 999658/1673408/1780376, recomposition 47432/49728/54278, serialization 161066/168514/172365, each 101 observations. General components/tag lookup/passive reevaluation/targeting at load 1000 still have 5 observations; no representative p99 claim there. Quiet churn rounds 15–100: 0 static-byte increase and object count stable at 3105. Ordinary lifecycle churn rounds 15–100: +4,686,368 static bytes, objects 3106 to 3105, causal ledger capped at 256. This is an unresolved allocation-growth observation, not proof of a leak or its cause; do not certify memory from object counts alone. S6 remains open until test/test adjudication, allocation-growth investigation, remaining public documentation/contract and load obligations are resolved. S7/S8 remain blocked. Fresh CI must verify the new residual review.


### S6 run #24: LOC-only correction

Run #24 (`48451334812`, `831c1abc384176002e8192cff95e2622996694d8`) passed quality, distribution and multiplayer; the full verifier failed solely on `run_s6_quality.py::main` (124 LOC > 120). GUT passed 112,464 assertions, zero failures, pending or orphans, in 233.29 s; import PASS. Quality lane independently confirmed all 191 residual runtime/test dispositions (207 units, zero pending), leaving only 23,725 test/test behavioral pairs. Extract pending-inventory construction and writing into a named helper without changing selection, counts, schema, source-bound dispositions or gate policy. Fresh exact-SHA CI is required; S6 remains open for the outstanding obligations already documented above.


### S6 run #25 verified; first test/test cohort and controlled allocation experiment

CI #25 (48453352590, 59f6ddf12d632d6f44bb2060694ec3cabd9bf3b1) all four lanes PASS, including LOC. GUT 112,464 assertions, zero failures/pending/orphans, 217.41 s; full verifier 243.46 s; lexical roots 0/64. All runtime/test and other/test pairs verified. Quality artifact 16358360982: 23,725 test/test pairs, zero exact-source matches. Reviewed 149 selected pairs (31 fixture-data, 50 lifecycle, 38 effect chains, 30 stacking) across 59 source units with distinct-contract annotations. SHA-256 binds exact sorted source hashes and pair identities; whole-file equality required. Mandatory cohort validation removes only retained pairs; projected residual 23,576.

Full-verifier artifact 16358571538 reproduces static growth in assertion-rich churn, rounds 15–100: +4,687,060 bytes, object count stable at 3105 and causal ledger capped at 256; quiet churn +0 bytes and identical object count. Quiet probe retires each grant/effect immediately instead of admitting a batch first. Added strict isolated consumer experiment with separate Godot processes for batch and interleaved orders, both 101 rounds of 16 fresh packed grants and 16 effects, with no GUT assertion allocation or logging during sampling. Checks released spec/instance/effect identities, empty registries and index, bounded causal records, final owner destruction. Logs static bytes/object counts after sampling. No arbitrary byte threshold or claim of leak/cure; simpler consumer ability and attribute set rather than exact GUT fixture. Three added distribution stages are mandatory. Fresh CI needed; S6 remains open for test/test, memory, residual performance and documentation. S7/S8 blocked.


### S6 run #26: consumer command-line correction

CI #26 (48454664350, 45c313da9e818792887945b3045df35a7c52f627) quality, multiplayer and full verifier PASS; LOC PASS; GUT 112,464 assertions, zero failed/pending/orphans, 166.75 s; full verifier 179.70 s; lexical roots 0/64. Quality independently confirms 149/149 first test/test cohort dispositions, 59 units, exact fingerprint; 23,576 remaining test/test pairs. Distribution failed only in memory-batch and memory-interleaved, exit 1 without positive execution markers; memory-import and every existing distribution stage passed. Source review identifies engine log flags appended after the user-argument separator, causing the consumer's exact single-mode argument check to refuse the invocation. Insert the engine logging option before the first separator, preserving user arguments unchanged and existing behavior for commands without a separator; print rejected mode arguments for diagnosis. No relaxation of required markers, exit checks, memory invariants, sealed gates or semantic evidence. Exact-revision CI must verify the corrected invocation; no memory conclusion yet. S6 remains open.

### GF Godot-first roadmap: batch A (GF-01–GF-04), product candidate

User-directed sequencing: GF-01 through GF-04 together on main; GF-05 through GF-07 together next; GF-08 is a separately authorized redeploy onto the existing other branch, not part of this change. GF-09/S7 remains gated.

Baseline d8a71a3034f1284b5c6563f5d9140a553a9b5f1f, CI #27 (48456853084) all four lanes PASS, GUT 112,464 assertions and zero failed/pending/orphans, 127.30 s; full verifier 138.49 s; lexical roots 0/64. Isolated batch and interleaved consumers showed zero static-memory growth after causal saturation; the assertion-rich GUT probe still grew, so it is not evidence of a runtime leak.

GF-01: ordered effect membership uses one identity dictionary, normal erase does not compute a positional receipt, and rollback extraction/restoration retains positional semantics. Stack/requirement/immunity buckets use insertion-ordered identity maps; ordered snapshots and application-order sorting remain. GF-02: a semantic registry index dispatches passive and owned-tag-source candidates in grant registration order, with unsealed definitions conservatively included and explicit replacement rebuilding the index. Query evaluation, tag hierarchy, lifecycle and reentry behavior are unchanged. GF-03: obsolete bound cue scenes cannot be returned to a replaced or missing binding; dormant old instances are freed; empty contribution buckets are released and read-only probes do not create buckets. GF-04: dependency evaluation calculates legacy declaration-pass order using reachable dependency ranks instead of repeated full passes; resolvable cyclic prefixes and failure behavior retained; unchanged result objects are not allocated. Added Godot regressions for membership/rollback, policy filtering and teardown, mutable definition fallback, missing reads, order/cycles, cue rebinding and unbinding.

This is a product implementation candidate, not proof that all 27 GF-01–GF-04 obligations are certified. Real hot-path timings, mass effect applications, selective recomposition with custom callbacks, task indexing, prolonged multiplayer memory and public integration residuals need exact-SHA evidence. Historic semantic review manifests remain enforced and may flag source revisions invalidated by the actual GDScript modifications; no disposition was silently carried forward or gate weakened. No tooling or CI modification. No branch other than main. No Graph Core, Compiler or UI.


### GF batch A: CI #28 evidence reconciliation

CI #28 (48459868445, 25712a5daf6f99f9fc29dbca35b0a0a24dc28378): Godot import, full verifier, distribution and multiplayer PASS; GUT 112,629 assertions, zero failed/pending/orphans, 218.21 s; full verifier 235.20 s; roots 0/64. Quality lane alone failed on four historical source-bound inventories following actual addon changes. Compared quality artifacts 16359467916 (CI #27) and 16360528026 (CI #28). Runtime/runtime 643 candidates, 591 retained, 52 needing current dispositions; all 52 exact source-unit hash identities now annotated, including changed and new contracts. Selected runtime/test cohort 432, 431 retained, one shifted identity of unchanged snapshot_from source; other/test 118, 117 retained, one new sample/fixture pair. Residual runtime/test 189 pairs, 203 units, 201 exact path/member/source-hash matches to prior packet and two new units (policy_snapshot, cue scene fixture); all three new pair combinations inspected against source; rebind the exact packet fingerprint and annotations without changing the audit algorithm. The test/test cohort and unresolved test/test inventory remain intact. No runtime, Python executable, CI workflow or policy changes in this corrective commit. Fresh CI must confirm the four refreshed manifests; GF-01 through GF-04 remain under product validation, not unconditionally certified.
