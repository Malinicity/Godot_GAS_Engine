# Runtime gap review

Baseline: 915ced74 (P0/P1 verified on 7fd8f33; new code-authoring test file failed to parse). This commit is implementation evidence, not an execution certificate.

| Gap | Current implementation and remaining boundary |
|---|---|
| 01 Hexagonal dependencies | Instancing adapter, command ingress, task composition and attribute compensation separated. Full package dependency inversion remains open. |
| 02 ASC composition | Existing facade and delegated runtimes; explicit queue flush. Full facade decomposition remains open. |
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
