# GAP-01 + GAP-02: dependency and entity composition review

Baseline: `81c6cba654e80cf7bdf3f9eb4dc5d398b3c312c6`, verified locally (148 scripts, 1,695 tests, 38,338 assertions, zero orphans and unhandled diagnostics; 203 gate self-tests). Scope: full addon inventory (699 files, 327 GDScript files) and targeted source review of entity wiring, attributes, tags, ability/effect lifecycle, events, scheduling, command ingress and network registry. This is not a complete transitive dependency audit.

| Finding | Evidence at baseline | Disposition |
| --- | --- | --- |
| HEX-001 composition inside ASC | ASC constructs runtimes and wires collaborators in _wire_runtimes | Extracted composition root |
| HEX-002 inverse dependencies | AbilityRuntime, GameplayEffectRuntime and event runtime hold ASC references | Network command/activation and built-in component capabilities inverted; scalar registration ledger extracted; whole-addon graph audit added; full acceptance and native compatibility seams remain |
| HEX-003 cycles | Ability/effect collaborators store back-references and depend on explicit disposal | Closed for twelve identified direct collaborator reverse edges; full local verifier PASS on 345f6e52 |
| HEX-004 domain I/O | GameplayTagRuntime resolves redirects through generated-file reader | Canonical tag count state separated |
| HEX-005 command execution | Queue _execute directly addresses ASC | Typed output port and Godot target; compatibility flush remains |
| HEX-006 lifecycle in facade | _ready, _process, cleanup and dispose own wiring and teardown | Moved to composition root |
| HEX-007 non-value contracts | Activation result retains running instance | Value receipt separated from legacy scene lookup; verified on 5ef27f8b |
| HEX-008 network ownership | ASC disposal clears pointer without forgetting registry entry | Route disposal through network detach |
| HEX-009 mixed directories | Existing feature folders mix domain, application and adapters | Relocated 33 implementations; full verifier PASS on e9423227, pinned compatibility paths documented |
| HEX-010 publication order | Direct signal emission inside effect and ability collaborators | Synchronous Godot lifecycle publication adapters validated on e9423227; shared transactions remain GAP-08 |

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

## Second boundary: event delivery and duplication repair

Local evidence for `2a36df9b`: Godot import and GUT passed (149 scripts, 1,699 tests, 38,446 assertions, no unhandled diagnostics or orphans); full verification failed on four duplication findings involving `GameplayTagRuntime._change`. The legacy enum now takes its values directly from the domain, with explicit typed casts instead of a duplicated translation switch. No policy exceptions were added.

HEX-002: `application/events/GameplayEventDispatcher` selects the eligible snapshot and coordinates delivery through `GameplayEventDispatchPort`. Actor lookup, tag snapshot reads, publication and authored callbacks/activation are in `GodotGameplayEventDelivery`. The compatibility `GameplayEventRuntime` keeps its existing script path and public event methods; the composition binds and retires the typed delivery port. Tests cover ordering, veto, retirement during publication and the tag enum contract. The dispatcher still consumes legacy definition/spec/event contracts; their transitive Godot coupling and the remaining ability/effect runtime back-references remain open.

The local gate self-test discovery also enforces lexical direct-dependency checks for the domain and migrated application folders. It reuses the existing lexer, does not modify the sealed policy, and is not a substitute for a complete transitive dependency graph audit. New revision execution evidence is pending.

## HEX-003: remove direct collaborator cycles

Verified baseline: `855b3ed6330e11ba64f7881489e6b832f7a6bffa`. User local verifier reports 206 gate self-tests, zero blocking duplication findings (380 nonblocking), clean Godot import and current passing GUT evidence, full verifier PASS. The source review found direct reciprocal references from AbilityRuntime to query, tag semantics and cooldown collaborators, and GameplayEffectRuntime to handles, chain, cue parameters and LIVE magnitudes. In this revision those seven concrete reverse edges are removed. The grant registry owns ordered membership and monotonic entity-local handles; queries receive that registry rather than their coordinator. Retirement remains in AbilityRuntime. Cooldown reads use shared timing queries; effect lookups receive the active list explicitly while destructive operations return to the effect coordinator. Chains use a typed delivery port; cue parameters receive the exact dependencies they read; LIVE and committed attributes share one publication adapter. Existing ASC public APIs and script paths are retained. Registry registration validates ownership and rejects publication after terminal closure. No new weak-reference workaround is used in production.

