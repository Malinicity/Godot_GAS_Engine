# Master forensic backlog — 2026-12-07

Source: Continuity Anchor and Master Forensic Audit, 2026-12-07 (20 pages), superseding the earlier 37-finding status while retaining every ID and acceptance criterion. Parent: `15c12396d5c46f9144c65bd9f3766cab547853de`; last complete PASS `827eed8931e389833ea4c314535d4dd373286901`. The previous [forensic audit](runtime-forensic-audit-17490a24.md), [gap audit](runtime-gap-audit.md) and [hexagonal audit](hexagonal-architecture-audit.md) remain historical evidence.

**Not certified.** Parent import PASS, GUT FAIL: 1786/1787 cases, 41521 passing assertions, 1 failed, 0 orphans/unhandled; 241 gate self-tests, 15 receipts, graph 415/1797/0 of 63. The intermediate static PASS was not full verification. This changeset implements the S0 source repair and adds regression coverage; no Godot, GUT, full gate or graph run is claimed for it. Identify this changeset by the SHA of the commit containing this file. Do not start S1 until full local PASS and a freshly measured 0/N lexical dependency graph. No test removal, gate weakening or Graph/UI work.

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
| FA-REG-01 | P0 D+C; I | S0 admission repair above; exact-SHA GUT/full PASS required. |
| FA-REG-02 | P1 R; I | S0 external isolation and teardown; exact-SHA GUT/full PASS required. |
| FA-ARCH-01 | V ff6d17a3 | Membership getter/snapshot/dedup; index/model residual. |
| FA-ARCH-02 | A | Native coordinators, actual use cases and ownership, not LOC cosmetics. |
| FA-ARCH-03 | A | Composition reset/advance/dispose/rebind, partial wiring, reentrant callbacks. |
| FA-ARCH-04 | A | Dynamic dependencies, editor closure, ports/cycles, residual HEX acceptance. |
| FA-DEF-01 | V 7b4c1258, A deep | Costs/ref/query/trigger/Curve built-in freeze; custom and mutable effect children. |
| FA-DEF-02 | V clock 827eed89, I lifetime 15c12396 | Modifiers, executions, live, cues, chain, stack version compatibility. |
| FA-DEF-03 | A | Aliases, identity/version/cycles, custom copy, native identity vs authored value. |
| FA-TXN-01 | P0 R; I | Cost journal and revisions; indirect writes, ABA, storage/clamp, custom costs. |
| FA-TXN-02 | A; self-purge repair I | Typed purge rollback, failed restore, shared stage/commit/compensate/publish. |
| FA-TXN-03 | V outcome/revision, A | Legacy delta/tag ABA, shared transaction, reconciliation and resync. |
| FA-TXN-04 | I/A | Guards/one-shot virtual debit; callback visibility, terminal publication, shared transaction. |
| FA-LIFE-01 | C/R A | Stack initial lifetime vs incoming spec; complete semantic compatibility/versioned join. |
| FA-LIFE-02 | C/R A | Expiry membership recheck and every mutation result; no resurrection. |
| FA-LIFE-03 | R A | Lazy lifetime capture/AoE, mutable stack identity, resource cycles. |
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
| GAS-012 | Composer removed; inspect remaining writers; never recreate Composer. |

HEX-001 composition partial construction/ownership; HEX-002 closed at 3dca28b4 (documented 17490a24), parent 0/63, remeasure without reopening absent evidence; HEX-003 twelve direct cycles removed, transitives pending; HEX-004 tag state separated, redirects/I/O/ports; HEX-005 command port, all producers; HEX-006 composition lifecycle; HEX-007 activation receipt value-only, other contracts pending; HEX-008 dispose networking, sessions/rebind; HEX-009 33 relocated, UID/path compatibility; HEX-010 synchronous publication adapters, postcommit transaction pending.

## Master sequence (all GAP IDs)

| Stage | GAP | Status and next criterion |
|---|---|---|
| S0 | GAP-03/05/09 | Source repair I; full validation required. |
| S1 | GAP-01/02 | A; residual composition/ownership/ports/cycles/facade. |
| S1 | GAP-04 | A; deep immutable semantic authored readings and identity/version. |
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
