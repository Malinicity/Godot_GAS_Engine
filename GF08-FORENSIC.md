# GF-08 — OpenRPG independent consumer redeploy

Status: deployment candidate; CI and interactive user acceptance not asserted until actually executed.

## Immutable inputs

- Frozen main: `89d829527a036e6b4610966087f993c6e98172b6`, CI #49 four lanes green.
- Previous independent consumer: `b3bc15888bbfddb1da597ccdb72d8c3551542075` (orphan branch; historical sandbox describes addon source 81634bc).
- New addon exact Git tree: `e66601a3dd13114a1e38df31a0b09a1f830f66b8` (933 tracked blobs).
- Old addon Git tree: `f74c17d76a46479c1a9058f3be20ef4dec2da47c` (847 tracked blobs).
- Comparison: 310 new paths, 224 removed paths, 120 changed same-path blobs, 413 unchanged same-path blobs. Includes 150 retired Composer paths in old addon. This is a complete directory replacement, not a merge or patch.
- Preserve the base game's MIT license, credits, assets, combat, overworld, source, media, Dialogic and project-owned tag/cue registries/UIDs. Preserve the engine license separately under licenses/GAS_Engine.
- The old branch had no CI workflow. Add a separate branch-only Windows workflow. Pin engine download to the SHA256 used by frozen main.

## Consumer seams and dispositions

The game's Battler grants scene abilities and uses the compatibility grant/spec/activation surfaces; combat advances turns, pays costs through commit_ability, applies effects through target data, and uses ability-owned delay tasks. Existing runtime contract, overlay and real Dialogic probes remain active. The existing game editor plugin remains enabled and available for interactive checks. No game balance, animation, dialogue, input, art or source change is proposed by this initial deployment.

Archived the historical Composer-only probes verbatim under test/retired-composer with .gdignore: their subsystem was removed on main and is not part of GF-08. The old branch and all historical results remain in Git. The battle probe previously quit 0 even if an arena stalled or no action was legal; it now requires two actual combat_finished signals and rejects a recorded shared pool. The old nine-round observation cap is changed to a bounded thirty-round cap to allow genuine combat completion, not substitute for it. The gate fails on parse/runtime errors, nonzero exit, missing success markers or process timeout.

The registries already contain the newer declarations REDIRECTS, RESTRICTED, COMMENTS, HANDLERS and OVERRIDE_PARENT. Run the deployed generators against the host's own values, require semantic round-trip and no tracked registry change. Never copy main's project registry.

## Evidence and limitations

Automated acceptance: exact addon identity, frozen game content tree identities, Godot version, editor import, registry regeneration, real project startup, contract probe, debug overlay probe, real Dialogic probe and both real arenas. Preserve per-process logs and provenance in the CI artifact. The existing graphical editor probe and an interactive playthrough remain separate manual acceptance tasks; no claim of full gameplay, long-session stability, multiplayer in this host or latency-tail closure. GF-08 performance observations must be recorded in representative sustained gameplay before GF-09/S7. No fix in main or in the copied addon is authorized; record engine defects in FINDINGS.md and keep main frozen.

## Local verification

`python tooling/gf08_verify.py --godot "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Godot Engine\\godot.windows.opt.tools.64.exe"`

Then open the project in Godot 4.7.2 and play it. The old manual editor probe remains available. CI green is necessary but does not certify manual GF-08.
