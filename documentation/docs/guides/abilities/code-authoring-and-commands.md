# Code authoring and queued ability commands

> **Integration contract:** The queue supports activation, contextual activation, removal, self and captured events, scoped cancellation and scoped target-data delivery. Immediate and queued paths share gameplay semantics but a queue receipt is not a multi-command transaction. The normal frame drains work; manually driven games must not advance the same queue twice. Inspect status and activation receipt; cancellation or closure is terminal. See [Master LLM skill / public API](../../../../llms.md). Source declarations take precedence; see the [verification status](../../verification-status.md) for exact-revision evidence.


A local ability can be a GDScript extending GameplayAbility. Declare its exported configuration in code (including in a zero-argument constructor). Grant it directly:

```gdscript
var handle: GameplayAbilityHandle = asc.give_ability_script(preload("res://abilities/fireball.gd"))
var result: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
```

No PackedScene or serialized scene is created. A single prepare/validate/commit path serves scenes and scripts; PER_ACTOR and PER_EXECUTION use the same grant/activation lifecycle. Options are applied before grant observers. Script lookup works for either source. Networked scripts require a stable resource path on every peer and a real local grant to resolve the frozen policy. Register `spec.definition.source_resource()` with the network registry. Existing scenes retain their adapter and wire schema. A script constructor must not require arguments.

External controllers can instead submit typed commands through `asc.command_queue.enqueue_activate(handle)` or `enqueue_remove(handle, policy)`. Each returns a receipt with a monotonic local sequence, status and (for activation) the immutable GameplayAbilityActivationReceipt and activation id. Automatic ASC processing drains up to 64 requests per entity per frame within a rotating global budget of 256; manually driven games can call `flush(asc, budget)` with the local cap. The queue rejects overflow at 1024 requests, copies handles on admission, preserves strict FIFO by default, and never drains newly submitted callback work in the same flush. Cleanup cancels outstanding receipts and disposal closes admission. A command is not an atomic transaction across gameplay callbacks; existing immediate methods and domain signal semantics remain unchanged.

## Scope and verification

The shared source adapter supports scenes and named scripts. Existing synchronous operations remain synchronous. Full immutable domain representations and migration of every event producer are separate work. No editor or graph work is included.

The queue accepts `enqueue_self_event(tag, magnitude, delay)`. Delayed heads preserve FIFO; advance simulation time before flushing. Terminal receipts have a bounded value-only trace of 256 entries with parent command sequence and activation identity. `recent_trace()` returns independent copies. `GameplayAbilityTaskGroup.create(ability, members, mode)` composes already-started tasks of the same activation (ALL or ANY), and is registered with the same ASC runtime. Unfinished members are cancelled when the group settles.


## Activation-scoped command admission

```gdscript
var scope: GameplayAbilityActivationScope = ability.activation_scope()
var cancelled := asc.command_queue.enqueue_cancel(handle, scope.identity())
var aim := asc.command_queue.enqueue_target_data(handle, scope.identity(), targets)
var cast := asc.command_queue.enqueue_activate_with(handle, activation_context)
var event := asc.command_queue.enqueue_gameplay_event(payload, 0.25)
```

Receipts distinguish request admission from successful delivery and report sequence, parent sequence, epoch, target/started activation ID, admission and settlement simulation times. Scoped cancellation and target delivery refuse retired or replacement activations. Context, event and target envelopes are copied before queue admission, with epoch checks around custom copy callbacks. The automatic global budget is allocated from ready queues known at the frame boundary; newly registered or newly ready work may wait until the next frame. Unused quotas are not reassigned mid-frame. Set `delivery_policy = GameplayAbilityCommandQueue.DeliveryPolicy.READY_FIRST` to permit later ready work to overtake a future-due command; default STRICT_FIFO retains existing ordering.

Capture `activation_scope()` before a raw authored await and use `scope.end_if_current()`, `scope.commit_if_current()` and `scope.submit_if_current(data)` after it. An old scope cannot end or commit a replacement activation. An arbitrary GDScript coroutine that ignores the scope and directly mutates the reused ability/scene is not sandboxed. Task completion receipts preserve the terminal reason and activation identity; task payloads remain typed by the particular task subclass. Existing immediate operations preserve their synchronous result and are not charged against the deferred queue budget.

Manual ASC simulation with automatic processing disabled (`set_process(false)`) uses the per-step local cap even when several entities are stepped within one render frame. The automatic shared budget remains unchanged. A task created for a legacy manually-active ability without an issued positive activation ID is not bound to an invented execution ID. Real execution tasks retain their activation ownership. Direct legacy target handover outside a real active execution preserves its synchronous object identity; real active executions deliver independent copies from a captured baseline. Queued target envelopes remain captured at admission and reject obsolete execution IDs.

## Causal ingress and bounded scheduling

Every composed ASC owns one GameplayIngressLedger exposed as `asc.command_queue.ingress`. Its `recent()` returns up to 256 detached, value-only terminal spans with process-local causal IDs, parent IDs, entity IDs, kind, subject, activation identity and admission outcome. The deferred receipt and existing `recent_trace()` also expose causal IDs; their local sequence, FIFO and terminal status contract is unchanged. Synchronous activation, input, remote input, removal, event, target, task registration, ability commit/end, tag/passive activation and scheduler tick/expiry share the ledger. Nested cross-ASC work preserves the causal parent; scope origin is available for later cooperative commit/end after a suspension. These are main-thread, process-local diagnostics, not a wire-session ID, persistence layer or authorization token. Immediate calls remain synchronous and are not silently converted into deferred transactions.

Automatic command allocation reserves actual ready demand (up to 64 per entity, 256 globally), protects known ready queues from late arrivals and allows late arrivals to use only unreserved capacity. An entity cannot claim twice within a frame. Delayed FIFO work is not counted as ready. Manual queue flush and disabled-auto-process ASC stepping retain the local cap.

Real-time effect debt has a per-effect cap of 64 ticks, a per-entity step cap of 256, and a shared automatic render-frame cap of 1024. Saturated local traversal rotates; automatic allocation reserves for previous outstanding debt before allocating spare work to new/late schedulers. Unused scheduler claims are returned after the step. Clocks and finite lifetime still advance when a scheduler receives zero work budget; only executed ticks consume debt, and expiry waits for pre-expiry debt. Explicit turn advancement remains a distinct synchronous simulation axis. Manual steps use the entity cap without a shared render-frame quota. `last_paid_ticks` and `last_tick_debt` expose observations for profiling, not game-time inputs.

Activation readers return independent captures; the legacy mutable `current_context` is a distinct execution view. Custom payload copy implementations must return independent deterministic copies. Tasks expose read-only lifecycle observations; use `succeed()` and `cancel(reason)` rather than assigning state or cancel reason. A group's mode is fixed after start and the winner is observational. Raw authored callbacks that ignore scope/receipt ownership remain outside the isolation contract.

## Current integration checkpoint (2026-12-14)

GF-05–07 measured ready-first and delayed-release queues, scheduler paths and finite wire workloads. `recent()` and `recent_trace()` are bounded detached diagnostics, not a durable event store or distributed total order. Preserve FIFO/READY_FIRST semantics and use activation-scoped commands for late work; do not bypass them with a second drain or direct runtime mutation.

See [verification status](../../verification-status.md) for scope and remaining acceptance work.
