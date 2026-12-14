# OpenRPG — GAS_Engine independent game consumer

![Godot Open RPG banner](media/Open-RPG.png)

This branch is a playable turn-based RPG based on [GDQuest's Godot Open RPG](https://github.com/gdquest-demos/godot-open-rpg), adapted to the native GAS_Engine gameplay runtime. It is an independent consumer and integration sandbox, not the framework's distribution branch.

**Godot 4.7.2 stable · GL Compatibility · GAS_Engine 4.0.0**

[Framework README](GAS_ENGINE_README.md) · [Manual](documentation/README.md) · [Agent skill](documentation/skills/gas-engine/SKILL.md) · [Full AI contract](llms.md) · [Consumer instructions](SANDBOX.md) · [GF-08 evidence](GF08-FORENSIC.md)

> [!IMPORTANT]
> **The game must adapt to GAS_Engine. GAS_Engine must never be modified to adapt to a game.**
>
> Treat `res://addons/GAS_Engine/` as read-only vendor code. All game-specific behavior, integrations, adapters, subclasses, scenes, resources and tests belong outside the addon and must use its supported public contracts and extension points. This rule applies equally to human developers and AI coding agents, including agents using MCP tools.
>
> Never patch, fork, shadow, bypass or rewrite the framework to make a game work. If a genuine framework defect or missing capability is found, report it for independent maintainer review; do not fix it inside the consuming project. An authorized whole-addon upgrade is a dependency replacement, not a game-specific modification. See the [mandatory integration contract](llms.md).

## Run the game

Clone this branch or [download its ZIP](https://github.com/Malinicity/Godot_GAS_Engine/archive/refs/heads/godot-open-rpg_GAS_Engine.zip), import `project.godot` with Godot 4.7.2 and run the main scene. For a Git checkout, use the independent verifier:

```powershell
$godot = 'C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe'
python tooling/gf08_verify.py --godot $godot
```

The verifier checks the exact vendor tree, clean theme import, project-owned registry regeneration, real startup and gameplay. See [SANDBOX.md](SANDBOX.md) for first-import details and the graphical editor probe.

## What is verified

[CI run 49363645930](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930) passed at game source `3a9fd2d`: 47 gameplay, 16 overlay and 34 Dialogic checks; both real battle arenas reached combat_finished (both defeats). The addon is identical to frozen main source `89d8295`. Two editor exit ObjectDB warnings remain; runtime probes reported no previous retained-resource errors. Manual play, victory coverage and representative sustained performance are still open. See [verification status](documentation/docs/verification-status.md) for scope.

## Design and ownership

The game owns turn orchestration, AI, presentation, maps, inventory and dialogue. GAS_Engine owns the gameplay runtime. Adapt the game to GAS_Engine, not the reverse. Do not modify the vendor addon, merge this orphan branch into main or overwrite game-specific registries with another project's declarations. The documentation snapshot is from main `f8d900817635d73f74049fe381928cf262ac52f5`; main's runtime tests and sample source are not installed in this game branch.

## Credits and licenses

The original educational RPG by GDQuest remains MIT licensed under [LICENSE](LICENSE); its contributors and asset notices are preserved in [CREDITS.md](CREDITS.md), including the [Tiny Town asset pack by Kenney](https://kenney.nl/assets/tiny-town). Original upstream history remains in [CHANGELOG.md](CHANGELOG.md). Visit [GDQuest](https://www.gdquest.com/) for the original educational project and courses.

GAS_Engine is separately governed by its [Community Use License](licenses/GAS_Engine/LICENSE), [commercial modification program](licenses/GAS_Engine/COMMERCIAL-LICENSE.md) and [third-party notices](licenses/GAS_Engine/THIRD_PARTY.md). The root MIT license does not relicense the addon. Dialogic and the game's assets retain their respective terms.
