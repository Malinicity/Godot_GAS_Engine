---
title: Quickstart
sidebar_position: 1
description: Create a code-first Godot ability, grant its script, target an actor and inspect typed results.
---

# GAS_Engine in 10 minutes

> **Integration contract:** This is the preferred code-first walkthrough for the audited checkout. Check both the activation receipt and the actual effect outcome. For paid abilities, plan validation, commitment and failure handling separately. Run the example in the installed Godot version before treating the illustrative output as evidence. See [Master LLM skill / public API](../../llms.md). Source declarations take precedence; see the [verification status](verification-status.md) for exact-revision evidence.


This example targets Godot 4.7.2 and GAS_Engine 4.0.0. It creates a local two-actor combat demonstration with no ability scene or serialized effect assets. The arena is the only scene you need to create. All code belongs to your game, outside the addon.

Read the [master LLM integration contract](../../llms.md) when using a coding agent. The S6 documentation acceptance runner extracts the four file-labeled scripts below directly from this Markdown, records their SHA-256 hashes, imports a standalone strict consumer and drives its documented input path. A passing exact-revision `documented-quickstart-import` and `documented-quickstart-run` receipt is the evidence of execution; the optional overlay fragment is not part of those four files.

## Step 1: Install

Copy the entire `addons/GAS_Engine/` folder into your project's `addons/` folder. Enable **GAS_Engine** in **Project → Project Settings → Plugins**. No build step. Keep the vendor addon unchanged and put your scripts under `res://quickstart/`. See [Installation](getting-started/installation.md).

## Step 2: Declare attributes

**`res://quickstart/hero_attributes.gd`**

```gdscript
class_name HeroAttributes extends AttributeSet

const HEALTH: StringName = &"health"

@export var health: AttributeData = AttributeData.new(100.0)
@export var max_health: AttributeData = AttributeData.new(100.0)

func _init() -> void:
	health = AttributeData.new(100.0)
	max_health = AttributeData.new(100.0)

func pre_attribute_base_change(attribute_name: StringName, proposed: float) -> float:
	return _bounded(attribute_name, proposed)

func pre_attribute_change(attribute_name: StringName, proposed: float) -> float:
	return _bounded(attribute_name, proposed)

func _bounded(attribute_name: StringName, value: float) -> float:
	if attribute_name == HEALTH:
		return clampf(value, 0.0, max_health.current_value)
	return maxf(value, 0.0)
```

Create fresh AttributeData in _init instead of relying on shared exported resource defaults. The ASC adopts copies by default. Never assign current_value to deal damage or heal; it is derived.

## Step 3: Create the ability script

**`res://quickstart/fireball.gd`**

```gdscript
extends GameplayAbility

@export var damage: float = 30.0

func _activate_ability() -> bool:
	var aimed: GameplayAbilityTargetData = get_activation_target_data()
	if aimed == null or not aimed.has_targets():
		return false

	# This example has no costs/cooldowns, but uses their real commit contract.
	var paid: AbilityCommitResult = commit_ability()
	if not paid.is_ok():
		return false

	var hit: GameplayTargetApplicationResult = apply_effect_to_targets(_damage_effect(), aimed)
	print("Targets applied: ", hit.applied_count(), "; rejected: ", hit.rejected_targets.size())
	return hit.applied_count() > 0

func _damage_effect() -> GameplayEffect:
	var amount: GameplayScalableFloat = GameplayScalableFloat.new()
	amount.value = -damage

	var magnitude: GameplayScalableMagnitude = GameplayScalableMagnitude.new()
	magnitude.value = amount

	var modifier: GameplayEffectModifier = GameplayEffectModifier.new()
	modifier.attribute_name = HeroAttributes.HEALTH
	modifier.operation = GameplayEffectModifier.Operation.ADD
	modifier.magnitude = magnitude

	var effect: GameplayEffect = GameplayEffect.new()
	effect.policy = GameplayEffect.DurationPolicy.INSTANT
	effect.modifiers = [modifier] as Array[GameplayEffectModifier]
	return effect
```

The default auto_end_on_activate_return ends the ability when its body returns. The body returns whether it reached a target; the external activation receipt only reports whether activation started. Returning false after a successful paid commit does not automatically refund a cost. For paid skills choose validation and payment order deliberately.

## Step 4: Give the ability to a character

**`res://quickstart/quickstart_character.gd`**

