---
title: Configuration and Export
sidebar_position: 13
description: GAS_Engine's project settings, failure tag overrides, the cue manager autoload, and what to do when exporting a game.
---

# Configuration and Export

> **Integration contract:** Installation and export are consumer operations; preserve project-owned registries and do not copy repository-only tooling into a game. Include the complete runtime addon and resources referenced through its registries. Export-template availability and an actual exported run are needed for distribution acceptance. See [Master LLM skill / public API](../../../llms.md). Source declarations take precedence; see the [verification status](../verification-status.md) for exact-revision evidence.


GAS_Engine needs no configuration to run. Everything on this page is optional.

## Project settings

The plugin registers its settings under `gas_engine/` in **Project → Project Settings**.

| Setting | Default | Meaning |
|---|---|---|
| `gas_engine/editor/tag_property_editor/enable` | `true` | Whether exported properties get the tag picker. |
| `gas_engine/editor/tag_property_editor/match/on` | `gas_tag,gas_tags` | Comma-separated name fragments that give a property the picker. |
| `gas_engine/editor/tag_property_editor/match/type` | `Suffix` | Where the fragment must appear in the property name: `Prefix`, `Suffix` or `Anywhere`. |
| `gas_engine/resources/tags/generated_script` | `res://gas_engine/gameplay_tags.gd` | The project's tag registry. |
| `gas_engine/resources/cues/generated_script` | `res://gas_engine/gameplay_cues.gd` | The project's cue bindings. |
| `gas_engine/failure_tags/<n>` | *(not set)* | Replaces the tag reported for one activation refusal reason. |

To move a registry, move its file and point the setting at the new path, then restart the editor.

A project that used the addon's earlier setting names or registry resources has them read and folded in once; nothing needs to be done by hand.

### Failure tag overrides

Each activation refusal is reported with a tag - see [When an activation is refused](abilities/activation-and-input.md#when-an-activation-is-refused). To change one, add a setting whose last segment is the reason's number and whose value is the tag:

| `<n>` | Reason | Default tag |
|---|---|---|
| `1` | `ALREADY_ACTIVE` | `Ability.Failed.AlreadyActive` |
| `2` | `ON_COOLDOWN` | `Ability.Failed.Cooldown` |
| `3` | `BLOCKED_TAG` | `Ability.Failed.BlockedTags` |
| `4` | `MISSING_TAG` | `Ability.Failed.MissingTags` |
| `5` | `INSUFFICIENT_RESOURCES` | `Ability.Failed.Cost` |
| `6` | `INTERNAL_ERROR` | `Ability.Failed.Internal` |
| `7` | `PENDING_REMOVAL` | `Ability.Failed.PendingRemoval` |
| `8` | `BLOCKED_BY_ACTIVE_ABILITY` | `Ability.Failed.BlockedByAbility` |
| `9` | `BLOCKED_EXTERNALLY` | `Ability.Failed.BlockedExternally` |

For example, `gas_engine/failure_tags/5` set to `UI.Refusal.NotEnoughMana`.

## The cue manager autoload

Enabling the plugin registers the `GameplayCueManager` autoload, which loads the cue bindings and plays and pools every cue. Without it, gameplay works and no cue plays.

If your project already declares the same cue manager, the plugin leaves it in place without a warning. A conflicting path is left alone and warned about. Both resource paths and registered Godot UIDs are recognized; disabling the plugin removes the autoload only if the plugin added it and its enabled resource identity still matches.

## After updating the engine

Re-render the project registries so declarations a newer engine expects are present. See [Updating GAS_Engine](../getting-started/installation.md#updating-gas_engine).

## Exporting

With Godot's default export mode, **Export all resources in the project**, there is nothing to do.

With **Selected scenes and dependencies**, add this to the export preset's include filter:

```text
addons/GAS_Engine/*, gas_engine/*
```

and select every scene a cue plays, the same way you select any other scene your game loads at runtime. Also include any game-owned scripts and other resources reached only through GDScript (for example, code-first ability scripts). The S5 fixture explicitly includes its `consumer_*.gd` scripts; real projects should use their own paths. The acceptance runner verifies that an unrelated unselected scene remains absent from the selective package and present in the all-resources package.

The reason is Godot's exporter: it keeps files by following resource dependencies, and a `preload()` in a GDScript file is not reported as one. Under the selective mode nothing reached only through GDScript is exported - including the registries and the scripts the cue manager preloads. A build missing them logs `No cue registry found at …` at startup.

## Debug builds and release builds

| Feature | Debug build | Exported release build |
|---|---|---|
| `GasDebugOverlay`, `GasDebugCommands` | Available | Available - your game decides whether to include them. |
| `gas.ignore_costs`, `gas.ignore_cooldowns` | Work | Refused, and inert even if set. |
| `SUPPRESS_CUES`, `SUPPRESS_ABILITY_GRANTS` | Work | Work |
| Snapshots and trace events for the editor's Debugger tab | Sent while running from the editor | Never attached |
| Asset validator, inspector pickers and effect authoring | Editor only | Never loaded |

## S5 strict standalone acceptance

From the repository root on Windows, run:

```powershell
python test/integration/run_s5_acceptance.py
```

The independent runner tests the committed revision, not the developer's dirty working copy. It checks the original policy seal, builds an addon-only consumer with strict GDScript warnings enabled, loads the shipped scripts in an editor process, checks manual versus plugin-owned cue-manager lifecycle, runs a headless game, and exports then launches both Windows Desktop presets. The receipt records each required stage, code of exit and log. Both the executable and its PCK must exist and be nonempty. A missing export template, failed stage or missing runtime marker is a failure rather than a successful omission. Install the Windows export templates matching the exact Godot version before certification. The older distribution script remains an exploratory diagnostic; it is not sufficient evidence for S5/S7 acceptance.

## Current integration checkpoint (2026-12-14)

Main CI #49 passed the distribution lane, including the strict standalone consumer and Windows exports. OpenRPG is a separate game consumer, not an exported-game certification. Preserve game-specific export presets, registry bindings and UID files; a clean import with the actual theme and a launch of the exported build are distinct gates.

See [verification status](../verification-status.md) for scope and remaining acceptance work.
