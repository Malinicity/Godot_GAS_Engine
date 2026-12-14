# Runtime lifecycle and remote-event contracts

> **Integration contract:** Current acceptance: this is an implemented lifecycle contract, not a fresh passing GUT receipt. During reset or disposal refuse new gameplay; callbacks must not attempt to restart work from the retired activation. Use the public results and terminal receipts. See [Master LLM skill / public API](../../../../llms.md). Source declarations take precedence; see the [verification status](../../verification-status.md) for exact-revision evidence.


- A task is registered once, in CREATED state. `await task.completed()` returns a bool, including when the task already finished; false means cancellation or an expired activation. `cancel_reason` persists. Always branch before continuing gameplay.
- Capture `activation_id` before any arbitrary await and use `is_activation_current(id)` before resuming writes, cues or commits. Godot cannot forcibly cancel user-authored raw signal awaits. The framework ignores stale activation returns and protects start/end/commit transitions.
- The authority rejects remote gameplay events by default. Explicitly opt in with `network.requests.allow_remote_event(tag, magnitude)`. The approved tag is exact, the magnitude is chosen by the authority, and both source and target are reconstructed from the addressed entity with server-owned tags. Foreign identities and optional objects are refused. Use separately validated game-specific commands for cross-entity actions. Remove permission with `disallow_remote_event(tag)`. Local ASC gameplay events are unaffected.
- Custom cost compensation now returns bool. This is an intentional API change. A failed rollback is reported, never silently presented as a clean refusal.
- The latest activation event remains readable after completion for inspection. The next activation replaces its context, including direct calls with no event. Each body invocation has a separate internal Node owned by the ability. Retirement revokes its completion authority before any end callbacks, queues it for deletion and drops the current execution reference. Only the current execution object and matching activation identity can publish a body result. PER_ACTOR still preserves its public ability Node and authored fields across retriggers. Raw awaits in authored bodies remain cooperative; check the activation identity before resuming gameplay side effects.

## Current integration checkpoint (2026-12-14)

The GF-01–07 source passed all four main CI lanes at `89d8295`; the independent OpenRPG consumer later passed its cancellation contracts. This does not certify every custom callback. Disposed ASCs reject new work, and teardown releases remain lifecycle-owned. Do not restart retired activations from callbacks.

See [verification status](../../verification-status.md) for scope and remaining acceptance work.
