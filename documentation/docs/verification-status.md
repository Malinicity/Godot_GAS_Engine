---
title: Verification status
description: Exact source and independent consumer evidence, acceptance scope and remaining work.
---

# Verification status — 2026-12-14

This is a scoped evidence index, not a universal production certification or a replacement for the [master forensic backlog](guides/runtime-forensic-backlog-2026-12-07.md).

## Immutable runtime and consumer baselines

| Evidence | Exact identity |
|---|---|
| Approved main source | `89d829527a036e6b4610966087f993c6e98172b6` |
| Addon Git tree (933 blobs) | `e66601a3dd13114a1e38df31a0b09a1f830f66b8` |
| Main CI #49 | [49245399652](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49245399652) |
| Independent game source | `3a9fd2d4236069252339eaaf4518d20447a3fe7d` |
| Game CI | [49363645930](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930) |
| Game logs | [artifact 16796635351](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930/artifacts/16796635351) |

Main runtime remains frozen for GF-08; documentation commits may advance the branch without changing its addon tree. Do not attribute an old receipt to a new checkout. Godot 4.7.2 official Windows build `ed1daf0bf` is the CI target.

## Main evidence

- Full Verifier: 114,844 GUT assertions; 0 failed, pending or orphans. GUT 313.12 s; total verifier 328.31 s. Lexical native-boundary roots 0/66, not a dynamic isolation proof.
- Multiplayer: real ENet scene-first and code-first scenarios, finite authority/peer convergence and soak. Distribution: strict standalone consumer, plugin lifecycle, documented examples and Windows exports. Quality audit: mandatory scoped cohorts pass.
- GF-01–04: effect membership/retirement, passive/task indexes, cue lifecycle and recomposition. GF-05–07: finite command/scheduler/wire profiles, sealed identities, terminal guards, detached observations and payload contracts.
- Final lexical inventory: 444 shipped scripts, 2,756 callable declarations versus 2,734 pre-GF, 22 additions and no removed/changed declarations relative to that baseline. Lexical counts are not a semantic guarantee for every callable.
- Controlled A/B receipt at preceding executable revision `e1f8d0d`: 6,732 samples, 33 workload/scale combinations, 102 samples per revision/combination. Pooled median changes range from −86.74% to +2.35%; passive reevaluation and empty wire regression medians reversed. High-load component/effect tail latency observations remain; no universal performance guarantee. Candidate teardown object deltas were zero in those finite measurements.

## Independent consumer (GF-08)

The [OpenRPG branch](https://github.com/Malinicity/Godot_GAS_Engine/tree/godot-open-rpg_GAS_Engine) is a separate game, never merged into main. It uses the exact approved addon and preserves game assets, source, registries and its own license. Host-only changes fixed the custom-theme clean import and the vendored Dialogic subsystem accessor allocations.

| Automated check | Result |
|---|---|
| Clean cache bootstrap / full theme import | PASS / PASS |
| Registry generation | PASS, 11 tags; 0 bindings/handlers |
| Real project startup | PASS |
| Gameplay contracts | 47/47 |
| Debug overlay | 16/16 |
| Actual Dialogic timelines | 34/34 |
| Combat arenas | 2/2 reached combat_finished; both defeats |
| Runtime errors / resources retained at exit | None reported in these probes |
| Editor exit | 2 ObjectDB instances reported on each import |

The 97 checks above exclude separate import/startup/registry and arena-completion checks. The arena isolation field was empty; isolated pools were exercised separately in the contract probe. No victory, complete manual playthrough, graphical editor probe, export of this game, or representative sustained gameplay performance is claimed.

## Remaining acceptance

GF-08 automated gate is green; manual interactive validation, representative performance and follow-up of the editor warnings remain. GF-09/S7 retains broader certification, including 23,840 historical test/test candidate pairs requiring adjudication. Arbitrary third-party callback behavior, live compatibility views, unlimited sessions and production-scale transport behavior are not certified. No S8 work is implied.

## Integration rule

The consumer adapts to the framework. Keep `addons/GAS_Engine/` byte-identical to the approved vendor source. Do not modify the framework to satisfy a game or bypass a public contract. Replace the complete addon on authorized upgrades; preserve and regenerate host registries, validate strict imports and exercise actual game outcomes. See [llms.md](../../llms.md) and [agent skill](../skills/gas-engine/SKILL.md).
