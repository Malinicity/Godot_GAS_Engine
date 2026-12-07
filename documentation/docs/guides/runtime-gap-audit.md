# Runtime gap review

Last full verified baseline: `3dca28b45b8d5c77000652ab1bc8379e235b3a41` (user supplied full local verifier PASS on 2026-12-04). Graph: 410 scripts, 1766 edges, 0/61 domain/application roots reaching native boundaries. HEX-002 closed within the audited dependency scope.

The baseline log included 18 warnings and 18 errors from deliberately invalid inputs, bounded reentrancy, suppression, migration and filesystem failures. The tag registry also attempted a redundant rollback write on failure. The registry now stages the candidate and publishes only after successful persistence; the GUT runner refuses unhandled diagnostics, and negative tests assert their specific errors and warnings. Production diagnostics remain enabled. No Graph Core or new UI work is authorized.

| Gap | Current implementation and remaining boundary |
|---|---|
| 01 Hexagonal dependencies | Combined with GAP-02. HEX-002 closed and verified on `3dca28b4`: zero outward routes from all 61 domain/application roots under the unchanged dependency report. All twelve identified direct collaborator reverse edges removed and verified (HEX-003). Remaining native compatibility ingress, legacy coordinator internals and broader architectural acceptance remain tracked; do not confuse lexical closure with full framework independence. See [architecture review](hexagonal-architecture-audit.md). |
| 02 ASC composition | Combined with GAP-01: dedicated entity composition root owns construction, wiring, frame order, reset and disposal; existing facade retains compatibility and residual use cases. Full facade decomposition remains open. |
| 03 Activation context | Independent execution owners, monotonic activation IDs, captured result identity. Authored raw awaits remain cooperative. |
| 04 Definitions | Field replacements refused after capture, array membership read-only. Native nested resources remain mutable identity-bearing objects. |
| 05 Task cancellation/composition | Scoped cancellation and ALL/ANY groups sharing registry and terminal cleanup. |
| 06 Network identity/version | Schema 3 and bounded authenticated connection replay window (P0). |
| 07 Replication baseline | Acknowledged snapshots and deltas (P0). |
| 08 Shared transactions | Exact-value attribute compensation shared by costs and opt-in prediction writes. Legacy deltas remain; no universal transaction over arbitrary effects and callbacks. |
| 09 Command queue | Bounded FIFO activation, removal and local self-event; simulation-time delay, reentrancy protection, cancellation. Existing synchronous operations stay synchronous. |
| 10 Model tests | Fixed-seed command queue model; protocol-wide fuzzing remains open. |
| 11 Local quality gates | Existing local verifier, no paid services or CI. |
| 12 Graph | Explicitly deferred; no graph or UI changes permitted. |
| 13 Causal trace | Bounded command completion trace with parent sequence and activation identity. Cross-subsystem tracing remains open. |
| 14 Code-first | Scene or script source through a shared grant pipeline. Named script definitions in registry and policy resolution. Peers must have the same script and corresponding grant. |
| 15 Distribution | Existing isolated consumer test; fresh import/editor/runtime/export evidence required for this revision. |

Run `python tooling/local_verify.py` and `python tooling/distribution_check.py`. Exports without templates are SKIPPED, not certification. No quality policy has been weakened.

Latest validated baseline: `d7ed8968`, user supplied full local verifier PASS. Latest measured graph is still `efaa95a1`; no count is inferred for the next revision. Commit admission, chain sequencing and cost read/arithmetic separation implemented; remaining native contracts and full verification still required.

`ff8abb6f`: local Godot and GUT PASS, 233 gate self-tests PASS, full verifier blocked by LOC 463/450. Reported graph 10/54. Split architecture tests, extracted semantic active membership/index, requirement roots and activation/purge publication boundaries. New local validation pending; no inferred graph count.

Closure update: `3dca28b4` full local verification PASS, graph 0/61. This supersedes earlier baseline and pending HEX-002 statements above. Next priority after the dependency milestone: audit remaining GAP-01/02 acceptance and deep authored definition immutability (GAP-04), then shared transaction scope (GAP-08), following the master backlog. No authorization to start GAP-12.

## Auditoría posterior a HEX-002

Auditoría estática dirigida de la revisión `17490a24`: [Runtime forensic audit](runtime-forensic-audit-17490a24.md). Inventario completo de rutas y 37 hallazgos accionables, con evidencia, severidad, distinción de condición comprobada/riesgo/evidencia faltante y aceptación. No sustituye la certificación de cada GAP ni las ejecuciones locales. Priorizar integridad de replicación y transacciones junto con la encapsulación residual; preservar el orden de dependencias del backlog. Graph Core y nueva UI bloqueados.

## Post-audit integrity batch

Source baseline `b7ebce47`: FA-ARCH-01 guarded duplicate/null membership, protected index replacement and copied borrowed views; FA-CMD-02 public receipt fields observational, terminal settlement internal; FA-NET-01 checked native attribute writes, failed state apply refuses without sequence promotion, notification or ACK; FA-NET-03 wire and direct application bound reference counts (1023/tag, 8192 aggregate incoming references or actual tag mutations/reading), preflight before writes, refuse reentrant count drift. Schema bytes for admitted readings unchanged. The replication entity port now returns a bool from write_attribute and requires accepts_attribute; ASC replication method returns the mutation result. Invalid or unsupported attributes now refuse rather than silently skip. These deliberately tighten compatibility and must be validated locally. Membership index's diagnostic/refile API and GDScript underscore-internal fields are not a security sandbox. A failed write after prior callbacks can still leave partial state: discard received baseline and require a full snapshot, not a claimed shared transaction. Retry/resync scheduling, late ACK starvation, transactional publication, ownership revisions and broader FA-ARCH-01/FA-NET-01 certification remain open. Added eight GUT tests (including seeded membership model) and one static guard, pending local validation. No policy seal, Graph Core or UI changes.

## Definition and prediction integrity batch (2026-12-07)

User supplied full local verifier PASS on `ff6d17a3`: 238 gate tests, 15 parity receipts, 673 source files scanned for LOC, 375 nonblocking duplication findings, Godot/GUT PASS and graph 410 scripts/1767 edges/0 of 61 outward roots. FA-DEF-01: captured built-in cost, attribute-reference, scalable-value, query-expression and event-trigger resources now seal detached copies, retaining typed authoring APIs and read-only nested arrays. Curves remain native mutable resources: the frozen scalable value owns a private duplicate and returns a defensive copy; evaluation reads private storage. Built-in cost/query/trigger capture uses DEEP_DUPLICATE_ALL. Native effect and custom cost definitions still use existing duplication and identity, not deeply immutable; GAP-04 remains open. FA-TXN-03/FA-NET-07: rejection now returns a value-only outcome with reversed/no-change/unresolved counts, retains legacy int API, detaches settled operations/windows before callbacks, closes descendants on terminal answers, refuses recursive reversal, checks native delta result and tag progress; exposes prediction_reconciliation_required for unresolved compensation. Unknown false outcomes are conservative and are not replayed; automatic resync, per-entity operation routing, versioned ownership/ABA and shared journal/transaction scope remain pending. No claim that callback side effects are atomic or that native authoring is fully frozen. Four new GUT tests and one static test, pending local verification. No policy seal or Graph/UI changes.