The dependency self-tests pin the seven removed reverse edges. GUT coverage adds entity-local registry identity/order/closure, retained read collaborators without their coordinator, and chain delivery/retirement without an ASC; the destruction test watches the newly separated objects as well. Remaining concrete reverse edges include ability instancing, policy, lifecycle and effect inhibition/stacking; legacy ASC and definition/spec dependencies still require migration. This is implementation evidence, not completed HEX-003 certification. Run the full verifier for this revision.

## HEX-003 completion batch: remaining direct reverse edges

Local evidence for `f6381bd6`: 207 self-tests, clean import, 379 nonblocking duplication findings, zero blocking; GUT failed with script errors and no passing verdict. The pasted verifier summary did not contain the actual script traceback. The new registry/chain test now uses explicitly typed collections and checks cardinality before indexing so failed assertions cannot cascade into out-of-bounds script errors. This is a defensive correction, not a confirmed root-cause diagnosis.

The five remaining direct cycles are removed: instancing emits an explicitly typed retirement request; policies use the registry, gate and lifecycle without retaining their coordinator; lifecycle uses independent gate, registry and instancing; inhibition and stacking use a shared active registry, exact dependencies and a typed effect lifecycle command port. The activation enum has a canonical domain definition with legacy enum values pinned to it. The effect registry maintains order and index together, including provisional purge extraction/restoration; shared effect operations retain original evaluation, refusal, cue and event order. The composition owns binding and teardown. Added regression coverage for held collaborators and membership/index restoration, and expanded the existing dependency check to all twelve reverse edges. The static review covers the identified collaborator pairs, not an assertion that the entire addon has an acyclic type graph. Legacy scene-facing dependencies and Node-bearing contracts remain tracked in HEX-002/007/009/010 and GAP-06/07. Full Godot/GUT and quality-gate acceptance for this revision remains mandatory. No Graph Core or new UI.

## HEX-007: value-only activation outcomes

The full local verifier for `345f6e52cb0a009cc18875e7f004a641b688018b` passed: 207 gate self-tests, 15 parity receipts, zero blocking duplication/LOC/magic-string findings, current Godot import and GUT evidence, and git diff check. This closes the twelve identified direct collaborator edges of HEX-003, not the full transitive graph audit.

The command output port, queue receipt and debugger history now use an immutable GameplayAbilityActivationReceipt. The receipt captures handle identity and activation id before activation/refusal publication, and reconstructs a handle on reads. The legacy direct GameplayAbilityActivationResult API retains its status vocabulary and instance property, but the latter resolves a scalar object id and refuses reused instances rather than storing a scene object. No scene lookup is performed by the value receipt. Tests cover independent handle reads, attempted receipt mutation, preserved history after removal, stale per-actor results and refused activation. Other legacy context/definition contracts are tracked by their respective gaps. Godot/GUT and full verifier acceptance remain required. No Graph Core or UI work.

## HEX-009: physical ownership and layer separation

Verified baseline `5ef27f8b35c0666f4e700f97dbb2b6297868a2d4`: 208 self-tests, 15 parity receipts, zero blocking LOC, magic strings or duplication, 379 nonblocking duplication findings, clean Godot import, GUT and git diff check; full verifier PASS. HEX-007 is validated.

33 existing scripts and their original .gd.uid sidecars move together. No class is duplicated, no scene or resource type is renamed, and the in-repository preloads and boundary-test paths move atomically. Domain now owns ability/effect handle identities, attribute evaluation/mutation/capture results, grant validation and magnitude results. Application owns the commit contract, effect chain orchestration and requirement dependency analysis. The Godot adapter layer owns the scene-facing ability collaborators, effect mutation/inhibition/scheduling/handle collaborators, diagnostics, attribute rollback, cues and event facade. The existing attribute and query inspector implementations move to the editor layer without changes to UI behavior.

