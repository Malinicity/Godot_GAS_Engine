---
name: gas-engine
description: Integrate the Godot 4.7.2 GAS_Engine 4.0.0 addon into a consuming game with typed public APIs, exact vendor identity, lifecycle ownership, explicit receipts and real verification. Use when writing or reviewing gameplay abilities, effects, attributes, tags, targeting, cues, tasks, integrations or networking.
---

# GAS_Engine integration skill

Read the repository root [llms.md](../../../llms.md) before generating code. The source declarations at the installed revision are authoritative. [Verification status](../../docs/verification-status.md) identifies the exact tested source, not a promise that another checkout passes.

## Non-negotiable boundary

The game adapts to GAS_Engine; the framework never adapts to a consuming game. Treat the vendor addon as read-only. Game code, tests, assets, UI, adapters and extension subclasses live outside it; generated tag/cue registries belong to the game. Only a separately authorized whole-addon deployment may replace the vendor directory. Do not merge a consumer branch into main or patch the runtime.

## Workflow

1. Inspect the installed plugin.cfg, exact source/tree and Godot version. Discover actual MCP/editor tools and their schemas if connected; do not invent tool names or claim execution without a receipt.
2. Read the public declaration, inherited implementation and relevant tests. Use the ASC facade, typed grant/activation/application results, and verified extension points. Do not translate Unreal APIs by spelling.
3. Choose owner, target, grant identity, activation scope, payment, clock, presentation and teardown responsibilities. Separate successful admission from payment, effect application and terminal success.
4. Prefer detached `read_attribute`, `read_ability` and `read_active_effect` for retained inspection. Never mutate a live compatibility row. Keep callbacks pure where required; custom copy hooks must provide distinct semantically independent payloads.
5. Capture activation scope before raw awaits; task completion bool and scope completion bool are distinct from ability completion. Reject retired work. Use one ASC per entity; reusable cleanup and terminal dispose are different.
6. Test strict import, actual success/refusal, cancellation, two independent entities, teardown and repeated calls. For networking, test real peers and authority/reconciliation. Check logs, exit status and explicit results. An old receipt is never a new test result.

## Reference paths

- [Quickstart](../../docs/quickstart.md), [ASC](../../docs/guides/ability-system-component.md), [abilities](../../docs/guides/abilities/index.md), [effects](../../docs/guides/gameplay-effects/index.md).
- [Testing](../../docs/tutorials/testing-your-gameplay.md), [RPG consumer](../../docs/tutorials/integrate-gas-into-a-turn-based-rpg.md), [networking](../../docs/guides/networking.md).
- Main maintainer verifier: `python tooling/local_verify.py`. OpenRPG consumer verifier (in its own branch): `python tooling/gf08_verify.py --godot <Godot executable>`. A normal game need not contain either repository's verification tools.

This is portable agent guidance; it does not install an MCP server or grant any tool capability. Follow the actual available tool contract and report blockers.
