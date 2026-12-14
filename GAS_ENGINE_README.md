# GAS_Engine (v4.0.0) — Gameplay Ability System for Godot 4

**A native, code-first Gameplay Ability System (GAS) for Godot 4.7.2, written in strictly typed GDScript.** Build reusable combat systems, character abilities, skills, spells, status effects, attributes, gameplay tags, cooldowns, targeting and multiplayer gameplay using a shared runtime instead of duplicating game rules across individual characters.

GAS_Engine is a standalone Godot addon designed around explicit gameplay contracts, hexagonal architecture and extensible runtime systems. It brings familiar Gameplay Ability System concepts to Godot without requiring Unreal Engine, C++, external runtime addons or a separate build step.

**Godot:** 4.7.2 · **Addon version:** 4.0.0 · **Language:** GDScript · **License:** Source-available, free use in personal and commercial games under the Community Use License.

[Installation](#installation) · [Quick start](#quick-start) · [AI integration master skill](llms.md) · [Features](#core-systems) · [Architecture](#runtime-architecture) · [Networking](#networking-and-replication) · [Documentation](#documentation) · [License](#license)

> [!IMPORTANT]
> **The game must adapt to GAS_Engine. GAS_Engine must never be modified to adapt to a game.**
>
> Treat `res://addons/GAS_Engine/` as read-only vendor code. All game-specific behavior, integrations, adapters, subclasses, scenes, resources and tests belong outside the addon and must use its supported public contracts and extension points. This rule applies equally to human developers and AI coding agents, including agents using MCP tools.
>
> Never patch, fork, shadow, bypass or rewrite the framework to make a game work. If a genuine framework defect or missing capability is found, report it for independent maintainer review; do not fix it inside the consuming project. An authorized whole-addon upgrade is a dependency replacement, not a game-specific modification. See the [mandatory integration contract](llms.md).

**Verified baseline (2026-12-14):** the frozen GF-01–07 runtime at `89d8295` passed all four CI lanes. An independent OpenRPG game then passed automated GF-08 consumer verification without changing the addon. These are scoped exact-revision results, not blanket production certification. See [verification status](documentation/docs/verification-status.md) and the [runtime backlog](documentation/docs/guides/runtime-forensic-backlog-2026-12-07.md).

## What is GAS_Engine for?

Use GAS_Engine as the gameplay foundation of a 2D or 3D game:

- Action RPGs, JRPGs, tactical and turn-based RPGs.
- Real-time combat, cooldown-driven skills and ability loadouts.
- Buffs, debuffs, damage over time, healing, shields and resource management.
- Character progression, equipment effects and passive abilities.
- Single-player games and networked games using server-authoritative gameplay, replication and supported prediction operations.

Your game owns its input, animation, movement, AI, world rules and presentation. GAS_Engine owns the gameplay mechanics exposed by its runtime contracts. The framework is not a complete RPG, character controller, inventory system or game engine.

## Core systems

| System | Implemented capabilities |
|---|---|
| **Ability System Component** | Entity-local composition, ability grants, stable handles, activation contexts, public runtime API and reusable reset/terminal teardown. |
| **Gameplay Abilities** | Direct GDScript grants and scene grants, activation policies, per-actor/per-execution instancing, passive and event-triggered activation, cancellation, input, loadouts and typed command receipts. |
| **Attributes** | Typed attribute sets, base and current values, additive and multiplicative contributions, overrides, evaluation channels, bounds, attribute captures and change notifications. |
| **Gameplay Effects** | Instant, duration, infinite and turn-based effects, periodic ticks, stacking, overflow, inhibition, immunity, conditional chains, ability grants and removal reasons. |
| **Magnitudes and Executions** | Scalable floats and curves, SetByCaller values, attribute-based magnitudes, snapshot and live captures, custom magnitude calculations and execution calculations. |
| **Costs and Cooldowns** | Attribute costs, proportional and custom costs, effect-backed costs, seconds- and turn-based cooldowns, explicit commit/refusal results. |
| **Gameplay Tags** | Hierarchical tags, reference counts, recursive ALL/ANY/NONE queries, activation requirements, blockers, cancellation rules and gameplay-state observation. |
| **Gameplay Events** | Typed event data, captured tag readings, task delivery, public notifications and ability triggers. |
| **Ability Tasks** | Reusable asynchronous operations for input, delays, targeting, events, attributes, tags, effects, animations and other gameplay conditions; lifecycle-owned task groups. |
| **Targeting** | Typed 2D/3D target data, raycasts, overlaps, filters, presets, providers, reticles and collider deduplication. |
| **Gameplay Cues** | One-shot, periodic and persistent cosmetic cues, typed parameters, handlers, pooling, hierarchy fallback and replication settings. |
| **Networking** | Transport abstraction, authority/client roles, binary codec, state snapshots and deltas, replication policies, validated target data and supported prediction/rollback. |
| **Debugging and validation** | Runtime overlay, console commands, editor debugger, gameplay-effect asset panel, Inspector helpers and asset validation. |

See the [manual](documentation/README.md) for individual subsystem contracts, examples and limitations.

## Requirements

| Requirement | Value |
|---|---|
| Godot Engine | 4.7.2 (the patch version targeted by this repository) |
| Language | GDScript |
| Core runtime dependencies | None beyond Godot |
| Build step | None |
| Contributor verification | Python, PowerShell 7, Godot and the vendored GUT suite |

Other engine versions are not certified by the current verification target. GUT is a development dependency, not a requirement for games using the addon.

## Installation

1. Obtain the repository from the **Code** menu on GitHub.
2. Copy the entire `addons/GAS_Engine/` directory into your Godot project's `addons/` directory.
3. Open **Project → Project Settings → Plugins** and enable **GAS_Engine**.

The plugin registers the cue-manager autoload when needed, creates missing project-owned GDScript registries under `res://gas_engine/`, and provides Inspector and debugging tools. Existing project registries are preserved.

For updates, replace the complete addon directory rather than merging old and new scripts. Keep your project-owned `res://gas_engine/` registries. For selective exports, include the addon and registry paths in the export preset and ensure runtime-loaded cue scenes are included.

See [Installation and updating](documentation/docs/getting-started/installation.md) and [Configuration and export](documentation/docs/guides/configuration-and-export.md).

## Quick start

GAS_Engine supports code-first authoring: define attributes, effects, abilities and activation contexts in GDScript. Resource assets and ability scenes remain available where useful; they are not required for a basic local script grant.

### 1. Define an attribute set

Create `res://hero_attributes.gd`:

```gdscript
class_name HeroAttributes extends AttributeSet

@export var health: AttributeData = AttributeData.new(100.0)


func _init() -> void:
	health = AttributeData.new(100.0)
```

The constructor gives each entity its own mutable attribute data instead of sharing an exported default.

### 2. Create a gameplay ability in code

Create `res://heal_ability.gd`:

```gdscript
extends GameplayAbility


func _activate_ability() -> bool:
	if not commit_ability().is_ok():
		return false

	var amount: GameplayScalableFloat = GameplayScalableFloat.new()
	amount.value = 10.0

	var magnitude: GameplayScalableMagnitude = GameplayScalableMagnitude.new()
	magnitude.value = amount

	var modifier: GameplayEffectModifier = GameplayEffectModifier.new()
	modifier.attribute_name = &"health"
	modifier.operation = GameplayEffectModifier.Operation.ADD
	modifier.magnitude = magnitude

	var effect: GameplayEffect = GameplayEffect.new()
	effect.policy = GameplayEffect.DurationPolicy.INSTANT
	effect.modifiers = [modifier]
	owner_asc.apply_gameplay_effect(effect, owner_asc)
	end_ability()
	return true
```

### 3. Attach an AbilitySystemComponent and grant the script

Attach the following to an entity node:

```gdscript
extends Node

const HealAbility = preload("res://heal_ability.gd")


func _ready() -> void:
	var asc: AbilitySystemComponent = AbilitySystemComponent.new()
	asc.name = "AbilitySystemComponent"
	asc.attribute_sets = [HeroAttributes.new()]
	add_child(asc)

	var handle: GameplayAbilityHandle = asc.give_ability_script(HealAbility)
	var result: GameplayAbilityActivationResult = asc.try_activate_ability_handle(handle)
	print(result.status)
```

For AI coding agents, [llms.md](llms.md) is the source-checked master integration skill: public contracts, examples, ownership rules, vendor read-only boundaries and anti-hallucination guidance.

The grant is identified by a typed handle rather than the lifetime of an ability node. A successful activation receipt means activation started; it does not guarantee that every later asynchronous operation succeeded. The example illustrates the API without claiming a newly executed test result.

For a complete damage-and-targeting walkthrough, see [Quickstart](documentation/docs/quickstart.md). For script grants, options and queued commands, see [Code authoring and commands](documentation/docs/guides/abilities/code-authoring-and-commands.md).

## Runtime architecture

The architecture follows hexagonal (ports and adapters) principles, with inward dependency direction, semantic typing and explicitly owned mutable state.

| Layer | Responsibility |
|---|---|
| `domain/` | Gameplay values, rules, identities, state and policies. |
| `application/` | Use cases, orchestration, registries and typed ports. |
| `adapters/godot/` | Godot-specific materialization, scene bindings, evaluation, publication and transport adapters. |
| `composition/` | Entity-local runtime construction, wiring, advancement, reset and retirement. |
| `components/` | Scene-facing facade and runtime coordinators. |

The remaining native authoring and runtime modules expose Godot-compatible contracts. Migration and dependency auditing are ongoing; the presence of these layers is not by itself proof of full architectural isolation.

### Ownership and lifecycle

`AbilitySystemComponent` is the scene-facing boundary. Focused collaborators own ability grants, activation lifecycle, tasks, attributes, effects, tags, events, scheduling and cues. Gameplay callers use typed commands, contexts, handles and results.

GameplayEffectSpec captures built-in authored modifier layouts, timing rules and selected component parameters for runtime use. Area-of-effect copies share captured definition data while keeping per-target runtime state separate. Custom behavior objects retain identity where required by extension contracts.

Effects use durable contributions for lasting modifiers instead of reversing arithmetic deltas. Admission and evaluation are designed to reject invalid operations before commitment. Full deep immutability, cross-callback transaction guarantees and complete network acceptance remain explicit hardening obligations.

Read the [architecture audit](documentation/docs/guides/hexagonal-architecture-audit.md) and [current forensic backlog](documentation/docs/guides/runtime-forensic-backlog-2026-12-07.md).

## Networking and replication

Networking is optional. A single-player game can use the same gameplay API without configuring a network runtime.

The network subsystem includes:

- Authority and client roles with separate execution, security and replication policies.
- A transport interface and an implementation using Godot's SceneMultiplayer packet API.
- A bounded binary codec, entity/definition registration and target-data validation.
- Full, mixed and minimal per-entity replication modes.
- Snapshots, deltas, sequencing, acknowledgements and supported prediction receipts.
- Prediction and reversal for supported costs, cooldowns, attribute changes, tags, cues and animation operations.

This is not a general-purpose multiplayer engine or rollback netcode for arbitrary game state. Periodic ticks, arbitrary custom executions and unsupported custom costs are not universally predicted. Both peers must agree on the relevant protocol and definitions. Interest management and interpolation are game responsibilities. Network hardening and broader multi-peer acceptance remain in progress.

See the [Networking guide](documentation/docs/guides/networking.md) and [two-process multiplayer tutorial](documentation/docs/tutorials/multiplayer-across-two-processes.md).

## Editor and runtime tools

The framework is usable through GDScript without visual authoring tools. Optional tools currently provided include the Gameplay Effect asset panel, tag/query/attribute Inspector helpers, GameplayAssetValidator, the runtime GasDebugOverlay, GasDebugCommands and the GAS_Engine tab in Godot's Debugger dock.

See [Editor tools](documentation/docs/getting-started/editor-tools.md) and [Debugging](documentation/docs/guides/debugging.md).

## Examples and integrations

- [Reference abilities](addons/GAS_Engine/reference/): damage, paid attacks, timed buffs, targeting, area attacks and cues.
- [Action sample](examples/action_sample/README.md): a playable 3D example with a loadout, targets, cues and an overlay.
- [Turn-based RPG integration guide](documentation/docs/tutorials/integrate-gas-into-a-turn-based-rpg.md): integration patterns for RPG combat.
- [Dialogic](documentation/docs/guides/integrations/dialogic.md), [GLoot](documentation/docs/guides/integrations/gloot.md) and [QuestSystem](documentation/docs/guides/integrations/quest-system.md): optional bridges, not runtime dependencies.

The separate integration branch is a historical integration reference, not the current main-branch verification baseline.

## Documentation

| Topic | Guide |
|---|---|
| Getting started | [Manual](documentation/README.md), [Quickstart](documentation/docs/quickstart.md), [Core concepts](documentation/docs/getting-started/core-concepts.md) |
| Ability system | [AbilitySystemComponent](documentation/docs/guides/ability-system-component.md), [Abilities](documentation/docs/guides/abilities/index.md) |
| Gameplay math | [Attributes](documentation/docs/guides/attributes.md), [Effects](documentation/docs/guides/gameplay-effects/index.md), [Magnitudes](documentation/docs/guides/gameplay-effects/modifiers-and-magnitudes.md), [Stacking](documentation/docs/guides/gameplay-effects/stacking.md) |
| Gameplay flow | [Tags](documentation/docs/guides/gameplay-tags.md), [Events](documentation/docs/guides/gameplay-events.md), [Tasks](documentation/docs/guides/abilities/ability-tasks.md) |
| World interaction | [Targeting](documentation/docs/guides/targeting.md), [Cues](documentation/docs/guides/gameplay-cues.md) |
| Quality and support | [Common pitfalls](documentation/docs/guides/common-pitfalls.md), [Testing your gameplay](documentation/docs/tutorials/testing-your-gameplay.md), [Runtime verification backlog](documentation/docs/guides/runtime-forensic-backlog-2026-12-07.md) |

## Repository layout

| Path | Purpose |
|---|---|
| `addons/GAS_Engine/` | The distributable addon. |
| `addons/gut/` | Vendored test dependency. |
| `gas_engine/` | Repository-owned gameplay tag and cue registries. |
| `documentation/` | Guides, tutorials and architecture/verification records. |
| `examples/` | Example projects and integration samples. |
| `test/` | Unit, integration, parity and performance test suites and fixtures. |
| `tooling/` | Local verification and quality gates. |
| `artifacts/` | Historical verification and parity evidence. |

## Verification and project status

> This is the framework README mirrored from main's documentation revision. The maintainer verifier, example sources and GUT suite described below belong to main; for this game use [SANDBOX.md](SANDBOX.md) and `tooling/gf08_verify.py`. The root game license is separate from the framework license.

The main branch is the active development and verification baseline. Run the existing local checks from a clean checkout with Godot installed and the editor closed:

```powershell
python tooling/local_verify.py
python tooling/gates/tests/hexagonal_dependency_report.py
```

The local driver checks import and GUT results and invokes the sealed quality gates, including policy, project invariants, script UID pairing, product identity, parity receipts, size, duplication and working-tree checks. The dependency report is lexical evidence, not a proof of dynamic runtime isolation. Verification receipts are checkout/content-specific; a prior pass is not evidence for a later source revision.

Local verification remains available without hosted CI. The repository also runs four independent Windows/Godot 4.7.2 lanes in GitHub Actions. [Main CI #49](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49245399652) passed Full Verifier, Multiplayer, Distribution and Quality Audit at `89d8295`: 114,844 GUT assertions, zero failed/pending/orphans, and lexical native-boundary reachability 0/66. [OpenRPG CI](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930) passed 97 explicit contract/overlay/Dialogic checks plus both battle completions using an identical addon tree. Both battles ended in defeat; interactive acceptance, victory coverage, representative performance and GF-09/S7 remain open. See the [current status](documentation/docs/verification-status.md).

## Independent playable consumer

[OpenRPG integration branch](https://github.com/Malinicity/Godot_GAS_Engine/tree/godot-open-rpg_GAS_Engine) is a separate GDQuest-based game with game-owned combat, scene grants, actual Dialogic timelines and real turn orchestration. It has its own CI and license notices. The rule is that the game adapts to GAS_Engine, never the reverse. Replace the vendor directory as a complete tree and regenerate game-owned registries; do not merge the two branches. See the [turn-based RPG tutorial](documentation/docs/tutorials/integrate-gas-into-a-turn-based-rpg.md) and [agent skill](documentation/skills/gas-engine/SKILL.md).

## Support

GAS_Engine is maintained by **MaliciaInc**. Use this repository's **Issues** tab for reproducible bug reports and feature requests. Include the Godot version, commit SHA, reproduction steps and relevant logs.

If GAS_Engine is useful to your Godot project, starring the repository helps other developers discover it.

## License

GAS_Engine uses a **source-available dual licensing model**.

### Community Use License: free

The root [`LICENSE`](licenses/GAS_Engine/LICENSE) contains the **GAS_Engine Community Use License 1.0**.

It allows you to use the **unmodified** GAS_Engine framework free of charge in:

- personal games;
- hobby projects;
- prototypes and demos;
- educational projects;
- free games;
- open-source games;
- proprietary games;
- commercial games.

You may sell and commercially distribute a game that uses unmodified GAS_Engine. You do **not** owe a royalty, revenue share, per-seat fee, or per-game fee merely because your game makes money.

Your game's own source code does not have to become open source simply because it uses GAS_Engine.

### What you may build on it

GAS_Engine is designed to be extended **around its public APIs**, not by editing framework internals for every game-specific mechanic.

Under the free Community Use License, you may build game-specific systems using techniques such as:

- composition;
- subclasses;
- resources and authored data;
- custom magnitude calculations;
- typed context payloads;
- adapters and integration scripts;
- project-side ability/effect definitions;
- public runtime APIs and signals.

These forms of normal game development do not become paid merely because the resulting game is commercial.

### Commercial Modification License: paid

A separate paid license is required if you want to exercise rights reserved by the Community Use License, including:

- modifying GAS_Engine source files;
- distributing a modified version of GAS_Engine;
- maintaining an authorized modified framework branch under commercial terms;
- creating or distributing a derivative framework based on copyrightable GAS_Engine code;
- redistributing GAS_Engine as a standalone development product beyond the Community Use Grant.

See [`COMMERCIAL-LICENSE.md`](licenses/GAS_Engine/COMMERCIAL-LICENSE.md) for the commercial licensing model.

**Commercial game does not mean commercial modification.**

A studio can sell a game built with unmodified GAS_Engine under the free Community Use License. The paid license applies when the studio wants to modify or derive from **GAS_Engine itself**.

### Source-available, not OSI open source

GAS_Engine source is publicly readable, but the Community Use License reserves modification and derivative-framework rights. For that reason, the project should be described as **source-available**, not as OSI-approved open source.

### Third-party material

Third-party software, where present, retains its own applicable license terms. Those notices are documented separately in `THIRD_PARTY.md` and do not relicense GAS_Engine itself.

## Copyright

Copyright © 2026 MaliciaInc.

GAS_Engine and its original source code are distributed under the terms in [`LICENSE`](licenses/GAS_Engine/LICENSE). Modification and derivative-development rights beyond that grant require a separate written commercial agreement as described in [`COMMERCIAL-LICENSE.md`](licenses/GAS_Engine/COMMERCIAL-LICENSE.md).