```gdscript
class_name QuickstartCharacter extends Node2D

const FireballScript = preload("res://quickstart/fireball.gd")
var asc: AbilitySystemComponent = null
var fireball: GameplayAbilityHandle = null

func _ready() -> void:
	asc = AbilitySystemComponent.new()
	asc.name = "AbilitySystemComponent"
	asc.attribute_sets = [HeroAttributes.new()] as Array[AttributeSet]
	add_child(asc)
	fireball = asc.give_ability_script(FireballScript)
	if fireball == null or not fireball.is_valid():
		push_error("Fireball grant refused")

func cast_fireball_at(target: Node2D) -> void:
	if fireball == null or not fireball.is_valid() or asc.get_ability_spec(fireball) == null:
		return
	var aim: GameplayAbilityTargetData = GameplayAbilityTargetData.new()
	if not aim.append_node(target):
		return
	var context: GameplayEffectContext = GameplayEffectContext.new(self)
	context.target_data = aim
	var activation: GameplayAbilityActivationContext = GameplayAbilityActivationContext.from_effect_context(context)
	var result: GameplayAbilityActivationResult = asc.try_activate_ability_handle(fireball, activation)
	print("Activation: ", GameplayAbilityActivationResult.Status.keys()[result.status])
```

Direct script grants use the same runtime grant/activation lifecycle as scene grants. The script constructor must accept zero arguments. Set authored activation policies, costs and cooldowns before granting. Keep the handle and use get_ability_spec(handle) to resolve it; a syntactically valid handle may be stale.

For a scene-based alternative, attach fireball.gd to a plain Node root, set authored properties in the Inspector, save fireball.tscn and call `asc.give_ability(preload("res://quickstart/fireball.tscn"))` instead. Do not grant both versions unless you want two grants.

## Step 5: Run a two-actor arena

Create a Node2D scene with this script, save it as `res://quickstart/arena.tscn` and run it.

**`res://quickstart/arena.gd`**

```gdscript
extends Node2D

var hero: QuickstartCharacter = null
var dummy: QuickstartCharacter = null

func _ready() -> void:
	hero = _spawn("Hero", Vector2(200.0, 300.0))
	dummy = _spawn("Dummy", Vector2(600.0, 300.0))
	dummy.asc.attribute_changed.connect(_on_dummy_attribute_changed)
	print("Dummy starting health: ", dummy.asc.get_attribute_current(HeroAttributes.HEALTH))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		hero.cast_fireball_at(dummy)
		print("Dummy now: ", dummy.asc.get_attribute_current(HeroAttributes.HEALTH))

func _spawn(named: String, at: Vector2) -> QuickstartCharacter:
	var character: QuickstartCharacter = QuickstartCharacter.new()
	character.name = named
	character.position = at
	add_child(character)
	return character

func _on_dummy_attribute_changed(
	attribute_name: StringName, old_value: float, new_value: float, _spec: GameplayEffectSpec
) -> void:
	print("Dummy %s: %s -> %s" % [attribute_name, old_value, new_value])
```

Ensure ui_accept is bound to Enter or Space. The expected first cast (illustrative, not an execution transcript) moves dummy health from 100 to 70, reports one applied target and activation SUCCESS. Subsequent casts should reach 40, 10 and 0; the clamp prevents a negative health value. The hero's health should remain 100. Neither character needs a sprite or collision body for this direct target example.

## Step 6: Optional debugging overlay

Add this after spawning the dummy in arena._ready:

```gdscript
var overlay_scene: PackedScene = load(GasDebugOverlay.SCENE) as PackedScene
var overlay: GasDebugOverlay = overlay_scene.instantiate() as GasDebugOverlay
add_child(overlay)
overlay.watch(dummy.asc)
```

The Attributes tab should show base and current health. The dummy also has a Fireball grant because both characters use the same class. The Active effects tab should not retain an INSTANT damage application, and no tag is granted by it.

## Step 7: Verify and diagnose

| Check | Expected contract |
|---|---|
| Import and scene execution | No new parser/runtime errors. |
| Script grant | Non-null valid handle; get_ability_spec resolves it. |
| Activation | SUCCESS is admission only; inspect actual target result and attribute signal. |
| Targeting | A target ASC is found, duplicate actor hits are deduplicated, missing ASC or rule refusal is observable. |
| Attribute state | Damage is a durable base write; current recomposes; hero remains independent. |
| Removal | Instant damage has no persistent active handle. |
| Cleanup | No pending abilities/tasks/effects after cleanup; do not assume base health is reset. |

If the first cast fails, check plugin enabled, Godot version, class import, fresh actor ASC readiness, grant validity, exact attribute names and target data. Do not patch the vendor addon or invent alternate APIs. Record the actual result/status and error output.

## Next steps

- [Code authoring and queued commands](guides/abilities/code-authoring-and-commands.md)
- [Core concepts](getting-started/core-concepts.md)
- [Costs and cooldowns](guides/abilities/costs-and-cooldowns.md)
- [Duration and periodic effects](guides/gameplay-effects/duration-and-periodic-effects.md)
- [Ability tasks and cancellation](guides/abilities/ability-tasks.md)
- [Targeting](guides/targeting.md)

## Current integration checkpoint (2026-12-14)

The documented quickstart is exercised by the main distribution acceptance lane at the frozen source, independent of OpenRPG. Inspect the actual activation receipt and target state, and use detached `read_attribute`/`read_ability` observations for retained readings. Keep the four file-labeled scripts intact when extracting this example. Do not copy repository verification tooling into a game addon.

See [verification status](verification-status.md) for scope and remaining acceptance work.