| Original path | New path |
| --- | --- |
| `attributes/attribute_evaluation_result.gd` | `domain/attributes/attribute_evaluation_result.gd` |
| `attributes/attribute_aggregate_validation_result.gd` | `domain/attributes/attribute_aggregate_validation_result.gd` |
| `attributes/attribute_mutation_result.gd` | `domain/attributes/attribute_mutation_result.gd` |
| `effects/attribute_capture_result.gd` | `domain/attributes/attribute_capture_result.gd` |
| `abilities/gameplay_ability_handle.gd` | `domain/abilities/gameplay_ability_handle.gd` |
| `abilities/ability_grant_validation_result.gd` | `domain/abilities/ability_grant_validation_result.gd` |
| `effects/gameplay_effect_handle.gd` | `domain/effects/gameplay_effect_handle.gd` |
| `magnitudes/gameplay_magnitude_result.gd` | `domain/magnitudes/gameplay_magnitude_result.gd` |
| `abilities/ability_commit_contract.gd` | `application/abilities/ability_commit_contract.gd` |
| `effects/gameplay_effect_chain_runtime.gd` | `application/effects/gameplay_effect_chain_runtime.gd` |
| `effects/gameplay_effect_requirement_dependencies.gd` | `application/effects/gameplay_effect_requirement_dependencies.gd` |
| `abilities/ability_instancing_runtime.gd` | `adapters/godot/abilities/ability_instancing_runtime.gd` |
| `abilities/ability_activation_policy_runtime.gd` | `adapters/godot/abilities/ability_activation_policy_runtime.gd` |
| `abilities/ability_query_runtime.gd` | `adapters/godot/abilities/ability_query_runtime.gd` |
| `abilities/ability_tag_semantics_runtime.gd` | `adapters/godot/abilities/ability_tag_semantics_runtime.gd` |
| `abilities/ability_cooldown_runtime.gd` | `adapters/godot/abilities/ability_cooldown_runtime.gd` |
| `abilities/ability_failure_tags.gd` | `adapters/godot/abilities/ability_failure_tags.gd` |
| `abilities/gameplay_ability_activation_result.gd` | `adapters/godot/abilities/gameplay_ability_activation_result.gd` |
| `effects/gameplay_effect_handle_registry.gd` | `adapters/godot/effects/gameplay_effect_handle_registry.gd` |
| `effects/gameplay_effect_inhibition_runtime.gd` | `adapters/godot/effects/gameplay_effect_inhibition_runtime.gd` |
| `effects/gameplay_live_magnitude_registry.gd` | `adapters/godot/effects/gameplay_live_magnitude_registry.gd` |
| `effects/gameplay_effect_mutations.gd` | `adapters/godot/effects/gameplay_effect_mutations.gd` |
| `effects/gameplay_effect_scheduler.gd` | `adapters/godot/effects/gameplay_effect_scheduler.gd` |
| `effects/gameplay_effect_refusal_log.gd` | `adapters/godot/effects/gameplay_effect_refusal_log.gd` |
| `effects/gameplay_effect_refusal_record.gd` | `adapters/godot/effects/gameplay_effect_refusal_record.gd` |
| `attributes/gameplay_attribute_rollback.gd` | `adapters/godot/attributes/gameplay_attribute_rollback.gd` |
| `cues/gameplay_cue_params_runtime.gd` | `adapters/godot/cues/gameplay_cue_params_runtime.gd` |
| `events/gameplay_event_runtime.gd` | `adapters/godot/events/gameplay_event_runtime.gd` |
| `attributes/gameplay_attribute_editor_property.gd` | `editor/attributes/gameplay_attribute_editor_property.gd` |
| `attributes/gameplay_attribute_inspector_plugin.gd` | `editor/attributes/gameplay_attribute_inspector_plugin.gd` |
| `gameplay_tag/gameplay_tag_query_editor_property.gd` | `editor/tags/gameplay_tag_query_editor_property.gd` |
| `gameplay_tag/gameplay_tag_query_inspector_plugin.gd` | `editor/tags/gameplay_tag_query_inspector_plugin.gd` |
| `gameplay_tag/gameplay_tag_query_edits.gd` | `editor/tags/gameplay_tag_query_edits.gd` |

Remaining feature folders contain compatibility-facing Resources, Nodes and mixed legacy use cases that must retain their authored paths or are awaiting dependency inversion (HEX-002/010). In particular, `abilities/ability_lifecycle_runtime.gd`, `effects/gameplay_effect_stacking_runtime.gd`, `gameplay_tag/gameplay_tag_editor_property.gd` and `gameplay_tag/gameplay_tag_inspector_plugin.gd` have sealed-policy path dependencies and remain in place; no allowlist or policy hash is changed. Existing external consumers using the old raw script paths must update preloads to the new locations; class_name and UIDs remain unchanged. This relocation does not assert that legacy transitive dependencies are resolved. Enforcement tests check relocated paths and UID sidecars, prohibit outward direct application references to physical adapter/editor/composition classes, and pin the remaining inspector exceptions. Engine and full-gate evidence for the new revision is required. Graph Core and new UI remain out of scope.

## HEX-009 receipt repair and HEX-010 lifecycle publication

