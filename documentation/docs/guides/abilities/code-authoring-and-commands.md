# Code authoring and queued ability commands

A local ability can be a GDScript extending GameplayAbility. Declare its exported configuration in code (including in a zero-argument constructor). Grant it directly:

```gdscript
var handle: GameplayAbilityHandle = asc.give_ability_script(preload("res://abilities/fireball.gd"))
var result: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
```

No PackedScene or serialized scene is created. A single prepare/validate/commit path serves scenes and scripts; PER_ACTOR and PER_EXECUTION use the same grant/activation lifecycle. Options are applied before grant observers. Script lookup works for either source. Script grants currently require LOCAL_ONLY, REPLICATE_NO and direct input replication disabled: network definition resolution remains the existing scene adapter, not an implicit second wire protocol. A script constructor must not require arguments.

External controllers can instead submit typed commands through `asc.command_queue.enqueue_activate(handle)` or `enqueue_remove(handle, policy)`. Each returns a receipt with a monotonic local sequence, status and (for activation) the ordinary typed activation result and activation id. The ASC drains up to 64 requests per process step; manually driven games can call `flush(asc, budget)`. The queue rejects overflow at 1024 requests, copies handles on admission, preserves FIFO order, and never drains newly submitted callback work in the same flush. Cleanup cancels outstanding receipts and disposal closes admission. A command is not an atomic transaction across gameplay callbacks; existing immediate methods and domain signal semantics remain unchanged.

## Scope and verification

This closes the local code-authoring path and establishes a typed, bounded ability-command ingress with causal receipts. It does not move all existing event producers to a command queue, implement an immutable domain model, or add script-based network definitions. Those are separate architecture changes. No editor or graph work is included.
