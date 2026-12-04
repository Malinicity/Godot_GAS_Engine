# Runtime gap review

Last full verified baseline: `68f58098` (user supplied GAS_ENGINE_LOCAL_VERIFY_PASS). Graph: 379 scripts, 1709 edges, 26/41 roots reaching native boundaries. Narrow attribute reader, scalar network admission, tag semantics and effect source-index key extraction await local acceptance.

The baseline log included 18 warnings and 18 errors from deliberately invalid inputs, bounded reentrancy, suppression, migration and filesystem failures. The tag registry also attempted a redundant rollback write on failure. The registry now stages the candidate and publishes only after successful persistence; the GUT runner refuses unhandled diagnostics, and negative tests assert their specific errors and warnings. Production diagnostics remain enabled. No Graph Core or new UI work is authorized.

| Gap | Current implementation and remaining boundary |
|---|---|
| 01 Hexagonal dependencies | Combined with GAP-02: canonical tag state, typed command output port and event dispatcher/delivery port separated into physical layers; direct boundary checks added; grant registry, timing queries, chained-effect delivery port and attribute publication extracted; all twelve identified collaborator reverse edges removed and verified; immutable activation receipt separates command and debugger outcomes; full package dependency inversion remains open. See [architecture review](hexagonal-architecture-audit.md). |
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
