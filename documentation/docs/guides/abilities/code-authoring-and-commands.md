# Code authoring and queued ability commands

> **Integration contract:** Use this queue only for supported activate/remove/self-event commands. Immediate and queued paths share gameplay semantics but a queue receipt is not a multi-command transaction. The normal frame drains work; manually driven games must not advance the same queue twice. Inspect status and activation receipt; cancellation or closure is terminal. See [Master LLM skill / public API](../../../../llms.md). Source declarations take precedence; examples are not newly executed verification evidence.


A local ability can be a GDScript extending GameplayAbility. Declare its exported configuration in code (including in a zero-argument constructor). Grant it directly:

```gdscript
var handle: GameplayAbilityHandle = asc.give_ability_script(preload("res://abilities/fireball.gd"))
var result: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
```

No PackedScene or serialized scene is created. A single prepare/validate/commit path serves scenes and scripts; PER_ACTOR and PER_EXECUTION use the same grant/activation lifecycle. Options are applied before grant observers. Script lookup works for either source. Networked scripts require a stable resource path on every peer and a real local grant to resolve the frozen policy. Register `spec.definition.source_resource()` with the network registry. Existing scenes retain their adapter and wire schema. A script constructor must not require arguments.

External controllers can instead submit typed commands through `asc.command_queue.enqueue_activate(handle)` or `enqueue_remove(handle, policy)`. Each returns a receipt with a monotonic local sequence, status and (for activation) the immutable GameplayAbilityActivationReceipt and activation id. The ASC drains up to 64 requests per process step; manually driven games can call `flush(asc, budget)`. The queue rejects overflow at 1024 requests, copies handles on admission, preserves FIFO order, and never drains newly submitted callback work in the same flush. Cleanup cancels outstanding receipts and disposal closes admission. A command is not an atomic transaction across gameplay callbacks; existing immediate methods and domain signal semantics remain unchanged.

## Scope and verification

The shared source adapter supports scenes and named scripts. Existing synchronous operations remain synchronous. Full immutable domain representations and migration of every event producer are separate work. No editor or graph work is included.

The queue accepts `enqueue_self_event(tag, magnitude, delay)`. Delayed heads preserve FIFO; advance simulation time before flushing. Terminal receipts have a bounded value-only trace of 256 entries with parent command sequence and activation identity. `recent_trace()` returns independent copies. `GameplayAbilityTaskGroup.create(ability, members, mode)` composes already-started tasks of the same activation (ALL or ANY), and is registered with the same ASC runtime. Unfinished members are cancelled when the group settles.
