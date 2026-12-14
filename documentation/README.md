# GAS_Engine Documentation

> **Integration contract:** Start with the [master integration skill](../llms.md) for exact public signatures and vendor boundaries, then the code-first [Quickstart](docs/quickstart.md). The [public API audit](docs/guides/public-api-forensic-audit-2026-12-07.md) and [master runtime backlog](docs/guides/runtime-forensic-backlog-2026-12-07.md) distinguish historical verification from current acceptance. All consumer examples belong outside the vendor addon. See [Master LLM skill / public API](../llms.md). Source declarations take precedence; use [verification status](docs/verification-status.md) for exact receipts and [the agent skill](skills/gas-engine/SKILL.md) for integration workflow.


The user documentation for **GAS_Engine**, a native, code-first Gameplay Ability System for **Godot 4.7.2**. It covers the runtime API and how to build a game on top of it.

| Section | What it is for |
|---|---|
| [Quickstart](docs/quickstart.md) | A damaging ability, cast on a character and visible in the runtime overlay, in about ten minutes. |
| [Getting Started](docs/getting-started/) | Installation, the core concepts, the project layout and the editor tools. |
| [Guides](docs/guides/) | One page per subsystem: implemented contracts, how to use them, and what to avoid. |
| [Tutorials](docs/tutorials/) | End-to-end walkthroughs, including GAS_Engine wired into a complete turn-based RPG. |

## Reading paths

| If you want to… | Read, in order |
|---|---|
| Learn GAS_Engine from scratch | [Quickstart](docs/quickstart.md) → [Core concepts](docs/getting-started/core-concepts.md) → [Attributes](docs/guides/attributes.md) → [Gameplay effects](docs/guides/gameplay-effects/index.md) → [Abilities](docs/guides/abilities/index.md) |
| Put GAS_Engine into an existing game | [Core concepts](docs/getting-started/core-concepts.md) → [Integrate GAS_Engine into a turn-based RPG](docs/tutorials/integrate-gas-into-a-turn-based-rpg.md) → [Common pitfalls](docs/guides/common-pitfalls.md) |
| Ship a multiplayer game | [Networking](docs/guides/networking.md) → [Multiplayer across two processes](docs/tutorials/multiplayer-across-two-processes.md) |

## Every page

```text
docs/
├── quickstart.md
├── verification-status.md
├── getting-started/
│   ├── installation.md
│   ├── core-concepts.md
│   ├── project-layout.md
│   └── editor-tools.md
├── guides/
│   ├── ability-system-component.md
│   ├── attributes.md
│   ├── gameplay-effects/
│   │   ├── index.md
│   │   ├── modifiers-and-magnitudes.md
│   │   ├── duration-and-periodic-effects.md
│   │   ├── stacking.md
│   │   ├── components.md
│   │   └── executions-and-context.md
│   ├── abilities/
│   │   ├── index.md
│   │   ├── activation-and-input.md
│   │   ├── costs-and-cooldowns.md
│   │   ├── tag-rules.md
│   │   ├── granting-and-loadouts.md
│   │   ├── ability-tasks.md
│   │   ├── code-authoring-and-commands.md
│   │   └── p1-runtime-contracts.md
│   ├── gameplay-tags.md
│   ├── gameplay-events.md
│   ├── gameplay-cues.md
│   ├── targeting.md
│   ├── debugging.md
│   ├── networking.md
│   ├── integrations/
│   │   ├── dialogic.md
│   │   ├── gloot.md
│   │   └── quest-system.md
│   ├── configuration-and-export.md
│   └── common-pitfalls.md
└── tutorials/
    ├── integrate-gas-into-a-turn-based-rpg.md
    ├── action-sample-walkthrough.md
    ├── custom-damage-execution.md
    ├── multiplayer-across-two-processes.md
    └── testing-your-gameplay.md
```

## Conventions

- **Code is strictly typed GDScript.** GAS_Engine promotes GDScript warnings to errors, so the samples declare every type and never use `:=`.
- **Names are exact.** Check the installed declarations and inherited facades before authoring. A documented example is not a substitute for a strict import and runtime result.
- **Format.** The pages are Docusaurus-flavoured Markdown: front matter, `_category_.json` files for the sidebar, and `:::tip` / `:::warning` admonitions. They also read as plain Markdown on GitHub, and cross-links are relative.

## Evidence and maintenance

[Verification status](docs/verification-status.md) is the current source/consumer checkpoint; the historical forensic audit files and master backlog retain their original findings and receipts. The [agent skill](skills/gas-engine/SKILL.md) complements the full [llms.md](../llms.md) contract. OpenRPG is an independent consumer, not an alternate source of GAS runtime code.
