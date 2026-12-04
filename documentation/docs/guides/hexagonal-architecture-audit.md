# GAP-01 + GAP-02: dependency and entity composition review

Baseline: `81c6cba654e80cf7bdf3f9eb4dc5d398b3c312c6`, verified locally (148 scripts, 1,695 tests, 38,338 assertions, zero orphans and unhandled diagnostics; 203 gate self-tests). Scope: full addon inventory (699 files, 327 GDScript files) and targeted source review of entity wiring, attributes, tags, ability/effect lifecycle, events, scheduling, command ingress and network registry. This is not a complete transitive dependency audit.

| Finding | Evidence at baseline | Disposition |
| --- | --- | --- |
| HEX-001 composition inside ASC | ASC constructs runtimes and wires collaborators in _wire_runtimes | Extracted composition root |
| HEX-002 inverse dependencies | AbilityRuntime, GameplayEffectRuntime and event runtime hold ASC references | Open; staged migration |
| HEX-003 cycles | Ability/effect collaborators store back-references and depend on explicit disposal | Central lifecycle established; cycles remain |
| HEX-004 domain I/O | GameplayTagRuntime resolves redirects through generated-file reader | Canonical tag count state separated |
| HEX-005 command execution | Queue _execute directly addresses ASC | Typed output port and Godot target; compatibility flush remains |
| HEX-006 lifecycle in facade | _ready, _process, cleanup and dispose own wiring and teardown | Moved to composition root |
| HEX-007 non-value contracts | Activation result retains running instance | Open, preserve compatibility |
| HEX-008 network ownership | ASC disposal clears pointer without forgetting registry entry | Route disposal through network detach |
| HEX-009 mixed directories | Existing feature folders mix domain, application and adapters | Introduced physical layer folders; remaining paths preserved |
| HEX-010 publication order | Direct signal emission inside effect and ability collaborators | Open; preserve existing synchronous ordering until transaction boundary migration |

## Physical boundaries established

- domain/tags: canonical tag hierarchy and reference-counted state; no node, settings, I/O, diagnostics or outward imports.
- application/ports: semantic command execution contract.
- adapters/godot: scene-facing implementation of command execution.
- composition: per-entity runtime construction, wiring, frame order, reusable reset, terminal disposal.
- components: legacy public facade and compatibility surfaces; scenes keep their existing ASC script path.

The composition owns stable runtime instances. The ASC exposes views and delegates lifecycle. The normal frame path reuses a bound port adapter, while the public flush(ASC) entry remains compatible. Execution is synchronous: request -> FIFO -> typed port -> Godot target -> existing use case -> receipt. Canonical tag state does not resolve project redirects; its caller resolves names first.

## Remaining work and acceptance

This is one cohesive first implementation of the combined gap, not closure. The legacy queue still owns compatibility ingress, the activation result still contains a Node, and application coordinators still hold concrete ASC references. No blanket relocation of resources or scenes, no claim of a clean dependency graph yet. Continue extracting typed application use cases and ports for events, attributes, effects, ability lifetime, targeting, clock and network. Establish dependency rules with independently tested enforcement before declaring the gap closed. Retain existing scene/resource and class contracts; preserve UID when relocating scripts. Existing editor remains untouched except the preload of the relocated internal tag-family helper.

New tests: pure tag state, fake command port, per-entity identity and teardown, disposal requested from a reset callback, network registry identity reuse. Run local verification on the resulting SHA; no execution evidence exists for it yet. No Graph Core or new UI.