The local verifier on `fb9b29b8dc5acd3c450272b3a666df20af3dbc5d` reports 211 gate self-tests, sealed policy, Godot import and GUT PASS. Full verification stopped at parity: GATE_F6_1 named the pre-relocation ability tag semantics script. The reference now names the same existing cancel_matching_query implementation at its new location. All 305 references across the 15 parity documents were checked for existing paths; this was the only missing path. The old test claims and sealed policy are unchanged. Later gates still need to execute.

HEX-010 extracts synchronous ability and effect publication adapters from the lifecycle, commit, application, stacking, inhibition, live magnitude, periodic execution, ordinary removal, cleanup and purge commit paths. It preserves the order of existing notifications and the explicit post-publication reentrancy checks. The paired removal signals share one implementation and the second emission rechecks scene-owner validity. Attribute recomposition and staged purge attribute notifications share the same adapter. No deferred signals or new event bus: activation observers must be able to cancel before the authored body executes, and effect-removal observers must read the original receipts before disposal. The new GUT test covers registered membership at addition, absent membership at removal, signal order and retained receipts. The lexical dependency self-test forbids direct owner ASC signal emission from migrated collaborators. Existing ASC facade signals, task-local signals, network signals and cue playback remain at their boundaries. This is extraction of the output boundary, not a claim of globally atomic transactions or full inversion of all use cases; those remain GAP-08 and HEX-002. Current local acceptance pending. No Graph Core or UI changes.

## HEX-002: scheduler, identity and ability-rule dependencies

The full local verifier on `e9423227967916b2dfb7e11449fc2ed83ec682b0` passed 212 self-tests, 15 parity receipts, zero blocking findings, current import and GUT, and git diff check. HEX-009 and HEX-010 are validated for their documented scope.

This batch injects membership and typed lifecycle commands into the scheduler, removes the ASC lookup from the command adapter (weak runtime binding), and releases scheduler diagnostics at reset/disposal. The effect handle registry binds scalar entity identity, rejects foreign/replacement rows and closes terminally; query matching uses explicit tag state while public ASC-taking wrappers remain. The ability gate and tag semantics use a typed rule port and the shared active-effect membership; cooldown inspection no longer traverses ASC.effects. Composition owns injection and retirement. Contract tests exercise scheduling with a fake port, weak coordinator ownership and foreign handle rejection. Existing scene-facing signatures and synchronous callback order remain; internal scheduler.effects is replaced by membership/commands. The legacy resource definitions, effect evaluator/components, ability execution/instantiation, cue/attribute publication, prediction and networking still contain concrete engine-facing dependencies. This is not full transitive closure of HEX-002. No graph/UI work.

## HEX-002: shared identity and transactional publication boundaries

The supplied local evidence for `6f03f7bd9d2eb3137cc8a1813029a3aa97fd6f3b` passes clean import, 150 GUT scripts, 1714/1714 tests, 39482 assertions, zero orphans/unhandled diagnostics and 213 gate self-tests. The full verifier fails on one structural duplicate: effect new_handle and ability issue_handle. Both registries now delegate bind/issue/ownership/close to the same domain identity sequence, each with an independent sequence and strongly typed handle. No policy changes or new exemption. The lifecycle publishes through an injected activation port instead of the ASC or a concrete publication class. Purge now receives the exact membership, handle registry, tags and attributes it changes; its synchronous publication is an injected port, and resolution releases its provisional state. The Godot operations adapter performs the existing purge notification order, while the effect itself clears removal receipts after publication. New regression tests cover terminal identity, independent purge rollback/commit and receipt visibility, plus lexical boundaries. Remaining scene-facing ability instancing, effect evaluation/components, attributes, cues, networking and authored Resource contracts must still be audited and inverted where applicable. The new revision requires local acceptance. No Graph Core or new UI.

## HEX-002 consolidated coordinator and boundary migration

Baseline `9f71d56927fa1ea2cd593244e4e93b084acad4a9` passed the full local verifier (214 gate self-tests, 15 parity receipts, zero blocking duplication/LOC/magic findings, import and GUT PASS). This batch removes direct ASC access from both main coordinators, stacking, inhibition and attribute-policy selection. Ability instantiation/input/grant publication and effect evaluation/component callbacks/cues/child submission/notifications use typed injected ports. Composition binds the adapters; effect operations retain only a weak reference to inhibition, avoiding a new RefCounted ownership cycle. Synchronous publication and authored native callback signatures are preserved. Attribute profile replacement remains live through the facade. Cost resolution, replication state read/apply and prediction compensation expose port-driven entry points with legacy ASC wrappers. The default effect operations refuse an unwired application. Tests cover substitute replication/prediction targets and an unwired effect runtime; lexical gates prohibit the identified concrete output edges. The legacy GameplayAbility and Resource authoring contracts, magnitude/execution contexts, network registry/authority, task scene adapters and native attribute hooks still contain transitive engine dependencies. A complete transitive dependency audit and local validation are not asserted by this migration. No quality policy changes, Graph Core or new UI.

