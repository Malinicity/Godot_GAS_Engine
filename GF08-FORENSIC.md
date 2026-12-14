# GF-08 — OpenRPG independent consumer redeploy

Status: exact-source deployment and automated GF-08 gate passed. Interactive acceptance and representative sustained gameplay measurements remain open.

## Immutable inputs

- Frozen main: `89d829527a036e6b4610966087f993c6e98172b6`, CI #49 four lanes green.
- Previous independent consumer: `b3bc15888bbfddb1da597ccdb72d8c3551542075` (orphan branch; historical sandbox describes addon source 81634bc).
- New addon exact Git tree: `e66601a3dd13114a1e38df31a0b09a1f830f66b8` (933 tracked blobs).
- Old addon Git tree: `f74c17d76a46479c1a9058f3be20ef4dec2da47c` (847 tracked blobs).
- Comparison: 310 new paths, 224 removed paths, 120 changed same-path blobs, 413 unchanged same-path blobs. This is a complete directory replacement, not a merge or patch.
- Preserve the base game's MIT license, credits, assets, combat, overworld, source, media and project-owned tag/cue registries/UIDs. Two explicitly reviewed Dialogic host lifetime files changed; the rest of Dialogic is preserved. Preserve the engine license separately under licenses/GAS_Engine.
- The old branch had no CI workflow. Add a separate branch-only Windows workflow. Pin engine download to the SHA256 used by frozen main.

## Consumer seams and dispositions

The game's Battler grants scene abilities and uses the compatibility grant/spec/activation surfaces; combat advances turns, pays costs through commit_ability, applies effects through target data, and uses ability-owned delay tasks. Existing runtime contract, overlay and real Dialogic probes remain active. The existing game editor plugin remains enabled and available for interactive checks. No game balance, animation, dialogue, input, art or source change is proposed by this initial deployment.

The battle probe previously quit 0 even if an arena stalled or no action was legal; it now requires two actual combat_finished signals and rejects a recorded shared pool. The old nine-round observation cap is changed to a bounded thirty-round cap to allow genuine combat completion, not substitute for it. The gate fails on parse/runtime errors, nonzero exit, missing success markers or process timeout.

The registries already contain the newer declarations REDIRECTS, RESTRICTED, COMMENTS, HANDLERS and OVERRIDE_PARENT. Run the deployed generators against the host's own values, require semantic round-trip and no tracked registry change. Never copy main's project registry.

## Evidence and limitations

Automated acceptance: exact addon identity, frozen game content tree identities, Godot version, clean-cache bootstrap, strict editor import with the original custom theme, registry regeneration, real project startup, contract probe, debug overlay probe, real Dialogic probe and both real arenas. Preserve per-process logs and provenance in the CI artifact. The existing graphical editor probe and an interactive playthrough remain separate manual acceptance tasks; no claim of full gameplay, long-session stability, multiplayer in this host or latency-tail closure. GF-08 performance observations must be recorded in representative sustained gameplay before GF-09/S7. No fix in main or in the copied addon is authorized; record engine defects in FINDINGS.md and keep main frozen.

## Local verification

`python tooling/gf08_verify.py --godot "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Godot Engine\\godot.windows.opt.tools.64.exe"`

Then open the project in Godot 4.7.2 and play it. The old manual editor probe remains available. CI green is necessary but does not certify manual GF-08.

## First CI observation and host correction

Run 49361009172 failed during fresh import, before gameplay probes. The custom project theme attempted to resolve an unimported Kenney Pixel font. The host verifier now temporarily removes only the theme setting during cache bootstrap and restores the exact original project file in a finally block. Both bootstrap and full-theme import remain strict. No addon or game assets changed. Historical candidate note; subsequent exact-source CI passed both import stages. The editor reported two ObjectDB instances on exit in the failed run; record rather than infer runtime behavior from that observation.

## GF08-SBX-002 — host Dialogic accessor allocation and shutdown

CI run [49361923123](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49361923123) passed both import stages and the registry round-trip (11 tags, zero bindings and handlers), but the strict gate rejected process shutdown: 61 ObjectDB instances and 26 resources remained in use. The remaining gameplay stages were not executed in that run. Static inspection of the game's vendored Dialogic identifies 19 generated Node-valued property initializers calling .new() even though the getters return the distinct tree-owned nodes installed by _collect_subsystems(). Those initializer instances are not parented or freed. The candidate replaces the allocations with typed, nonallocating accessors and updates the editor generator to emit exactly the same form. This addresses a concrete host-side ownership defect, not a proven explanation of every reported instance. Only the two Dialogic source files are approved to differ; the GAS tree and original game assets and game code remain byte-identical. Keep all error checks. Collect every independent runtime probe with verbose diagnostics so any residual leaks or API incompatibilities are exposed in one run. Subsequent exact-source CI passed all runtime probes.

## GF-08 automated acceptance — 2026-12-14

Run [49363645930](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930) on game source `3a9fd2d4236069252339eaaf4518d20447a3fe7d` passed the full independent gate with the frozen addon tree `e66601a3dd13114a1e38df31a0b09a1f830f66b8`. Clean-cache import and strict full-theme import passed; registry round-trip preserved 11 tags and zero cue bindings/handlers; real startup passed; 47/47 gameplay, 16/16 overlay, 34/34 real Dialogic checks; 2/2 actual battle completions, both defeats. No runtime resource-retention errors were reported after the Dialogic correction; each editor import still reported two ObjectDB instances. The arena isolation field was empty; independent pools were covered by the separate contract probe. No interactive playthrough, graphical editor probe, victory coverage or sustained representative performance certification is claimed. Artifact [16796635351](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930/artifacts/16796635351) preserves the receipt. GF-08 automated gate is verified, remaining manual/performance acceptance is open. No engine patch is authorized.

Documentation synchronized from main commit `f8d900817635d73f74049fe381928cf262ac52f5`; the runtime remains byte-identical to the frozen source `89d8295`. This documentation-only consumer revision requires its own CI; the above result is evidence for the exact tested game source, not an unexecuted checkout. See [verification status](documentation/docs/verification-status.md) and [agent contract](llms.md).
