# GAS_Engine Sandbox — godot-open-rpg

This branch is an independent, playable consumer of GAS_Engine, based on [GDQuest's godot-open-rpg](https://github.com/gdquest-demos/godot-open-rpg) (upstream `19bd328`). It is not the distributed addon.

## Current deployment

- Frozen source: `89d829527a036e6b4610966087f993c6e98172b6` (main).
- Exact deployed addon tree: `e66601a3dd13114a1e38df31a0b09a1f830f66b8`.
- Godot 4.7.2 stable, GL Compatibility.
- Independent consumer status: see [GF08-FORENSIC.md](GF08-FORENSIC.md) and the branch's Actions receipts.

## Branch boundaries and defects

This is an orphan branch with its own game source and assets. Never merge it into main. Main runtime and its deployed addon are frozen for GF-08; maintainer-authorized documentation commits do not modify the runtime. Reproduce and record engine defects in [FINDINGS.md](FINDINGS.md); fix host integration defects here without changing the copied engine. Any future engine repair requires explicit authorization.

A redeploy replaces the entire addon tree with the exact approved source tree and re-renders this game's own `gas_engine/` registries using the deployed generators. Preserve registry semantics, project-owned UIDs and all host content. Do not copy main's project registries.

## Verification

```powershell
$godot = 'C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe'
python tooling/gf08_verify.py --godot $godot
```

The verifier checks immutable addon and host tree identities, pinned Godot version, clean cache bootstrap and strict import with the real project theme, registry round-trip, startup, the following headless probes and their explicit success markers:

| Probe | Contract |
|---|---|
| `gas_contract_probe.tscn` | Damage, healing, costs, turn cooldowns, stacking, isolation, bounds and cancellation through real battlers. |
| `gas_overlay_probe.tscn` | Runtime overlay, game theme, pages, refresh, pause and watched entity teardown. |
| `dialogic_bridge_probe.tscn` | Real Dialogic timelines, tag mutations, events, rejection, channels and teardown. |
| `gas_probe.tscn` | Both actual battle arenas must reach combat_finished, not merely exit. |

Use `& $godot --editor --path . -- --gas-editor-probe` for the existing graphical editor probe (effect panel and debugger). Interactive game acceptance remains separate. Do not infer universal memory or performance certification from finite tests.

## First import

Godot needs to import the custom theme's font dependency before loading the theme at startup. On a clean cache the verifier temporarily unsets only the custom theme setting, imports assets, restores the original project settings and imports again strictly. Dialogic may rewrite its directory settings during import; the verifier restores the checked-in project configuration rather than accepting those rewrites.

## Licensing

The base game's MIT license and credits are preserved at the root. Dialogic and assets retain their own notices. GAS_Engine's Community Use License and accompanying notices are under `licenses/GAS_Engine/`. Main and this branch remain independent.

The host's vendored Dialogic has a narrowly scoped lifetime correction in its generated subsystem accessors and their editor generator. Only those two Dialogic files are permitted to differ within the vendored Dialogic tree from the original host; the GAS addon is immutable. See FINDINGS.md for evidence. Runtime probes execute independently and aggregate all failures without relaxing error detection.

## GF-08 automated acceptance — 2026-12-14

Run [49363645930](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930) on game source `3a9fd2d4236069252339eaaf4518d20447a3fe7d` passed the full independent gate with the frozen addon tree `e66601a3dd13114a1e38df31a0b09a1f830f66b8`. Clean-cache import and strict full-theme import passed; registry round-trip preserved 11 tags and zero cue bindings/handlers; real startup passed; 47/47 gameplay, 16/16 overlay, 34/34 real Dialogic checks; 2/2 actual battle completions, both defeats. No runtime resource-retention errors were reported after the Dialogic correction; each editor import still reported two ObjectDB instances. The arena isolation field was empty; independent pools were covered by the separate contract probe. No interactive playthrough, graphical editor probe, victory coverage or sustained representative performance certification is claimed. Artifact [16796635351](https://github.com/Malinicity/Godot_GAS_Engine/actions/runs/49363645930/artifacts/16796635351) preserves the receipt. GF-08 automated gate is verified, remaining manual/performance acceptance is open. No engine patch is authorized.

Documentation synchronized from main commit `f8d900817635d73f74049fe381928cf262ac52f5`; the runtime remains byte-identical to the frozen source `89d8295`. This documentation-only consumer revision requires its own CI; the above result is evidence for the exact tested game source, not an unexecuted checkout. See [verification status](documentation/docs/verification-status.md) and [agent contract](llms.md).

The historical combat rebuild note at `src/combat/REBUILD.md` and upstream `CREDITS.md` are preserved as provenance and protected host tree content. The current consumer instructions above and mirrored manual supersede their historical status.