## HEX-002: capture, evaluation and network exchange boundaries

The supplied local acceptance for `9b9bc1a206974c6ac7e907125781c884740ea6e6` reports current Godot import and GUT PASS, git diff check PASS, GAS_ENGINE_VERIFY_PASS and GAS_ENGINE_LOCAL_VERIFY_PASS. The prior coordinator migration is validated.

The per-spec capture ledger owns registration, immutable snapshot values and copying; reads use a typed evaluation reader. Native source/target fields and legacy capture methods remain compatibility entry points. Standard attribute-based magnitudes read the port, including target requirements and channel reads. Scoped executions retain private scratch and read through the context. The evaluator receives authored calculation and native hook environment via a typed port; GodotEffectOperations supplies it directly. Existing authored calculation and AttributeSet hook signatures remain unchanged. Network state and batch coordinators consume a shared exchange contract rather than their parent runtime or registry; the weak adapter retains recipient policy, envelope admission, send, ACK and notification ordering. Prediction journal compensation accepts a port, and task ownership is checked by injected instancing authority. Five contract tests and two lexical checks protect substitution, snapshot isolation, ACK baselines, recipient partitioning and rollback. Local acceptance pending. Native Resource/Node authoring contexts, component hooks, network activation/request and registration retain outward dependencies; full transitive closure is not claimed. No sealed policy, graph or UI changes.

## HEX-002: command admission, registration and native component boundaries

The supplied `2413f6ea` local evidence passes 218 gate self-tests, 15 parity receipts, import, LOC, magic strings and duplication (zero blockers), but GUT fails. The lifetime test still refers to the removed state.net field; the untagged capture path returns an untyped Array. Typed locals and Array.assign preserve empty StringName tags; the ownership test now checks all three exchange capabilities before and after owner destruction. No tests or diagnostics were disabled.

Network request and activation coordinators now use typed actor capabilities and an injected command exchange. The weak native adapter preserves existing authority, peer ownership, definition resolution, provider validation, self-event construction, input dispatch, prediction and reply routing. The native registry delegates scalar bijection, owner/mode and definition path claims to an inward domain ledger; the scene and Resource bindings stay at the native boundary. Built-in effect requirement, cancellation and grant components consume a target port, retaining compatibility fields on the authored contexts. The graph report at `tooling/gates/tests/hexagonal_dependency_report.py` traverses the complete addon class inventory and reports shortest observed paths to native boundaries. The gate checks transitive domain isolation and direct boundaries of the migrated coordinators. The graph is conservative lexical evidence, not compiler dependency proof. Legacy authored callbacks, Resource definitions, native ability instances and compatibility context accessors still introduce transitive coupling; these are not claimed eliminated. Full local acceptance and the remaining compatibility dependency assessment are required before marking HEX-002 fully certified. No Graph Core or new UI.

## HEX-002: policy-safe audit and native boundary completion

The supplied e7891237 verifier stopped at policy seal drift: the independent dependency report was placed under the sealed gate-runtime glob. Relocated it into the architecture test directory without changing any of the 29 protected policy files or hashes. The filtered GUT log has no script or parse errors, but does not contain the verdict or assertion failures. Inspection found an additional definite incompatibility with the existing networking identity regression test: get_instance_id() in the network registry. Native entity bindings now issue independent monotonic local tokens and keep weak scene references; an ObjectID is used exclusively as a private adapter lookup key and never reaches the domain ledger or wire. Existing identity, ownership and detach tests remain intact. The component coordinator now accepts an injected typed context factory; built-in and custom authored callbacks keep their public context types and native compatibility fields. Shared context metadata has one definition. Replication and event fallback arrays are explicitly typed; cue tags retain their typed default. Added graph-tool fixture tests and boundary checks. The dependency report now handles single- and double-quoted literal script references. Run `python tooling/gates/tests/hexagonal_dependency_report.py` to emit the full graph's shortest observed outward paths. Local Godot/GUT and complete graph execution remain required; the remaining transitive routes through public legacy scene/Resource authoring signatures are documented compatibility seams, not claimed independent domain types. No Graph Core or new UI work.
