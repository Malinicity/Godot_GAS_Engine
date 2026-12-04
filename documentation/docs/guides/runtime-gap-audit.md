# Runtime gap review

Last full verified baseline: `81c6cba6` (1,695 tests, 38,338 assertions, zero orphans and unhandled diagnostics, 203 gate self-tests). Local evidence for `2a36df9b`: clean import and 1,699/1,699 GUT tests, 38,446 assertions, zero orphans and unhandled diagnostics; full verifier failed four new duplication findings from the tag-change enum switch. This revision removes that switch and extracts event delivery; verification of this revision remains pending.

The baseline log included 18 warnings and 18 errors from deliberately invalid inputs, bounded reentrancy, suppression, migration and filesystem failures. The tag registry also attempted a redundant rollback write on failure. The registry now stages the candidate and publishes only after successful persistence; the GUT runner refuses unhandled diagnostics, and negative tests assert their specific errors and warnings. Production diagnostics remain enabled. No Graph Core or new UI work is authorized.

| Gap | Current implementation and remaining boundary |
|---|---|
| 01 Hexagonal dependencies | Combined with GAP-02: canonical tag state, typed command output port and event dispatcher/delivery port separated into physical layers; direct boundary checks added; full package dependency inversion remains open. See [architecture review](hexagonal-architecture-audit.md). |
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
