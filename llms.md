# GAS_Engine — master integration skill for LLMs and coding agents

> Native Godot Gameplay Ability System (GAS), addon version 4.0.0, targeted engine Godot 4.7.2, typed GDScript. This is the consumer integration contract, not a request to develop or patch the engine.

Catalogue origin: `5a45564ca6bae4c89b2e1842bef9a25abd74e855` (2026-12-07), with additive GF-01–07 contracts reconciled below. Current verified runtime: `89d829527a036e6b4610966087f993c6e98172b6` (2026-12-14), addon tree `e66601a3dd13114a1e38df31a0b09a1f830f66b8`. [Main CI #49](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49245399652) passed all four lanes. [OpenRPG consumer CI](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930) passed on an identical addon. See [verification status](documentation/docs/verification-status.md). The declaration catalogue is not a complete semantic audit of every callable; inspect the installed source before generating code.

## 0. Mandatory agent instructions

You are integrating a third-party gameplay framework into a Godot game. Your task is to implement the game, not to rebuild GAS_Engine.

- Treat `res://addons/GAS_Engine/**` as **read-only vendor code**. Read and search it; do not edit, rename, delete, generate files inside it, patch a private method, or add game-specific behavior there. Installation/update of the complete addon is a distinct explicitly authorized dependency operation.
- Put game-owned scripts, resources, scenes, tests, UI, adapters and extension subclasses outside the addon, e.g. `res://game/combat/`, `res://game/abilities/`, `res://game/attributes/`. Project-owned tag and cue registries under `res://gas_engine/` are legitimate integration surfaces. Never overwrite unrelated game configuration.
- Do not fork, shadow a global class_name, monkey-patch a runtime, create a second ASC, or bypass an existing contract to make an example compile. Do not directly modify runtime registries, state snapshots, handles, internal queues or contribution arrays.
- Never infer APIs from Unreal Engine GAS, other Godot addons, old examples or a similarly named class. Do not invent methods, fields, enums, signals, task names or constructor parameters. No C++ API translation by spelling.
- Prefer typed GDScript, semantic Resources/RefCounted contracts, direct script grants, explicit return types, typed collections and dependency direction from game to addon. Preserve project architecture; no requirement to use visual authoring or serialized gameplay assets.
- The only exception to vendor immutability is an explicit maintainer request to change GAS_Engine itself. That is a separate task governed by its forensic backlog and quality gates, not this integration skill.
- If a needed capability does not exist, implement a game-owned adapter or subclass using verified extension points. If impossible, report the missing capability with file, symbol, expected semantics and a minimal reproduction. Do not silently modify the addon.

### Evidence hierarchy

1. Installed checkout's actual class declarations, signatures, property setters, implementations and enum values.
2. Relevant tests and fixtures at that checkout, with actual execution evidence when available.
3. This contract, then current guides, reference abilities, sample projects and README.
4. External GAS concepts only as vocabulary. Never use them as evidence of a callable API.

When these disagree, source wins. A test's existence is evidence of intended behavior, not a passing result. A previous receipt is not evidence that a newer checkout passes.

### Required workflow for every integration task

1. Locate the actual addon root and inspect `plugin.cfg`. Record revision/version, target Godot and game-owned paths. Check whether the request is local, networked, turn-based, real-time or mixed.
2. Identify the smallest supported public API path and relevant extension contract. Read declarations and bodies, then find at least one relevant test or reference example. If an API cannot be inspected, state the uncertainty and do not guess.
3. Choose ownership: which entity owns attributes, ability grants, effects, tags and input; which game object owns presentation, movement, inventory, AI and turn orchestration.
4. Plan game-only changes. Verify constructor arguments, exact case, enum members, return types, nullability, handle ownership, signals and callback lifetime before editing.
5. Implement typed game code. Check each returned receipt/result and use lifecycle-owned tasks. Do not write derived runtime state. Explicitly decide when to pay costs and what happens if a later operation fails.
6. Verify import/parse, a happy path, refusal path, cancellation/removal, repeated calls, two entities and teardown. If networking is requested, additionally test authority/client behavior using real peers. Report exact commands/results or why execution was unavailable.
7. Review the diff: no changes under vendor addon, no invented names, no incompatible game files, no unsupported guarantees. Deliver changed paths, integration instructions and remaining limitations.

## 1. Mental model and boundaries

| Type | Role | Ownership rule |
|---|---|---|
| AbilitySystemComponent | Public Node facade for one gameplay entity | Add one per entity; configure before ready; do not instantiate its abstract API layers. |
| AttributeSet / AttributeData | Authored typed attributes / numeric state | Fresh resources per instance; ASC adopts/copies sets. Current value is derived. |
| GameplayAbility | Node behavior and authored activation/cost configuration | Grant through ASC; runtime owns its instances; never invoke its body manually. |
| GameplayAbilityHandle | Grant identity | Keep handle; resolve with owning ASC; validity alone does not prove liveness. |
| GameplayAbilitySpec | Granted ability definition and runtime record | Observational read; do not mutate internals to change a running grant. |
| GameplayEffect | Authored Resource definition | Configure before spec creation; reuse identity for intended stacks/cooldowns; do not mutate admitted definitions. |
| GameplayEffectSpec | Per-application input, level, context, captures, caller data | Build before application; don't reuse a consumed/active spec as an editable template. |
| ActiveGameplayEffect / GameplayEffectHandle | Runtime receipt / persistent identity | Keep handle for later query/removal; do not manually construct/register active rows. |
| GameplayTagQuery / expression | Recursive tag predicates | Configure before use, validate, avoid cycles, use typed arrays. |
| GameplayAbilityTask | Activation-owned asynchronous work | Use sanctioned factories and registration, await completion, honor cancellation. |
| GameplayNetworkRuntime | Optional network boundary | Attach explicit entity/definition identities; game owns transport setup, authorization policy and orchestration. |

Game code owns its world, input mapping, AI, inventory, UI, combat rules, animation choices, targeting intent, movement and save/load. GAS_Engine provides mechanics, not a complete RPG, MMO, inventory, turn manager or networking stack for arbitrary state.

### Integration layout

```text
res://addons/GAS_Engine/        # vendor, read-only during integration
res://gas_engine/gameplay_tags.gd  # project-owned registry
res://gas_engine/gameplay_cues.gd  # project-owned registry
res://game/attributes/         # your AttributeSet subclasses
res://game/abilities/          # your GameplayAbility subclasses
res://game/effects/            # your effect factories / definitions
res://game/combat/             # your actor, turn, input and targeting adapters
res://game/ui/                 # observes ASC signals, not internal state
```

Enable GAS_Engine via Project Settings > Plugins. No external runtime addon or C++ build is required. Vendored GUT is for development. Use the complete addon on installation; preserve project registries on updates. See [installation](documentation/docs/getting-started/installation.md) and [configuration/export](documentation/docs/guides/configuration-and-export.md).

## 2. Minimal verified-shape code-first integration

Use the complete [Quickstart](documentation/docs/quickstart.md) for a runnable-shaped two-actor example. The following snippets are declaration-checked, not newly executed test evidence.

### Attributes and grant

```gdscript
# res://game/attributes/combat_attributes.gd
class_name CombatAttributes extends AttributeSet

const HEALTH: StringName = &"health"
@export var health: AttributeData = AttributeData.new(100.0)

func _init() -> void:
	health = AttributeData.new(100.0)

func pre_attribute_base_change(attribute_name: StringName, proposed: float) -> float:
	return clampf(proposed, 0.0, 100.0) if attribute_name == HEALTH else proposed

func pre_attribute_change(attribute_name: StringName, proposed: float) -> float:
	return clampf(proposed, 0.0, 100.0) if attribute_name == HEALTH else proposed
```

```gdscript
# res://game/abilities/strike.gd
extends GameplayAbility

func _activate_ability() -> bool:
	var aim: GameplayAbilityTargetData = get_activation_target_data()
	if aim == null or not aim.has_targets():
		return false
	if not commit_ability().is_ok():
		return false

	var amount: GameplayScalableFloat = GameplayScalableFloat.new()
	amount.value = -10.0
	var magnitude: GameplayScalableMagnitude = GameplayScalableMagnitude.new()
	magnitude.value = amount
	var modifier: GameplayEffectModifier = GameplayEffectModifier.new()
	modifier.attribute_name = CombatAttributes.HEALTH
	modifier.operation = GameplayEffectModifier.Operation.ADD
	modifier.magnitude = magnitude
	var effect: GameplayEffect = GameplayEffect.new()
	effect.policy = GameplayEffect.DurationPolicy.INSTANT
	effect.modifiers = [modifier] as Array[GameplayEffectModifier]
	var hit: GameplayTargetApplicationResult = apply_effect_to_targets(effect, aim)
	return hit.applied_count() > 0
```

```gdscript
# res://game/combat/combat_actor.gd
extends Node2D

const Strike = preload("res://game/abilities/strike.gd")
var asc: AbilitySystemComponent = null
var strike: GameplayAbilityHandle = null

func _ready() -> void:
	asc = AbilitySystemComponent.new()
	asc.attribute_sets = [CombatAttributes.new()] as Array[AttributeSet]
	add_child(asc)
	strike = asc.give_ability_script(Strike)
	if strike == null or not strike.is_valid():
		push_error("Strike grant refused")

func cast_at(target: Node) -> void:
	if strike == null or not strike.is_valid() or asc.get_ability_spec(strike) == null:
		return
	var aim: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	if not aim.append_node(target):
		return
	var context: GameplayEffectContext = GameplayEffectContext.new(self)
	context.target_data = aim
	var activation: GameplayAbilityActivationContext = GameplayAbilityActivationContext.from_effect_context(context)
	var result: GameplayAbilityActivationResult = asc.try_activate_ability_handle(strike, activation)
	if not result.is_ok():
		print("Activation refused: ", result.status)
```

The target also needs its own ASC and a health attribute. An activation receipt reports admission, not that the target was damaged. Observe `attribute_changed` on the target and the result of `apply_effect_to_targets` inside the ability. Default `auto_end_on_activate_return = true` finishes the current activation when the body returns.

## 3. Ability grants, lifecycle, input and receipts

- `give_ability_script(GDScript, GameplayAbilityGrantOptions = null)` is the primary code-first grant. The script must extend GameplayAbility and instantiate with a zero-argument constructor. Do not call `.new()` and manually attach it to an ASC.
- Scenes remain supported: `give_ability(PackedScene, level, input_id, source)` or `give_ability_with_options(PackedScene, options)`. Scene root must be a valid ability Node. Options fields: `level: float`, `input_id: int`, `input_action: StringName`, `source: GameplayAbilitySource`.
- Author ability fields in scene data, _init or setters before granting; not in _ready. Runtime uses a captured definition. Do not rely on edits to exports after grant to change that definition.
- InstancingPolicy: PER_ACTOR, PER_EXECUTION, NON_INSTANCED. ActivationPolicy: MANUAL, ON_GRANTED, ON_GAMEPLAY_EVENT, PASSIVE, WHILE_INPUT_ACTIVE. Check restrictions of a policy before selecting it, particularly non-instanced behavior and tasks.
- `try_activate_ability_handle(handle, context)` is the normal caller door. Its result has `status`, `is_ok()`, `handle`, `activation_id`, `receipt()` and a compatibility `instance` view that can be null or stale. SUCCESS means started, not completed or paid. Inspect `ability_runtime_ended(handle, instance, was_cancelled, reason)` for termination and `ability_committed(handle, result)` for payment.
- An ability's `_activate_ability() -> bool` is an override, never an external entry point. Returning false under auto-end cancels the activation; returning true ends normally by default. For a deliberate long-lived ability set auto_end_on_activate_return before grant and explicitly end/abort as appropriate. Returning false after successful payment does not promise a refund.
- Use `get_ability_spec(handle)` for liveness; compare handles with `same_as()`, not raw integer ids. Never manufacture a handle from an id, reuse it across ASCs or serialize a local instance id as network identity. Remove via `remove_ability_handle`, not queue_free on the instance. Ending is not revoking.
- Route game InputMap presses/releases via `ability_local_input_action_pressed` / `ability_local_input_action_released`, or numeric `ability_local_input_pressed` / `ability_local_input_released`. Do not feed both representations of one physical action unless intentional. Use `input_confirm()` / `input_cancel()` for interactive targeting.
- Use `init_ability_actor_info(owner, avatar, controller)` to bind persistent ownership to a replaceable avatar. `get_effect_target()` returns the current presentation/target node. Resolve collider/actor ownership with `AbilitySystemLocator.find_for_node(node)` or `GameplayAbility.find_asc_on(node)`; optionally implement game-owned `get_ability_system_component() -> AbilitySystemComponent`.

## 4. Costs, cooldowns and failure handling

Declare `costs: Array[GameplayAbilityCost]`, `cost_effect`, `custom_costs`, `cooldown_effect`, `shared_cooldown_effects` and `shared_cooldown_tags` before grant. Call `commit_ability() -> AbilityCommitResult` once inside the activation before its paid gameplay work. Check `is_ok()`. Do not manually decrement mana and independently start a cooldown.

```gdscript
# In your GameplayAbility subclass
func _init() -> void:
	var price: GameplayScalableFloat = GameplayScalableFloat.new()
	price.value = 20.0
	var mana: GameplayAbilityCost = GameplayAbilityCost.new()
	mana.mode = GameplayAbilityCost.Mode.ABSOLUTE
	mana.target_attribute = &"mana"
	mana.amount = price
	costs = [mana] as Array[GameplayAbilityCost]

	var tag: GameplayEffectTargetTagsComponent = GameplayEffectTargetTagsComponent.new()
	tag.granted_tags = [&"State.Cooldown.Strike"] as Array[StringName]
	cooldown_effect = GameplayEffect.new()
	cooldown_effect.policy = GameplayEffect.DurationPolicy.DURATION
	cooldown_effect.duration = 2.0
	cooldown_effect.components = [tag] as Array[GameplayEffectComponent]
```

The actor must own mana. Cost amounts are nonnegative; percentage modes PERCENT_OF_BASE and PERCENT_OF_CURRENT use fractions. Use effect-backed cooldowns with granted tags and legal duration/turn policies. Reuse shared cooldown definitions intentionally.

Commit status values in this checkout: SUCCESS, OWNER_MISSING, ALREADY_COMMITTED, INVALID_COST_DEFINITION, INVALID_COOLDOWN_DEFINITION, INSUFFICIENT_RESOURCES, ON_COOLDOWN, COOLDOWN_APPLICATION_FAILED, COST_APPLICATION_FAILED, RESOURCES_CHANGED_DURING_COMMIT, ACTIVATION_CHANGED_DURING_COMMIT, ROLLBACK_FAILED. Treat ROLLBACK_FAILED as a consistency fault requiring reconciliation/diagnostics, not as a harmless refusal or an automatic retry. Compensation is implemented but universal transaction guarantees remain under audit. Use `get_ability_cooldown_state(handle)` for UI, not independent timer state.

Custom cost extension: subclass GameplayAbilityCustomCost; `check(asc, spec, level) -> GameplayAbilityCustomCostCheck` is read-only; `prepare(asc, spec, level) -> GameplayAbilityPreparedCustomCost` returns a receipt or null. Its `commit() -> bool` must either take all or take nothing; `rollback() -> bool` restores precisely its own mutation and returns true only when restored. No external inventory rollback is assumed. See [costs/cooldowns](documentation/docs/guides/abilities/costs-and-cooldowns.md).

## 5. Attributes, effects, magnitudes and queries

Read via `has_attribute`, `get_attribute_base`, `get_attribute_current` (and `get_attribute_up_to_channel` when needed). Initialize sets before adding the ASC to the tree. The default share_attributes=false isolates entity sets. Use `register_attribute_set` / `unregister_attribute_set` for incremental loadouts. Use `set_attribute_base` or `apply_attribute_base_delta` and inspect AttributeMutationResult. Never write current_value, contribution arrays or the adopted attribute data directly.

- INSTANT writes durable base once; no persistent handle/tags. A successful instant application may still return an ActiveGameplayEffect compatibility receipt. Do not mistake non-null for persistent membership.
- DURATION and INFINITE non-periodic effects register contributions; removal withdraws contributions rather than reversing arithmetic. Periodic effects write base per tick. execute_periodic_on_application defaults false.
- TURN_BASED uses duration_turns and tick_on_turn_start; advance through ASC.advance_turn(turns). Your turn manager defines when to call it, exactly once per participating entity per logical turn. Frame processing does not consume turns.
- Reuse the same GameplayEffect Resource identity for intended AGGREGATE_BY_SOURCE / AGGREGATE_BY_TARGET joins; distinct definitions are not automatically equivalent just because their names match. NONE creates independent rows. Configure stack_limit_count, factor_in_stack_count, duration/period refresh and expiration policies before spec creation. Do not directly assign active.stack_count or active.spec.level/duration.
- GameplayEffectModifier.operation is ADD, MULTIPLY, DIVIDE, OVERRIDE, MULTIPLY_ADDITIVE, DIVIDE_ADDITIVE, MULTIPLY_COMPOUND or ADD_FINAL. Aggregation semantics depend on the compatibility profile; read the [attribute guide](documentation/docs/guides/attributes.md) before mixing channel-folded operations. Magnitude is a GameplayMagnitude Resource, not a raw float.
- Use GameplayScalableMagnitude.value = GameplayScalableFloat; for supplied data use GameplaySetByCallerMagnitude.data_tag, default_value, require_value and spec.set_set_by_caller(tag, value) before admission. Check its bool. For an active effect use ASC.update_active_effect_set_by_caller(handle, tag, value), not the spec's private dictionary.
- GameplayAttributeCaptureDefinition declares Actor.SOURCE/TARGET, Value.BASE/CURRENT, Policy.SNAPSHOT/LIVE, and attribute/attribute_name. Register required captures via extension declarations; source snapshots and per-target capture order matter. Do not manually cache a live reading and call it a snapshot.
- For custom combat math subclass GameplayExecutionCalculation; override execute(spec, target_asc) -> Dictionary[StringName, float] for base deltas, or execute_typed(spec, target_asc) -> GameplayExecutionOutput / execute_in(context) -> GameplayExecutionOutput for richer typed outputs. Declare required_captures() and declared_output_attributes() when relevant. No gameplay side effects during evaluation; do not apply effects, grant tags, mutate attributes, spawn actors or emit events from calculations.
- Use GameplayEffectQuery for effect_definition, asset_tags, granted_tags, source_tags, target_tags, modified_attribute, source and inhibition filter. Query active handles or counts via ASC, and remove/mutate through typed APIs. Never rely on display names for identity.

### Direct application, caller magnitude and result

```gdscript
# Called from a game controller with valid source/target ASCs.
var magnitude: GameplaySetByCallerMagnitude = GameplaySetByCallerMagnitude.new()
magnitude.data_tag = &"Data.Damage"
var modifier: GameplayEffectModifier = GameplayEffectModifier.new()
modifier.attribute_name = &"health"
modifier.magnitude = magnitude
var effect: GameplayEffect = GameplayEffect.new()
effect.modifiers = [modifier] as Array[GameplayEffectModifier]
var context: GameplayEffectContext = GameplayEffectContext.new(source.get_effect_target())
var spec: GameplayEffectSpec = GameplayEffectSpec.new(effect, context, 1.0)
if spec.set_set_by_caller(&"Data.Damage", -25.0):
	var applied: GameplayEffectApplicationResult = source.apply_effect_spec_to_target_result(spec, target)
	if not applied.is_ok():
		print(applied.status, applied.evaluation_status, applied.error_attribute_name)
```

Receiver direction matters: target.apply_gameplay_effect_result(effect, source, level) applies to target; source.apply_effect_spec_to_target_result(spec, target, aim) prepares/copies from source to target. Do not swap them. Use result.active_handle for persistent success, and verify get_active_effect(handle) before later operations. Ability-target restrictions are enforced through GameplayAbility.apply_effect_to_targets; direct ASC application is not an ability-target gate substitute.

Effect application statuses: SUCCESS, INVALID_SPEC, INVALID_DEFINITION, COMPONENT_REJECTED, EVALUATION_FAILED, IMMUNE, STACK_OVERFLOW_DENIED, CHAIN_DEPTH_EXCEEDED. Mutation statuses: SUCCESS, HANDLE_NOT_FOUND, INVALID_VALUE, INVALID_OPERATION, EVALUATION_FAILED.

### Components, status effects and tags

Author components as Resources in effect.components, not scene children. Use the actual fields:
- GameplayEffectTargetTagsComponent.granted_tags holds target tags during an active effect.
- GameplayEffectAssetTagsComponent.asset_tags describes the effect; not a target grant.
- GameplayEffectTargetTagRequirementsComponent.application_query / ongoing_query / removal_query governs admission, inhibition, removal.
- GameplayEffectChanceToApplyComponent.chance, GameplayEffectCustomCanApplyComponent, GameplayEffectImmunityComponent, GameplayEffectRemoveOtherEffectsComponent, GameplayEffectBlockAbilityTagsComponent, GameplayEffectCancelAbilityTagsComponent, GameplayEffectGrantAbilitiesComponent, GameplayEffectUIDataComponent provide focused authoring surfaces. Inspect each declaration for fields; do not assume arbitrary property names.
- GameplayEffectAdditionalEffectsComponent.on_application / on_natural_expiration / on_premature_removal / on_any_removal holds GameplayEffectConditionalEffect edges with effect, target_query, source_query. Avoid cycles.
- Custom GameplayEffectComponent hooks validate_definition, can_apply, prepare_application and discard_prepared are preflight/ephemeral preparation. Per-application state belongs to typed GameplayEffectComponentState receipts; never store it in shared authoring Resources. Use documented post-commit hooks for lifecycle work, and do not depend on reentrant effects being transactional across arbitrary callbacks.

```gdscript
var expression: GameplayTagQueryExpression = GameplayTagQueryExpression.new()
expression.operator = GameplayTagQueryExpression.Operator.ALL
expression.tags = [&"State.Alive"] as Array[StringName]
var query: GameplayTagQuery = GameplayTagQuery.new()
query.root = expression
if not query.validate().is_ok():
	push_error("Invalid tag query")
```

Use dot-separated hierarchical StringName tags and project-owned constants. add_tag/remove_tag are reference-counted holds; has_tag is hierarchical, has_tag_exact is exact. Never clear a shared tag to undo a single owned hold. Empty query matches everything as a read, but a configured block/removal has its own empty-query semantics; do not use a blank query as a safe deny-all. No circular expressions.

## 6. Targeting, events and cancellation

- Use GameplayAbilityTargetData.append_node, append_overlap, append_physics_hit or append_location. append_node returns bool. A location alone does not cause an overlap search or damage nearby actors. For physics use GameplayTargetingService with its typed request/filter classes; see [targeting](documentation/docs/guides/targeting.md).
- `GameplayEffectContext.new(instigator, causer)` is not a UE context handle. Attach target_data, ability_handle and supported typed payloads. Use GameplayAbilityActivationContext.from_effect_context or from_gameplay_event for external activation. Do not put ephemeral ability Nodes in long-lived instigator fields.
- apply_effect_to_targets returns GameplayTargetApplicationResult with attempted_targets, applied_targets, rejected_targets, missing_asc_targets, applied_effects, applications and applied_count(). Distinct colliders resolving to one ASC are deduplicated; target data is filtered per target. Rejections by ability tag rules can occur before an application receipt is made, so applications is not a complete index of all attempted nodes. Never infer all succeeded from one count.
- For a gameplay event create GameplayEventData, set event_tag, instigator, target, magnitude, optional context/target_data. Submit to the receiving ASC via try_send_gameplay_event; bool reports admission, not number of listeners or successful abilities. Declare triggers through GameplayAbilityEventTrigger.for_tag and ActivationPolicy.ON_GAMEPLAY_EVENT before grant. Read get_activation_event(). Contexts and tag readings are captured at admission; treat published payloads as observations, not commands to mutate other consumers.
- Await activation-owned tasks with completed(), **use its returned bool**, then consume result fields only when true. Do not await finished directly (a task may already have settled), or use unowned scene timers/signals to continue gameplay after cancellation.

```gdscript
func _activate_ability() -> bool:
	var windup: AbilityTaskWaitDelay = wait_delay(0.4)
	if not await windup.completed():
		return false
	var aim: GameplayAbilityTargetData = get_activation_target_data()
	if aim == null or not aim.has_targets():
		return false
	if not commit_ability().is_ok():
		return false
	# Apply your previously authored effect through apply_effect_to_targets.
	return true
```

Factory helpers on GameplayAbility/AbilityTaskFactory register their tasks. For custom tasks override the documented _on_start/_on_finish and register via owner ASC; do not manually start twice. GameplayAbilityTaskGroup.create(ability, members, Mode.ALL or ANY) accepts already-started same-activation tasks and must be registered once through ASC.register_ability_task(group). Check for null. Unfinished members cancel on settlement. For custom continuations use is_activation_current(captured_activation_id) before acting. See [tasks](documentation/docs/guides/abilities/ability-tasks.md).

## 7. Cues, input queue and lifecycle

Cues are presentation only, never gameplay authority. GameplayCueBinding uses Type.EXECUTED_ON_APPLICATION / EXECUTED_ON_PERIODIC / PERSISTENT and Replication.REPLICATED / LOCAL_ONLY. Bind scenes/scripts through project-owned GameplayCues.BINDINGS, HANDLERS and OVERRIDE_PARENT. Use ability.execute_cue(tag), or ASC.execute_cue(GameplayCueParams). Persistent cues need their returned handle and correct deactivation door; let the owning effect/ability lifecycle release its own cues. A missing/suppressed cue is not a failed gameplay effect. Do not grant health or damage inside a cue callback.

For external controllers use immediate typed ASC methods or asc.command_queue.enqueue_activate(handle), enqueue_remove(handle, policy), enqueue_self_event(tag, magnitude, delay). Receipt type GameplayAbilityCommandQueue.Receipt, status QUEUED/SUCCEEDED/REFUSED/CANCELLED/FULL/CLOSED, sequence, parent_sequence, activation and activation_id. Queue is bounded FIFO (1024 capacity, normal frame budget 64, trace 256); delayed head blocks following work; callback submissions drain on later flush. It is not a multi-operation transaction. Normal _process advances time and drains the queue; do not also advance/flush the same clock manually. If deliberately driving it with process disabled, advance_time and flush(asc, budget) explicitly; that advances the queue, not the entire ASC simulation.

cleanup() is reusable teardown, not a health reset: aborts abilities/tasks, clears grants, effects, tags and contributions, settles pending commands. Base attribute values are not restored to authored starting values. dispose() is terminal; do not reuse a disposed ASC. can_accept_gameplay() is an admission observation, not permission to reenter during teardown. Do not begin new gameplay from removal callbacks. Do not assume every residual internal ingress or arbitrary callback transaction is guarded.

## 8. Networking (only when explicitly needed)

Use [networking guide](documentation/docs/guides/networking.md) and [two-process tutorial](documentation/docs/tutorials/multiplayer-across-two-processes.md) together with current source. Local ASC calls do not automatically implement network request routing.

- One GameplayNetworkRuntime per participating process; role GameplayNetAuthority.Role.AUTHORITY or CLIENT. Use GameplayNetTransportMultiplayer.bind(SceneMultiplayer), network.set_transport(transport), peer identity from the actual connection.
- Attach each ASC with network.attach(asc, GameplayNetEntityId.of(assigned_id), owner_peer). Check bool; detach/dispose on retirement. Register stable definitions with network.registry.register_definition(resource); all peers need matching resource paths and local grants/policies. Never use get_instance_id() as wire identity.
- network.start(asc, definition) returns GameplayNetAuthority.Start, not a generic activation bool. Follow request/answer signals and the guide's orchestration. A grant announcement does not by itself create the game-side ability. Keep actual authority-side grants and owner routing consistent.
- net_execution_policy: LOCAL_ONLY, LOCAL_PREDICTED, SERVER_INITIATED, SERVER_ONLY. net_security_policy and replication_policy are separate. Validate ownership and target reachability on the authority. Replication modes FULL/MIXED/MINIMAL describe state visibility, not trust. Use typed requests and packet validation, not an arbitrary RPC or serialized Object.
- Only supported operations are predictable/compensatable. Arbitrary custom costs, external inventory, movement, periodic executions and game-side effects are not automatically predicted/rolled back. Do not claim general rollback netcode, atomic batches across arbitrary callback code, authoritative dedup guarantees beyond implemented boundaries or complete multi-peer certification.

## 9. Anti-hallucination dictionary

These foreign or fabricated spellings are **not** the GAS_Engine integration API. The right column gives the verified conceptual route, not a promise of identical behavior.

| Do not generate | Use instead |
|---|---|
| UAbilitySystemComponent, UGameplayAbility, UGameplayEffect | AbilitySystemComponent, GameplayAbility, GameplayEffect |
| GiveAbility, TryActivateAbility, FGameplayAbilitySpecHandle | give_ability_script / give_ability, try_activate_ability_handle, GameplayAbilityHandle |
| ActivateAbility called directly by the game | grant + try_activate_ability_handle; override _activate_ability only |
| MakeOutgoingSpec, ApplyGameplayEffectSpecToSelf, ApplyGameplayEffectSpecToTarget | GameplayEffectSpec.new, apply_effect_spec_result, apply_effect_spec_to_target_result |
| GetNumericAttribute / SetNumericAttributeBase | get_attribute_current / get_attribute_base, set_attribute_base |
| FGameplayTag, FGameplayTagContainer, FGameplayTagQuery | StringName, Array[StringName], GameplayTagQuery + GameplayTagQueryExpression |
| AddLooseGameplayTag, RemoveLooseGameplayTag | add_tag, remove_tag |
| UAbilityTask_WaitDelay, ReadyForActivation | wait_delay, await completed(); registered lifecycle ownership |
| SendGameplayEventToActor | receiver ASC.try_send_gameplay_event(GameplayEventData) |
| FGameplayEffectContextHandle, FGameplayAbilityTargetDataHandle | GameplayEffectContext, GameplayAbilityTargetData |
| FPredictionKey, automatic RPC replication | verified GameplayPredictionKey / GameplayNetworkRuntime contracts |
| HAS_DURATION as an enum member, direct effect.granted_tags, raw float modifier.magnitude | DurationPolicy.DURATION, GameplayEffectTargetTagsComponent, typed GameplayMagnitude |

Reject any generated API not proven in the installed checkout even when it is not listed above.

## 10. Evidence map and verification requirements

| Contract | Source/test evidence to inspect |
|---|---|
| Script grants, options, queue and immutable activation receipts | [code authoring tests](test/unit/test_code_authoring_and_commands.gd), [code authoring guide](documentation/docs/guides/abilities/code-authoring-and-commands.md) |
| Target selection, deduplication, cancellation | [target application tests](test/unit/test_ability_target_application.gd), [targeting walk](test/unit/test_targeting_to_three_victims_walk.gd) |
| Event admission and isolation | [event payload tests](test/unit/test_event_activation_payload.gd), [gameplay events](documentation/docs/guides/gameplay-events.md) |
| Effect definition lifetime, purge, reset, stacking | [lifetime definition tests](test/unit/test_effect_lifetime_definition.gd), [stacking guide](documentation/docs/guides/gameplay-effects/stacking.md) |
| Cost and activation lifecycle | [commit order tests](test/unit/test_commit_and_activation_order.gd), [ability commit contract tests](test/unit/test_ability_commit_contract.gd) |
| End-to-end grant/loadout cleanup | [contract walk](test/unit/test_ability_loadout_contract_walk.gd), [entity composition tests](test/unit/test_entity_composition.gd) |
| Tags and queries | [query tests](test/unit/test_gameplay_tag_query.gd), [hierarchical counts](test/unit/test_hierarchical_tag_counts.gd) |
| Cues | [persistent cue tests](test/unit/test_ability_persistent_cues.gd), [cue effects](test/unit/test_gameplay_cue_effects.gd) |
| Network identity, lifecycle and requests | [entity lifecycle](test/unit/test_network_entity_lifecycle.gd), [authority requests](test/unit/test_network_authority_requests.gd), [network walk](test/unit/test_network_conditions_end_to_end_walk.gd) |
| Current engine hardening limits | [forensic backlog](documentation/docs/guides/runtime-forensic-backlog-2026-12-07.md), [API audit](documentation/docs/guides/public-api-forensic-audit-2026-12-07.md) |

Game acceptance checklist: script imports; successful grant and activation; wrong/stale handles refused; attribute clamps; successful and refused effect application; no double charge on duplicate activation; timed/turn expiry; removal restores contributions only; cancellation during waits leaves no gameplay continuation; separate actor attributes; cleanup/regrant; no vendor diff. For multiplayer verify real peer setup, mismatched identity, invalid target, refusal and reconciliation.

For maintainers working in the actual addon repository (not a consuming game), existing local commands are `python tooling/local_verify.py` and `python tooling/gates/tests/hexagonal_dependency_report.py`. A consumer project need not contain those scripts. Do not alter gates or use old receipts to certify new code.

## 11. Exact signature catalogue

The following 220 selected declarations are a navigation aid. Only the selected consumer-facing methods are listed; not every public-looking engine method is a supported integration extension point. Private fields, registry mutators, internal publication hooks, transaction journals, raw effect membership and lifecycle coordinators are not game APIs. Advanced network methods require their full subsystem contract. Default expressions and multiline parameter types are taken directly from the audited source, with whitespace normalized.

### ASC entity and lifecycle

Source: [`components/ability_system_component/entity_contract.gd`](addons/GAS_Engine/components/ability_system_component/entity_contract.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func uses_channel_folded_contracts() -> bool
func register_attribute_set(authored: AttributeSet) -> RegisteredAttributeSetHandle
func unregister_attribute_set(handle: RegisteredAttributeSetHandle) -> bool
func advance_turn(turns: int = 1) -> void
func can_accept_gameplay() -> bool
func cleanup() -> void
func dispose() -> void
```

### ASC attributes, tags and events

Source: [`components/ability_system_component/state_api.gd`](addons/GAS_Engine/components/ability_system_component/state_api.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func init_ability_actor_info(owner: Node, avatar: Node = null, controller: Node = null) -> void
func get_effect_target() -> Node
func get_attribute(attribute_name: StringName) -> AttributeData
func has_attribute(attribute_name: StringName) -> bool
func get_attribute_base(attribute_name: StringName) -> float
func get_attribute_current(attribute_name: StringName) -> float
func get_attribute_up_to_channel(attribute_name: StringName, through_channel: int) -> float
func set_attribute_base(attribute_name: StringName, new_base_value: float, source_spec: GameplayEffectSpec = null) -> AttributeMutationResult
func apply_attribute_base_delta(attribute_name: StringName, amount: float, source_spec: GameplayEffectSpec = null) -> AttributeMutationResult
func initialize_attribute_overrides(overrides: Dictionary[StringName, float]) -> void
func add_tag(tag: StringName) -> void
func remove_tag(tag: StringName) -> void
func set_tag_count(tag: StringName, count: int) -> void
func clear_tag(tag: StringName) -> void
func has_tag_exact(tag: StringName) -> bool
func has_tag(tag: StringName) -> bool
func has_any_tags(query: Array[StringName]) -> bool
func has_all_tags(query: Array[StringName]) -> bool
func get_tag_duration_remaining(tag: StringName) -> float
func get_tag_turns_remaining(tag: StringName) -> int
func send_gameplay_event(event: GameplayEventData) -> void
func try_send_gameplay_event(event: GameplayEventData) -> bool
```

### ASC effects

Source: [`components/ability_system_component/effect_api.gd`](addons/GAS_Engine/components/ability_system_component/effect_api.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func apply_effect_spec_result(spec: GameplayEffectSpec) -> GameplayEffectApplicationResult
func apply_effect_spec(spec: GameplayEffectSpec) -> ActiveGameplayEffect
func apply_effect_spec_to_target_result(spec: GameplayEffectSpec, target_asc: AbilitySystemComponent, aimed_at: GameplayAbilityTargetData = null) -> GameplayEffectApplicationResult
func apply_effect_spec_to_target(spec: GameplayEffectSpec, target_asc: AbilitySystemComponent) -> ActiveGameplayEffect
func apply_gameplay_effect_result(effect: GameplayEffect, source_asc: AbilitySystemComponent = null, effect_level: float = 1.0) -> GameplayEffectApplicationResult
func apply_gameplay_effect(effect: GameplayEffect, source_asc: AbilitySystemComponent = null, effect_level: float = 1.0) -> ActiveGameplayEffect
func remove_active_effect(active_effect: ActiveGameplayEffect) -> void
func get_active_effect(handle: GameplayEffectHandle) -> ActiveGameplayEffect
func find_active_effects(query: GameplayEffectQuery) -> Array[ActiveGameplayEffect]
func find_active_effect_handles(query: GameplayEffectQuery) -> Array[GameplayEffectHandle]
func count_active_effects(query: GameplayEffectQuery) -> int
func set_active_effect_level(handle: GameplayEffectHandle, level: float) -> GameplayEffectMutationResult
func set_active_effect_stack_count(handle: GameplayEffectHandle, count: int) -> GameplayEffectMutationResult
func remove_active_effect_stacks(handle: GameplayEffectHandle, count: int) -> GameplayEffectMutationResult
func update_active_effect_set_by_caller(handle: GameplayEffectHandle, tag: StringName, value: float) -> GameplayEffectMutationResult
func set_active_effect_duration(handle: GameplayEffectHandle, seconds: float) -> GameplayEffectMutationResult
func remove_active_effects(query: GameplayEffectQuery) -> int
func remove_active_effect_by_handle(handle: GameplayEffectHandle) -> bool
func get_effect_duration_remaining(handle: GameplayEffectHandle) -> float
func get_effect_turns_remaining(handle: GameplayEffectHandle) -> int
func remove_effects_with_tag(tag: StringName) -> void
func remove_effects_from_source(source_node: Node) -> void
func get_active_effects() -> Array[ActiveGameplayEffect]
func can_afford_cost(effect: GameplayEffect, effect_level: float = 1.0) -> bool
```

### ASC cues

Source: [`components/ability_system_component/cue_api.gd`](addons/GAS_Engine/components/ability_system_component/cue_api.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func execute_cue(params: GameplayCueParams) -> void
func activate_persistent_cue(params: GameplayCueParams) -> GameplayCueHandle
func remove_all_gameplay_cues() -> void
func deactivate_persistent_cue(handle: GameplayCueHandle, params: GameplayCueParams) -> void
```

### ASC abilities and input

Source: [`components/ability_system_component/ability_system_component.gd`](addons/GAS_Engine/components/ability_system_component/ability_system_component.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func give_ability(ability_scene: PackedScene, level: float = 1.0, input_id: int = -1, source: GameplayAbilitySource = null) -> GameplayAbilityHandle
func give_ability_with_options(ability_scene: PackedScene, options: GameplayAbilityGrantOptions) -> GameplayAbilityHandle
func give_ability_script(script: GDScript, options: GameplayAbilityGrantOptions = null) -> GameplayAbilityHandle
func get_ability_spec(handle: GameplayAbilityHandle) -> GameplayAbilitySpec
func remove_ability_handle(handle: GameplayAbilityHandle, policy: AbilityRuntime.AbilityRemovalPolicy = AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY) -> bool
func try_activate_ability_handle(handle: GameplayAbilityHandle, context: GameplayAbilityActivationContext = null) -> GameplayAbilityActivationResult
func can_activate_ability_handle(handle: GameplayAbilityHandle, emit_failure: bool = false) -> bool
func bind_ability_handle_to_input(handle: GameplayAbilityHandle, input_id: int, unbind_others: bool = true) -> bool
func remove_ability(ability: GameplayAbility) -> void
func can_activate_ability(ability: GameplayAbility, emit_failure: bool = false) -> bool
func cancel_abilities_with_tags(cancel_tags: Array[StringName]) -> void
func give_ability_and_activate_once(scene: PackedScene, level: float = 1.0, source: GameplayAbilitySource = null, context: GameplayEffectContext = null) -> GameplayAbilityActivationResult
func set_remove_ability_on_end(handle: GameplayAbilityHandle) -> bool
func get_ability_specs() -> Array[GameplayAbilitySpec]
func get_ability_cooldown_state(handle: GameplayAbilityHandle) -> AbilityCooldownState
func get_held_inputs() -> Array[int]
func cancel_abilities_matching(query: GameplayTagQuery, excluding: GameplayAbilitySpec = null) -> void
func cancel_all_abilities(reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ABORTED) -> void
func clear_all_abilities() -> void
func try_activate_abilities_by_query(query: GameplayTagQuery) -> Array[GameplayAbilityHandle]
func find_ability_specs(query: GameplayTagQuery) -> Array[GameplayAbilitySpec]
func find_ability_spec_by_input(input_id: int) -> GameplayAbilitySpec
func find_ability_spec_by_script(script: Script) -> GameplayAbilitySpec
func clear_abilities_with_input(input_id: int) -> int
func block_abilities_with_query(query: GameplayTagQuery) -> void
func unblock_abilities_with_query(query: GameplayTagQuery) -> void
func is_ability_blocked(spec: GameplayAbilitySpec) -> bool
func find_effect_handle_that_granted(handle: GameplayAbilityHandle) -> GameplayEffectHandle
func bind_ability_to_input(ability: GameplayAbility, input_id: int, unbind_others: bool = true) -> bool
func ability_local_input_pressed(input_id: int) -> void
func ability_local_input_action_pressed(action: StringName) -> void
func ability_local_input_action_released(action: StringName) -> void
func ability_local_input_released(input_id: int) -> void
func input_confirm() -> void
func input_cancel(from_remote: bool = false) -> void
```

### GameplayAbility subclass API

Source: [`abilities/gameplay_ability.gd`](addons/GAS_Engine/abilities/gameplay_ability.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func get_activation_event() -> GameplayEventData
func get_activation_target_data() -> GameplayAbilityTargetData
func on_granted() -> void
func on_removed() -> void
func on_avatar_changed(_old_avatar: Node, _new_avatar: Node) -> void
func should_respond_to_event(_event: GameplayEventData) -> bool
func set_can_be_cancelled(value: bool) -> void
func is_cancellable() -> bool
func can_be_cancelled() -> bool
func get_ability_level() -> float
func get_input_id() -> int
func get_ability_handle() -> GameplayAbilityHandle
func is_activation_current(expected: int) -> bool
func check_cost() -> AbilityCommitPreflight
func check_cooldown() -> AbilityCommitPreflight
func commit_ability() -> AbilityCommitResult
func _activate_ability() -> bool
func abort_ability(reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ABORTED) -> void
func completed() -> void
func end_ability(was_cancelled: bool = false, reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ENDED) -> void
func execute_cue(tag: StringName) -> void
func activate_persistent_cue(tag: StringName, params: GameplayCueParams = null) -> GameplayCueHandle
func deactivate_persistent_cue(handle: GameplayCueHandle) -> bool
func accepts_target(target_asc: AbilitySystemComponent) -> bool
func apply_effect_to_targets(effect_res: GameplayEffect, target_data: GameplayAbilityTargetData) -> GameplayTargetApplicationResult
static func find_asc_on(node: Node) -> AbilitySystemComponent
func get_cooldown_tags() -> Array[StringName]
func get_cooldown_state() -> AbilityCooldownState
func _active_input_pressed(_asc: AbilitySystemComponent) -> void
func _active_input_released(_asc: AbilitySystemComponent) -> void
func wait_delay(seconds: float) -> AbilityTaskWaitDelay
func wait_input_pressed(input_slot: int = -1) -> AbilityTaskWaitInput
func wait_input_released(input_slot: int = -1) -> AbilityTaskWaitInput
func wait_gameplay_event(tag: StringName) -> AbilityTaskWaitGameplayEvent
func wait_gameplay_events(tag: StringName, only_match_exact: bool = false, from_asc: AbilitySystemComponent = null) -> AbilityTaskWaitGameplayEvent
func wait_target_data() -> AbilityTaskWaitTargetData
func submit_target_data(data: GameplayAbilityTargetData) -> void
func aim_with(provider: GameplayTargetProvider) -> void
func wait_overlap(area: Node, filter: GameplayTargetFilter = null) -> AbilityTaskWaitOverlap
func wait_velocity_change(direction: Vector3 = Vector3.ZERO, min_magnitude: float = 0.0) -> AbilityTaskWaitVelocityChange
func wait_effect_applied_to_target(query: GameplayEffectQuery = null) -> AbilityTaskWaitEffectAppliedToTarget
func start_ability_state(state_name: StringName) -> AbilityTaskAbilityState
func end_ability_state(state_name: StringName) -> int
func cancel_ability_state(state_name: StringName) -> int
func end_task(instance_name: StringName) -> int
func cancel_task(instance_name: StringName) -> int
func aiming_providers() -> Array[GameplayTargetProvider]
```

### AbilityTaskFactory (static helpers)

Source: [`abilities/tasks/ability_task_factory.gd`](addons/GAS_Engine/abilities/tasks/ability_task_factory.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
static func wait_attribute_change(ability: GameplayAbility, attribute: StringName, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitAttributeChange
static func wait_attribute_threshold(ability: GameplayAbility, attribute: StringName, threshold: float, comparison: AbilityTaskWaitAttributeThreshold.Comparison, trigger_immediately_if_already_true: bool = false) -> AbilityTaskWaitAttributeThreshold
static func wait_attribute_ratio_threshold(ability: GameplayAbility, of_attribute: StringName, over_attribute: StringName, ratio: float, direction: AbilityTaskWaitAttributeRatioThreshold.Direction = ( AbilityTaskWaitAttributeRatioThreshold.Direction.AT_OR_BELOW )) -> AbilityTaskWaitAttributeRatioThreshold
static func wait_tag_added(ability: GameplayAbility, tag: StringName, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitTagAdded
static func wait_tag_removed(ability: GameplayAbility, tag: StringName, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitTagRemoved
static func wait_tag_query(ability: GameplayAbility, query: GameplayTagQuery, desired: bool = true, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitTagQuery
static func wait_tag_count_change(ability: GameplayAbility, tag: StringName, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitTagCountChange
static func wait_gameplay_effect_applied(ability: GameplayAbility, query: GameplayEffectQuery, target_asc: AbilitySystemComponent = null, include_periodic: bool = false, trigger_once: bool = true) -> AbilityTaskWaitGameplayEffectApplied
static func wait_gameplay_effect_removed(ability: GameplayAbility, handle: GameplayEffectHandle, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitGameplayEffectRemoved
static func wait_gameplay_effect_removed_matching(ability: GameplayAbility, query: GameplayEffectQuery, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitGameplayEffectRemoved
static func wait_gameplay_effect_stack_change(ability: GameplayAbility, handle: GameplayEffectHandle, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitGameplayEffectStackChange
static func wait_effect_blocked_by_immunity(ability: GameplayAbility, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitEffectBlockedByImmunity
static func wait_ability_activated(ability: GameplayAbility, handle: GameplayAbilityHandle, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitAbilityActivated
static func wait_ability_activated_matching(ability: GameplayAbility, query: GameplayTagQuery, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitAbilityActivated
static func wait_ability_ended(ability: GameplayAbility, handle: GameplayAbilityHandle, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitAbilityEnded
static func wait_ability_ended_matching(ability: GameplayAbility, query: GameplayTagQuery, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitAbilityEnded
static func wait_ability_commit(ability: GameplayAbility, handle: GameplayAbilityHandle = null, target_asc: AbilitySystemComponent = null) -> AbilityTaskWaitAbilityCommit
static func wait_confirm_cancel(ability: GameplayAbility, confirm_input_id: int, cancel_input_id: int) -> AbilityTaskWaitConfirmCancel
static func repeat(ability: GameplayAbility, interval_seconds: float, repetitions: int = 0) -> AbilityTaskRepeat
static func play_animation_and_wait(ability: GameplayAbility, player: AnimationMixer, animation: StringName, stop_on_cancel: bool = false) -> AbilityTaskPlayAnimationAndWait
static func root_motion(ability: GameplayAbility, tree: AnimationTree, body: Node3D, seconds: float = 0.0) -> AbilityTaskRootMotion
static func spawn_actor(ability: GameplayAbility, scene: PackedScene, parent: Node = null) -> AbilityTaskSpawnActor
static func move_to_2d(ability: GameplayAbility, node: Node2D, destination: Vector2, seconds: float) -> AbilityTaskMoveTo
static func move_to_3d(ability: GameplayAbility, node: Node3D, destination: Vector3, seconds: float) -> AbilityTaskMoveTo
static func wait_state(ability: GameplayAbility, until: Callable, give_up_after: float = 0.0) -> AbilityTaskWaitState
static func network_sync_point(ability: GameplayAbility, for_whom: AbilityTaskNetworkSyncPoint.Wait = AbilityTaskNetworkSyncPoint.Wait.BOTH, give_up_after: float = 0.0, awaiting: GameplayPredictionKey = null) -> AbilityTaskNetworkSyncPoint
```

### GameplayEffectSpec authoring and reads

Source: [`effects/gameplay_effect_spec.gd`](addons/GAS_Engine/effects/gameplay_effect_spec.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func _init(in_effect: GameplayEffect = null, in_context: GameplayEffectContext = null, in_level: float = 1.0) -> void
func set_set_by_caller(tag: StringName, value: float) -> bool
func has_set_by_caller(tag: StringName) -> bool
func get_set_by_caller(tag: StringName) -> GameplayMagnitudeResult
func capture_source_now(source: AbilitySystemComponent) -> bool
func capture_target_now(target: AbilitySystemComponent) -> bool
func set_dynamic_granted_tags(tags: Array[StringName]) -> bool
func get_target_nodes() -> Array[Node]
func get_asset_tags() -> Array[StringName]
func get_granted_tags() -> Array[StringName]
func register_capture(definition: GameplayAttributeCaptureDefinition) -> bool
func resolve_capture(definition: GameplayAttributeCaptureDefinition, from_source_asc: AbilitySystemComponent, from_target_asc: AbilitySystemComponent) -> AttributeCaptureResult
```

### GameplayAbilityTargetData

Source: [`target_data/gameplay_ability_target_data.gd`](addons/GAS_Engine/target_data/gameplay_ability_target_data.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func append_physics_hit(hit_dict: Dictionary) -> bool
func append_node(node: Node) -> bool
func append_overlap(nodes: Array[Node]) -> int
func append_location(position: Variant, normal: Variant = null) -> bool
func has_locations() -> bool
func get_target_nodes() -> Array[Node]
func get_all_hits() -> Array[TargetHit]
func get_hits_for_node(node: Node) -> Array[TargetHit]
func first_hit_for(node: Node) -> TargetHit
func copied(only: Node = null) -> Self
func has_targets() -> bool
func force_remove_target(node: Node) -> void
func clear() -> void
```

### GameplayAbilityCommandQueue (consumer boundary)

Source: [`abilities/gameplay_ability_command_queue.gd`](addons/GAS_Engine/abilities/gameplay_ability_command_queue.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func enqueue_activate(handle: GameplayAbilityHandle) -> Receipt
func enqueue_remove(handle: GameplayAbilityHandle, policy: AbilityRuntime.AbilityRemovalPolicy = AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY) -> Receipt
func enqueue_self_event(tag: StringName, magnitude: float = 0.0, delay: float = 0.0) -> Receipt
func advance_time(delta: float) -> void
func flush(owner: AbilitySystemComponent, budget: int = FRAME_BUDGET) -> int
func pending_count() -> int
func recent_trace() -> Array[TraceEntry]
```

### GameplayNetworkRuntime (advanced integration)

Source: [`networking/gameplay_network_runtime.gd`](addons/GAS_Engine/networking/gameplay_network_runtime.gd). Signatures below are declaration excerpts, not a script to paste.

```gdscript
func forget_peer(id: int) -> void
func set_transport(value: GameplayNetTransport) -> void
func begin_batch(atomic: bool = true) -> void
func end_batch() -> bool
func flush_deferred_batch() -> bool
func publish(message: GameplayNetMessage) -> bool
func receive_packet(packet: PackedByteArray, from_peer: int) -> bool
func is_authority() -> bool
func attach(asc: AbilitySystemComponent, id: GameplayNetEntityId, owner_peer: int = GameplayNetRegistry.NO_PEER) -> bool
func detach(asc: AbilitySystemComponent) -> void
func dispose() -> void
func grant(id: GameplayNetEntityId, definition: Resource) -> bool
func revoke(id: GameplayNetEntityId, definition: Resource) -> bool
func start(asc: AbilitySystemComponent, definition: Resource) -> GameplayNetAuthority.Start
func release(asc: AbilitySystemComponent, definition: Resource) -> bool
func snapshot_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage
func delta_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage
func send_target_data(id: GameplayNetEntityId, data: GameplayAbilityTargetData, activation: GameplayNetActivationId = null, key: GameplayPredictionKey = null) -> GameplayNetMessage
func send_generic_confirm(id: GameplayNetEntityId) -> GameplayNetMessage
func send_generic_cancel(id: GameplayNetEntityId) -> GameplayNetMessage
func send_gameplay_event(id: GameplayNetEntityId, event: GameplayEventData) -> GameplayNetMessage
func send_input(id: GameplayNetEntityId, definition: Resource, input_id: int, pressed: bool) -> GameplayNetMessage
func receive_from_peer(message: GameplayNetMessage, from_peer: int) -> bool
```

## 12. Maintenance protocol

Whenever the public API changes, refresh the relevant sections and the exact signature catalogue from source, re-check the examples and regression tests, record the new audited revision and explicitly mark unexecuted tests. Never silently present a previous checkout as the current API. Consult the main [README](README.md), [manual](documentation/README.md) and [Quickstart](documentation/docs/quickstart.md). This file is intentionally at the repository root so coding agents can discover it before writing integration code.

## S6 structural compatibility note (2026-12-09)

The existing public facade script paths and global class names remain the consumer entrypoints. Their inherited implementation facets are not new authoring entrypoints. Continue to extend `GameplayAbility`, use the `AbilitySystemComponent` facade, and use the existing `GameplayEffectSpec`, `GameplayEffectEvaluator`, `AbilityRuntime`, `GameplayAttributeRuntime`, cue autoload and `GameplayNetworkRuntime` contracts. Do not instantiate their abstract implementation facets or assume their direct methods form a second supported API. Read inherited declarations when checking a signature. A lexical member inventory cannot prove callable signatures, exported metadata or runtime behavior; use strict consumer and regression evidence for those guarantees. The S6 review packet and backlog are maintenance evidence, not integration APIs.


## Entity lifecycle and command ordering (GF-05–07)

Use one ASC per gameplay entity. Its composition owns its runtime graph; do not share or transfer the graph between entities. `cleanup()` is a reusable reset; `dispose()` is terminal. A disposed component refuses input binding and attribute-set adoption/retirement. Use the handle-returning grant APIs and result-returning effect APIs; check results before accessing live instances. Keep the existing command queue policies: STRICT_FIFO blocks behind a delayed head, READY_FIRST can deliver a later ready request while preserving admission sequence among ready requests. Work admitted during callbacks is eligible on a later flush. Cue delta order and duplicate occurrences remain unchanged. These changes require verification against the installed revision; they do not broaden multiplayer guarantees.


## Registered identity and deep-copy boundary (GF-05–07)

Issued ability/effect handles represent stable owner/id identities; do not write their fields or replace a registered row's handle. Build a fresh unissued handle only when a transport or explicit test must carry a value identity. Activation receipts expose detached handle readings, not a mutable registry key. A live spec, active effect or AttributeData returned by a lookup is not an immutable observation; do not write its internal fields. Use typed ASC mutation methods. Built-in frozen magnitude capture twins are sealed; user-authored callback objects, external dependencies and child effect definition identities remain explicit extension contracts. Application contexts preserve the existing logical handle identity; target data and copy-capable payloads detach. The implemented contracts passed the scoped frozen-source verification; arbitrary external callback behavior remains outside certification.


### GF-06–07 terminal and target ownership follow-up

The historical candidate was integrated into the frozen GF-01–07 source. Existing state/cue signatures remain unchanged. Terminal retirement refuses new tag holds, actor initialization and durable or replicated attribute mutation (typed INVALID_OPERATION), and creation of new cue playback. Teardown releases and removal publication remain legal until their existing lifecycle settles. Target hit getters return detached hit values; use target-data mutators rather than modifying a returned hit to change aim. Target-specific spec copies attach an independently copied aim to the already copied context, invoking each payload copy hook only once per application copy and retaining explicit refusal on failure. Native Node identity is deliberately not cloned. These changes do not guarantee recursive immutability of arbitrary extension code or direct internal-field access; live legacy views remain a documented compatibility boundary. These regressions passed in the frozen source's main CI #49; later runtime revisions require their own CI.


### Detached observation API and payload extension contract

The additive observation APIs are present in the frozen source. Three additive signatures: read_attribute(attribute_name: StringName) -> AttributeData.Reading; read_ability(handle: GameplayAbilityHandle) -> GameplayAbilitySpec.Reading; read_active_effect(handle: GameplayEffectHandle) -> ActiveGameplayEffect.Reading. Return null for a missing entry. Results contain detached scalars and copied arrays, and copied sealed identity handles where applicable. Do not use a reading to write runtime state; use existing typed ASC mutation methods. Existing get_attribute/get_ability_spec/get_active_effect remain live compatibility accessors. Use the new reading APIs in UI and inspection code. Custom payload create_application_copy must return a distinct value, not self, another original payload or an already returned payload in the same copy. Nested semantic independence remains the extension author's responsibility. Network wire aliases remain monotonic and stable for live retained handles; local hash keys are never wire IDs. The strict standalone consumer validated these readings and the nested custom payload copy/alias refusal contract. The earlier catalogue is extended by these declarations; the complete shipped lexical inventory at the frozen source is 444 scripts and 2,756 callable declarations, not a semantic proof of each.

## 13. Independent consumer acceptance and operational rules (2026-12-14)

- The game adapts to GAS_Engine; never patch the vendor runtime to satisfy a consumer. Main's runtime is frozen during GF-08. Do not merge the integration branch into main, copy host settings over another game, or modify the addon in the consumer.
- For an explicitly authorized dependency redeploy, replace the full addon tree, verify exact tree identity, preserve host registries and UIDs, and use the deployed generators to regenerate declarations. Import with the real project settings; if a custom theme depends on an unimported font, bootstrap the cache and restore the original theme before strict import. Fix host or optional dependency lifecycle errors outside GAS.
- Prefer public ASC methods and the three detached readings. Distinguish `GameplayAbility.completed() -> void`, `GameplayAbilityTask.completed() -> bool` and `GameplayAbilityActivationScope.completed() -> bool`. Capture the scope before asynchronous work; use its guarded operations and verify `is_open()` before applying gameplay. Live compatibility getters are not permission to mutate runtime rows.
- OpenRPG's exact automated receipt includes 47 gameplay checks, 16 overlay checks, 34 Dialogic checks and two actual combat completions (both defeats). Do not claim a complete playthrough, victory, performance certification or unlimited-session stability. Two ObjectDB instances remained reported on each editor import exit, not on runtime probes. Main's finite real ENet tests are separate from this local consumer.
- Use actual installed MCP tools only after discovering their schemas. Do not assume a Godot MCP server, tool name, editor access, background task or execution receipt exists. If no execution tool is connected, provide explicit local commands and report the limitation. This file is agent guidance, not an MCP server implementation or registration manifest.
- See [compact portable agent skill](documentation/skills/gas-engine/SKILL.md), [verification status](documentation/docs/verification-status.md) and [turn-based RPG tutorial](documentation/docs/tutorials/integrate-gas-into-a-turn-based-rpg.md).
