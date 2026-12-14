# Public API forensic audit — 2026-12-07

> **Status / evidence:** This record describes the prior source-level API audit, not new runtime execution. The subsequent documentation sweep aligns specialized guides with the master skill. Historical findings remain valid as evidence of the contradictions that motivated the updates. See [Master LLM skill / public API](../../../llms.md).


Audited source revision: `5a45564ca6bae4c89b2e1842bef9a25abd74e855`. Scope: consumer-facing API and extension boundaries, not a fresh whole-framework runtime certification. Method: read the five relocated ASC scripts, ability implementation, effect/spec/result and capture contracts, tasks, target/context/event types, costs, cues, network runtime/registry and project-owned registries; compare against reference scripts, guides and regression case inventory. Generate a selected exact signature catalogue from the audited declarations. No Godot/GUT execution in this audit.

## Findings and dispositions

| ID | Finding / evidence | Disposition |
|---|---|---|
| API-01 | Previous Quickstart required PackedScene grants; actual ASC declares give_ability_script and test_code_authoring_and_commands exercises actor/execution instancing, options and refusal. | Quickstart now code-first, scene alternative retained. |
| API-02 | Activation SUCCESS is admission, not outcome. Actual result exposes receipt, activation_id and non-owning instance view; target result separates misses and refusals. | Explicit result contracts and observable outcome example. |
| API-03 | Ability cost documentation omits ACTIVATION_CHANGED_DURING_COMMIT and ROLLBACK_FAILED. Actual commit result declares both. | Master skill lists actual enum values; no blanket guarantee of compensation. |
| API-04 | Task documentation advises checking state after completed; actual completed returns succeeded_for_activation, which can reject a stale successful task. | Skill requires checking the returned bool; describes custom group registration. |
| API-05 | Older reference comments still mention scene-only grant and HAS_DURATION. Actual duration enum is DURATION. | Master skill rejects stale names; source is read-only for this documentation task. |
| API-06 | ASC split preserves class_name facade through inherited facets. Inspect all five files, not only the leaf, to discover the interface. | Catalogue generated from all facets; private publication/ownership helpers excluded from consumer recommendation. |
| API-07 | Instant success can carry compatibility ActiveGameplayEffect but no active_handle; raw validity is not registry liveness. | Explicit handle ownership, query/mutation and result rules. |
| API-08 | Spec/capture/component definitions have partial lifetime detachment, while custom behavior and reentrant publication obligations remain in S1/S2. | No universal deep immutability or transaction claims; extension math/preparation must be side-effect-free. |
| API-09 | Network runtime has implemented transport, registration, authorization, state and prediction paths, but network requests and local grants require orchestration. | No automatic replication or arbitrary-state rollback claims. |
| API-10 | Documentation can cause agents to modify vendor code, invent Unreal-style symbols or directly write runtime state. | Root llms.md is the mandatory integration boundary and anti-hallucination protocol. |

## Evidence and validation status

- Source declaration extraction and targeted implementation review are static evidence.
- The selected regression cases are listed in the [master skill](../../../llms.md); their presence does not mean they passed on the audited SHA.
- Last supplied user receipt at 2c2eea9 passed policy seal, 241 self-tests, project invariants, product identity, parity receipts, LOC and test location, but failed magic-string. The subsequent split/canonical literal correction at the audited revision has not been validated by a fresh full local run in this conversation. Recorded GUT FAIL was historical, not a new execution.
- Remaining S1-S7 acceptance is tracked in [runtime forensic backlog](runtime-forensic-backlog-2026-12-07.md). Do not infer production certification from this document.

## Change scope

Root llms.md, updated Quickstart, README discovery link, this audit and a documentation-only backlog entry. No addon source, tests, UID files, scenes, other branches, policy or verification changes. Older specialized docs may still contain stale wording; the source-first precedence is intentional. The examples are declaration-checked and must be executed locally before claiming runtime validation.

## Full documentation alignment — follow-up

Documentation baseline: `b024c40e68cc89fc79edfd627d72047473966f9d`; addon source unchanged since the audited structural refactor. The complete recursive documentation inventory (45 Markdown files and six category JSON files) was inspected and updated. Each consumer page now identifies its relevant integration boundary and links to the master skill. Historical audits identify their baseline and superseding status without promoting old receipts to current evidence.

| Area | Alignment |
|---|---|
| Getting started | Direct script grants, optional scenes/editor tooling, complete addon installation and new coordinator package paths. |
| Ability guides | Script grants and options, activation versus completion, cancellation-aware task completion, live instance checks, compensation failure statuses. |
| Effect and attribute guides | Persistent handle versus instant receipt, captured definitions, staged application limits, pure extension callbacks, contribution ownership. |
| Tags, events, targeting, cues | Reference-counted holds, admitted payloads, target deduplication, task cancellation, cosmetic-only presentation. |
| Networking and integrations | Script/scene resource definitions, explicit attachment and grant routing, bounded prediction/compensation, historical third-party version targets and unchanged scene-specific bridge contracts. |
| Tutorials | Code-first test fixtures, typed target results, cancellation-aware waits, turn ownership, actual multiplayer verification requirements. |
| Audit records | Historical SHA and acceptance context retained; no new runtime certification or closure claimed. |

Static review checked relative link destinations, Markdown fence balance, category JSON parsing, canonical product identity, and documentation-only scope. Selected changed API calls were rechecked directly in the source, including target append/count, task completion, activation receipt, effect handle, network attach/grant, QuestSystem binding and GLoot catalog types. This is not exhaustive compile-time validation of every snippet. Godot/GUT, the documentation site renderer and external integration execution were not run. The current full verification remains outstanding.


## S6 source review — 2026-12-09

The low-reference inventory identified three public authoring types. Source
inspection establishes independent responsibilities, not dead code:

- [GameplayAbilityNodeSource](../../../addons/GAS_Engine/abilities/gameplay_ability_node_source.gd):
  a grant source backed by a Node; source_id() returns an empty StringName
  after its Node is unavailable. Its diagnostic label is not grant identity.
- [GameplayCueAnimation](../../../addons/GAS_Engine/cues/gameplay_cue_animation.gd):
  static fire(target, tag) resolves the owning ASC through the canonical
  locator and executes a cue; null targets, empty tags and nodes without an
  ASC are harmless no-ops. This is an animation integration surface.
- [TargetingSelectTrace](../../../addons/GAS_Engine/targeting/presets/tasks/targeting_select_trace.gd):
  a typed 3D targeting preset step with length, offset, collision mask and
  optional impact point; delegates to GameplayTargetingService.raycast_3d.
  The incoming target data is preserved when an ASC/body/world is absent.

Retain these entrypoints. Their lack of internal references is not proof
that external consumers do not use them.

The strong similarity candidates reviewed against the run #6 source:
- The three verdict/magnitude translation pairs use distinct source and
  destination enums and different fallback codes; retain explicit mappings.
- The six debugger projection pairs serialize distinct attribute, tag,
  ability and effect schemas; keep typed rows and field sets.
- Effect notification and removal use different lifecycle context ports and
  callbacks; do not merge into an untyped hook.
- The three cue/event translation pairs operate on different wire schemas,
  directions, identity policies and capture semantics.
- The six dimensional pairs (overlap, raycast, reticle, radius validation)
  preserve Vector2/Vector3 and physics/node types rather than converting
  them to Variant. Shared sweep target deduplication remains one algorithm.
- The 82 task-factory strong pairs are typed constructors or thin typed
  registration delegates. The reviewed constructors initialize different
  signals, queries, handles, motion, conditions, actors or reticles.
  Activated/ended observer filtering has already been extracted without
  addressing the ASC from the semantic collaborator.

These dispositions cover the 101 strong addon/addon candidates in the run #6
inventory at the cited parent, not every behavioral candidate in the
repository. Similarity reports remain uncapped and do not auto-waive a pair.


## S6 exact facade continuity and behavioral review packets

Run #9 at `2d2518ce905888ea2315058256b255dd99af1a7a` passed strict consumer import, exported consumer launches, both multiplayer modes and 109,847 GUT assertions. The seven historical facades retain their original script identities; all LOC allowances were retired. The new quality receipt checks each original facade against the pre-split SHA, including public declaration names across inherited facets, original global name and UID. This is a lexical regression check, not a complete signature or export metadata proof. The integration contract in llms.md now identifies the inherited implementation facets as non-entrypoints.

The run #9 uncapped report contains 643 behavioral addon/addon pairs across 443 code units and 228 paths; 101 pairs score at least 0.90 and 37 are same-file. The label includes editor and integration code as well as gameplay. The new review packet stores each current pair, exact unit text, content SHA-256 and a source-bound disposition. The inspected task factory, debugger, editor mutation, source writer, tag query, effect mutation, trigger, query, networking request and animation families have explicit distinct-contract reasons. The cue/tag parser pair needs separate boundary tests before extraction. A disposition is invalidated when its source file differs from the reviewed revision. All other pairs remain explicitly open; no similarity-based allowlist or automatic declaration of semantic equivalence. S6 is not closed by this packet alone.

- Source continuity follow-up: 291 original top-level method headers across the seven split facades were compared with zero mismatches (only the documented inherited enum-owner aliases normalized). The receipt now repeats that check and fails on changed or missing signatures. This is lexical continuity, not a full exported-property or behavioral proof.


Run #12 verifies the prior 291 method signatures and facade identities. The next audit also compares top-level export annotation/default and signal declaration lines (36 matching lines inspected in GameplayAbility). Three previously low-reference authoring surfaces now have direct GUT consumer regression probes: Node-backed source diagnostic identity, animation cue dispatch through entity lookup, and 3D trace selection with optional impact location. These tests require the candidate CI; they do not establish complete coverage of all documentation examples or runtime reflection metadata.


Run #15 at `ebc117c1843b5de227337b6631dadba087ac1892` passed 291 method header and all seven facade authored-line checks, all existing external consumer stages, multiplayer and 112,357 GUT assertions. The candidate adds dynamic reflection of the concrete GameplayAbility's 31 exported names, Variant types, Inspector/storage flags, selected critical defaults and the ability_ended bool argument. It also runs the exact four file-labeled Quickstart scripts from the committed Markdown, with an external test driver and recorded source hashes in the acceptance artifact. The remaining contextual guide examples are inventoried with source hashes, not represented as individually compiled or executed. These new assertions and documented-example stages require a fresh hosted result before they count as passed.


Run #16 at `97d4bb2c37f368e1e912a32ef3e6d14191ce6850` passed the four exact Quickstart scripts in strict standalone consumer import and execution, plus the dynamic GameplayAbility reflection probe and all previous distribution stages. The next candidate adds the exact documented custom damage execution (four files, five source fragments) and independent runtime assertions for its two arithmetic outcomes, meta reset and event delivery. Other contextual fragments remain inventoried rather than individually executed.


Run #17 at `98d1388f48af13398b71c070577a76be5cc85c57` passed exact documented custom damage import/run with the expected health sequence and event counts. The next candidate assembles the RPG tutorial's four scripts and two appended fragments and drives the actual Battler.act seam in an isolated consumer. A concrete test choreography is supplied separately. This checks the named scene/script grant, cost, damage, turn cooldown, tag and attribute contracts, not every contextual round or UI fragment. Require the current CI result before certification.


Run #18 at `1d6a56ef6ee326218fbda020d2c7862010f68809` passed exact documented RPG import/run, with the full 17-stage distribution lane. The candidate adds six original standalone classes from the attributes, ability tasks, effect components, executions/context and magnitude guides to a strict isolated consumer. The source receipt binds each class to its document, opening line and fragment hash; the driver checks the authored resource, predicate, magnitude, payload, capture and task-construction contracts. This is not a claim that every guide fragment or the full custom execution/task lifecycle was exercised. New stages require the candidate CI.


### S6 run #20 guide acceptance expansion candidate

The exact documented weapon execution and landing-task cancellation gain dynamic probes in the isolated guide consumer. The candidate checks actual public effect application (HP 78 then 77 with armor clamp) and manual cancellation of a missing landing body with no late success. Real grounded transition and other contextual fragments remain outside this scope. Fresh exact-SHA CI is required; no public API change.


## GF-05–07 forensic follow-up — 2026-12-13

Green baseline: 5fcc548a6321c52a52e4ec18c9d1ac0ec8628c23, CI #36 (49100368256), 112,674 GUT assertions, zero failures/pending/orphans, strict cold import, distribution and multiplayer PASS. Candidate: 78e8c7405cdfd09503eb0f3a5bc2ba88b0f5a6ab. This is a bounded, source-level audit of the complete non-underscore method surface of the three principal facades (ASC, GameplayAbility, GameplayNetworkRuntime), not an exhaustive proof of every Resource, editor, integration, or custom subclass in the 2,223-file tree. The 177 method declarations and 34 signals below are extracted from the ten actual source files at candidate revision; facade visibility does not imply recommended stable API. Existing signatures are preserved because those ten declaration files are unchanged by this follow-up. Internal underscore hooks and all auxiliary extension types are outside this particular declaration count.

| ID | Finding / contract | Disposition |
|---|---|---|
| API-GF-01 | Handle identity (owner/id) was publicly assignable even after admission; mutating it corrupted exact lookup/retirement. | Seal issued and registered identities; row replacement refused during ownership. Semantic retired grants may be re-registered with a fresh handle; effect identity remains sealed through provisional purge. New tests, pending CI. |
| API-GF-02 | Per-actor ready callback occurs before grant registration. | Claim the prepared spec identity before instancing, then validate same registry during admission. |
| API-GF-03 | Built-in attribute magnitude's generated base/current capture twins were mutable even after the wrapper was frozen. | Detach and seal twins only for the frozen definition; authoring and opaque custom behavior remain editable. Regression pending CI. |
| API-GF-04 | Activation result and queue receipt distinguish admission from completion. Activation receipt handle is a new value on each read; live activation/result objects are not universally immutable. | Preserve existing copy/receipt contract and require result check before accessing instance. |
| API-GF-05 | ASC exposes direct AttributeData, GameplayAbilitySpec and ActiveGameplayEffect references; several compatibility and internal methods are technically public. | Treat these readings as live, not defensive DTOs; prefer scalar reads, handles, receipt APIs and typed mutations. Do not change public return types silently. Deep isolation of these compatibility surfaces remains an explicit unresolved contract. |
| API-GF-06 | Context application copies share a logical ability handle (existing exact object equality tests), while aim and custom payloads detach. | Preserve compatibility; runtime-issued handles now immutable, but manually constructed context handles remain mutable aliases. A custom payload's semantic copy is its extension's responsibility. |
| API-GF-07 | Scene-first and code-first grants use the same preparation/commit flow. | Preserve both signatures and options; CI #36 tests covered prior baseline. New identity protection must be verified for both paths. |
| API-GF-08 | Effect application result reports outcome and may contain instant effect object without persistent handle. | Preserve result API; prefer result-returning overloads; use handle queries/mutations only for registered persistent applications. |
| API-GF-09 | Direct durable state and cue entry points do not all refuse terminal disposal, unlike new grants, input binding and effect admission. | Open: distinguish teardown publication from new work before tightening these compatibility paths. A blanket can_accept_gameplay guard would also reject pre-ready initialization or suppress teardown notifications. |
| API-GF-10 | Custom executions, queries, costs, components, callback Resources, external signal dependencies, and child effect identities are intentionally opaque or shared. | Freeze native value definitions only; no claim of recursive immutability of arbitrary game code. Need explicit extension contract review and adversarial consumer tests. |

### Verification boundary

CI #36 quality receipt: 660 runtime/runtime pairs, 191 residual runtime/test pairs, no mandatory faults, 23,821 unadjudicated test/test pairs. Four documented consumer projects and export modes passed at the green baseline; no claim that every documentation fragment was executed. Performance raw artifact 16670546902; distribution artifact 16670702027; quality artifact 16669614679. New candidate profiles and mutation regressions require their own strict-import and GUT receipts. No new API signature changes in the ten facades; behavioral change is deliberate immutability of issued identities and frozen auxiliary captures. No Python executable or workflow changes.

## Exact principal facade catalogue

Legend: consumer/integration operation = externally visible operation; compatibility convenience = supported older or nullable wrapper; live or mutable reading = object/collection is not guaranteed deeply immutable; extension hook = authored override; runtime/integration plumbing = do not call as ordinary game code unless implementing the documented adapter contract. Classification is conservative; source and master skill remain authoritative.

### ASC / grants (38 methods)

Source: `addons/GAS_Engine/components/ability_system_component/ability_system_component.gd`.

- `func give_ability( ability_scene: PackedScene, level: float = 1.0, input_id: int = -1, source: GameplayAbilitySource = null ) -> GameplayAbilityHandle` — consumer/integration operation.
- `func give_ability_with_options( ability_scene: PackedScene, options: GameplayAbilityGrantOptions ) -> GameplayAbilityHandle` — consumer/integration operation.
- `func give_ability_script( script: GDScript, options: GameplayAbilityGrantOptions = null ) -> GameplayAbilityHandle` — consumer/integration operation.
- `func get_ability_spec(handle: GameplayAbilityHandle) -> GameplayAbilitySpec` — live or mutable reading; inspect only.
- `func remove_ability_handle( handle: GameplayAbilityHandle, policy: AbilityRuntime.AbilityRemovalPolicy = AbilityRuntime.AbilityRemovalPolicy.CANCEL_IMMEDIATELY ) -> bool` — consumer/integration operation.
- `func try_activate_ability_handle( handle: GameplayAbilityHandle, context: GameplayAbilityActivationContext = null ) -> GameplayAbilityActivationResult` — consumer/integration operation.
- `func can_activate_ability_handle( handle: GameplayAbilityHandle, emit_failure: bool = false ) -> bool` — consumer/integration operation.
- `func bind_ability_handle_to_input( handle: GameplayAbilityHandle, input_id: int, unbind_others: bool = true ) -> bool` — consumer/integration operation.
- `func remove_ability(ability: GameplayAbility) -> void` — compatibility convenience.
- `func can_activate_ability(ability: GameplayAbility, emit_failure: bool = false) -> bool` — compatibility convenience.
- `func cancel_abilities_with_tags(cancel_tags: Array[StringName]) -> void` — consumer/integration operation.
- `func give_ability_and_activate_once( scene: PackedScene, level: float = 1.0, source: GameplayAbilitySource = null, context: GameplayEffectContext = null ) -> GameplayAbilityActivationResult` — consumer/integration operation.
- `func set_remove_ability_on_end(handle: GameplayAbilityHandle) -> bool` — consumer/integration operation.
- `func get_ability_specs() -> Array[GameplayAbilitySpec]` — live or mutable reading; inspect only.
- `func get_ability_cooldown_state(handle: GameplayAbilityHandle) -> AbilityCooldownState` — consumer/integration operation.
- `func get_held_inputs() -> Array[int]` — consumer/integration operation.
- `func cancel_abilities_matching( query: GameplayTagQuery, excluding: GameplayAbilitySpec = null ) -> void` — consumer/integration operation.
- `func cancel_all_abilities( reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ABORTED ) -> void` — consumer/integration operation.
- `func clear_all_abilities() -> void` — consumer/integration operation.
- `func try_activate_abilities_by_query( query: GameplayTagQuery ) -> Array[GameplayAbilityHandle]` — consumer/integration operation.
- `func find_ability_specs(query: GameplayTagQuery) -> Array[GameplayAbilitySpec]` — live or mutable reading; inspect only.
- `func find_ability_spec_by_input(input_id: int) -> GameplayAbilitySpec` — live or mutable reading; inspect only.
- `func find_ability_spec_by_script(script: Script) -> GameplayAbilitySpec` — live or mutable reading; inspect only.
- `func clear_abilities_with_input(input_id: int) -> int` — consumer/integration operation.
- `func block_abilities_with_query(query: GameplayTagQuery) -> void` — consumer/integration operation.
- `func unblock_abilities_with_query(query: GameplayTagQuery) -> void` — consumer/integration operation.
- `func is_ability_blocked(spec: GameplayAbilitySpec) -> bool` — consumer/integration operation.
- `func find_effect_handle_that_granted( handle: GameplayAbilityHandle ) -> GameplayEffectHandle` — consumer/integration operation.
- `func bind_ability_to_input( ability: GameplayAbility, input_id: int, unbind_others: bool = true ) -> bool` — compatibility convenience.
- `func ability_local_input_pressed(input_id: int) -> void` — consumer/integration operation.
- `func ability_local_input_action_pressed(action: StringName) -> void` — consumer/integration operation.
- `func ability_local_input_action_released(action: StringName) -> void` — consumer/integration operation.
- `func ability_local_input_released(input_id: int) -> void` — consumer/integration operation.
- `func input_confirm() -> void` — consumer/integration operation.
- `func input_cancel(from_remote: bool = false) -> void` — consumer/integration operation.
- `func register_ability_task(task: GameplayAbilityTask) -> GameplayAbilityTask` — runtime/integration plumbing.
- `func cancel_ability_tasks(ability: GameplayAbility, reason: GameplayAbilityTask.CancelReason) -> void` — runtime/integration plumbing.
- `func submit_ability_target_data(ability: GameplayAbility, data: GameplayAbilityTargetData) -> void` — runtime/integration plumbing.

### ASC / entity (7 methods)

Source: `addons/GAS_Engine/components/ability_system_component/entity_contract.gd`.

- `func uses_channel_folded_contracts() -> bool` — consumer/integration operation.
- `func register_attribute_set(authored: AttributeSet) -> RegisteredAttributeSetHandle` — consumer/integration operation.
- `func unregister_attribute_set(handle: RegisteredAttributeSetHandle) -> bool` — consumer/integration operation.
- `func advance_turn(turns: int = 1) -> void` — consumer/integration operation.
- `func can_accept_gameplay() -> bool` — consumer/integration operation.
- `func cleanup() -> void` — consumer/integration operation.
- `func dispose() -> void` — consumer/integration operation.

Signals:

- `signal tag_added(tag: StringName)`
- `signal tag_count_changed(tag: StringName, new_count: int)`
- `signal tag_removed(tag: StringName)`
- `signal tag_or_child_count_changed(tag: StringName, new_count: int)`
- `signal tag_or_child_presence_changed(tag: StringName, present: bool)`
- `signal attribute_changed( attribute_name: StringName, old_value: float, new_value: float, effect_spec: GameplayEffectSpec )`
- `signal effect_applied_to_target(target_asc: AbilitySystemComponent, spec: GameplayEffectSpec)`
- `signal effect_received(source_asc: AbilitySystemComponent, spec: GameplayEffectSpec)`
- `signal effect_application_refused( status: AttributeEvaluationResult.Status, attribute_name: StringName )`
- `signal gameplay_effect_application_finished(result: GameplayEffectApplicationResult)`
- `signal gameplay_effect_executed(spec: GameplayEffectSpec, active_effect: ActiveGameplayEffect)`
- `signal gameplay_event_received(event: GameplayEventData)`
- `signal active_effect_added(active_effect: ActiveGameplayEffect)`
- `signal active_effect_removed(active_effect: ActiveGameplayEffect)`
- `signal active_effect_refreshed(active_effect: ActiveGameplayEffect)`
- `signal ability_activation_failed(ability: GameplayAbility, reason: AbilityRuntime.ActivationError)`
- `signal ability_activation_failed_with_tag( handle: GameplayAbilityHandle, error: AbilityRuntime.ActivationError, failure_tag: StringName )`
- `signal ability_granted(handle: GameplayAbilityHandle)`
- `signal ability_committed(handle: GameplayAbilityHandle, result: AbilityCommitResult)`
- `signal cue_executed(cue_tag: StringName)`
- `signal generic_confirmed`
- `signal generic_cancelled`
- `signal ability_activated(handle: GameplayAbilityHandle, instance: GameplayAbility)`
- `signal ability_actor_info_changed(old_avatar: Node, new_avatar: Node)`
- `signal ability_runtime_ended( handle: GameplayAbilityHandle, instance: GameplayAbility, was_cancelled: bool, reason: GameplayAbilityTask.CancelReason )`
- `signal live_magnitude_cycle_aborted(attribute_name: StringName)`
- `signal active_effect_inhibition_changed(handle: GameplayEffectHandle, inhibited: bool)`
- `signal effect_requirement_cycle_aborted(handle: GameplayEffectHandle)`
- `signal active_effect_time_changed(handle: GameplayEffectHandle, remaining: float)`
- `signal ability_spec_changed(handle: GameplayAbilityHandle)`
- `signal active_effect_stack_changed(handle: GameplayEffectHandle, old_count: int, new_count: int)`
- `signal active_effect_stack_overflowed(handle: GameplayEffectHandle)`
- `signal gameplay_effect_removal_finished(active_effect: ActiveGameplayEffect, reason: ActiveGameplayEffect.RemovalReason)`

### ASC / attributes, tags, events (27 methods)

Source: `addons/GAS_Engine/components/ability_system_component/state_api.gd`.

- `func emit_tag_change(tag: StringName, change: GameplayTagRuntime.Change, new_count: int, captured_ancestors: Dictionary[StringName, int] = {}) -> void` — runtime/integration plumbing.
- `func emit_attribute_changed( mutation: AttributeMutationResult, source_spec: GameplayEffectSpec ) -> void` — runtime/integration plumbing.
- `func init_ability_actor_info(owner: Node, avatar: Node = null, controller: Node = null) -> void` — consumer/integration operation.
- `func get_effect_target() -> Node` — consumer/integration operation.
- `func find_source_asc(spec: GameplayEffectSpec) -> AbilitySystemComponent` — runtime/integration plumbing.
- `func dispatch_effect_events(spec: GameplayEffectSpec) -> void` — runtime/integration plumbing.
- `func get_attribute(attribute_name: StringName) -> AttributeData` — live or mutable reading; inspect only.
- `func has_attribute(attribute_name: StringName) -> bool` — consumer/integration operation.
- `func get_attribute_base(attribute_name: StringName) -> float` — consumer/integration operation.
- `func get_attribute_current(attribute_name: StringName) -> float` — consumer/integration operation.
- `func get_attribute_up_to_channel( attribute_name: StringName, through_channel: int ) -> float` — consumer/integration operation.
- `func apply_replicated_attribute( attribute_name: StringName, has_base: bool, new_base: float, has_current: bool, new_current: float ) -> AttributeMutationResult` — runtime/integration plumbing.
- `func set_attribute_base( attribute_name: StringName, new_base_value: float, source_spec: GameplayEffectSpec = null ) -> AttributeMutationResult` — consumer/integration operation.
- `func apply_attribute_base_delta( attribute_name: StringName, amount: float, source_spec: GameplayEffectSpec = null ) -> AttributeMutationResult` — consumer/integration operation.
- `func initialize_attribute_overrides(overrides: Dictionary[StringName, float]) -> void` — consumer/integration operation.
- `func add_tag(tag: StringName) -> void` — consumer/integration operation.
- `func remove_tag(tag: StringName) -> void` — consumer/integration operation.
- `func set_tag_count(tag: StringName, count: int) -> void` — consumer/integration operation.
- `func clear_tag(tag: StringName) -> void` — consumer/integration operation.
- `func has_tag_exact(tag: StringName) -> bool` — consumer/integration operation.
- `func has_tag(tag: StringName) -> bool` — consumer/integration operation.
- `func has_any_tags(query: Array[StringName]) -> bool` — consumer/integration operation.
- `func has_all_tags(query: Array[StringName]) -> bool` — consumer/integration operation.
- `func get_tag_duration_remaining(tag: StringName) -> float` — consumer/integration operation.
- `func get_tag_turns_remaining(tag: StringName) -> int` — consumer/integration operation.
- `func send_gameplay_event(event: GameplayEventData) -> void` — compatibility convenience.
- `func try_send_gameplay_event(event: GameplayEventData) -> bool` — consumer/integration operation.

### ASC / cues (4 methods)

Source: `addons/GAS_Engine/components/ability_system_component/cue_api.gd`.

- `func execute_cue(params: GameplayCueParams) -> void` — consumer/integration operation.
- `func activate_persistent_cue(params: GameplayCueParams) -> GameplayCueHandle` — consumer/integration operation.
- `func remove_all_gameplay_cues() -> void` — consumer/integration operation.
- `func deactivate_persistent_cue(handle: GameplayCueHandle, params: GameplayCueParams) -> void` — consumer/integration operation.

### ASC / effects (26 methods)

Source: `addons/GAS_Engine/components/ability_system_component/effect_api.gd`.

- `func apply_effect_spec_result(spec: GameplayEffectSpec) -> GameplayEffectApplicationResult` — consumer/integration operation.
- `func apply_effect_spec(spec: GameplayEffectSpec) -> ActiveGameplayEffect` — compatibility convenience.
- `func apply_effect_spec_to_target_result( spec: GameplayEffectSpec, target_asc: AbilitySystemComponent, aimed_at: GameplayAbilityTargetData = null ) -> GameplayEffectApplicationResult` — consumer/integration operation.
- `func apply_effect_spec_to_target( spec: GameplayEffectSpec, target_asc: AbilitySystemComponent ) -> ActiveGameplayEffect` — compatibility convenience.
- `func apply_gameplay_effect_result( effect: GameplayEffect, source_asc: AbilitySystemComponent = null, effect_level: float = 1.0 ) -> GameplayEffectApplicationResult` — consumer/integration operation.
- `func apply_gameplay_effect( effect: GameplayEffect, source_asc: AbilitySystemComponent = null, effect_level: float = 1.0 ) -> ActiveGameplayEffect` — compatibility convenience.
- `func admits_owned_charge(_effect: GameplayEffect, _level: float) -> bool` — extension hook.
- `func apply_owned_charge( effect: GameplayEffect, effect_level: float, journal: GameplayAttributeWriteJournal ) -> ActiveGameplayEffect` — runtime/integration plumbing.
- `func remove_active_effect(active_effect: ActiveGameplayEffect) -> void` — compatibility convenience.
- `func get_active_effect(handle: GameplayEffectHandle) -> ActiveGameplayEffect` — live or mutable reading; inspect only.
- `func find_active_effects(query: GameplayEffectQuery) -> Array[ActiveGameplayEffect]` — live or mutable reading; inspect only.
- `func find_active_effect_handles(query: GameplayEffectQuery) -> Array[GameplayEffectHandle]` — consumer/integration operation.
- `func count_active_effects(query: GameplayEffectQuery) -> int` — consumer/integration operation.
- `func set_active_effect_level( handle: GameplayEffectHandle, level: float ) -> GameplayEffectMutationResult` — consumer/integration operation.
- `func set_active_effect_stack_count( handle: GameplayEffectHandle, count: int ) -> GameplayEffectMutationResult` — consumer/integration operation.
- `func remove_active_effect_stacks( handle: GameplayEffectHandle, count: int ) -> GameplayEffectMutationResult` — consumer/integration operation.
- `func update_active_effect_set_by_caller( handle: GameplayEffectHandle, tag: StringName, value: float ) -> GameplayEffectMutationResult` — consumer/integration operation.
- `func set_active_effect_duration( handle: GameplayEffectHandle, seconds: float ) -> GameplayEffectMutationResult` — consumer/integration operation.
- `func remove_active_effects(query: GameplayEffectQuery) -> int` — consumer/integration operation.
- `func remove_active_effect_by_handle(handle: GameplayEffectHandle) -> bool` — consumer/integration operation.
- `func get_effect_duration_remaining(handle: GameplayEffectHandle) -> float` — consumer/integration operation.
- `func get_effect_turns_remaining(handle: GameplayEffectHandle) -> int` — consumer/integration operation.
- `func remove_effects_with_tag(tag: StringName) -> void` — consumer/integration operation.
- `func remove_effects_from_source(source_node: Node) -> void` — consumer/integration operation.
- `func get_active_effects() -> Array[ActiveGameplayEffect]` — live or mutable reading; inspect only.
- `func can_afford_cost(effect: GameplayEffect, effect_level: float = 1.0) -> bool` — consumer/integration operation.

### Ability / gameplay and tasks (25 methods)

Source: `addons/GAS_Engine/abilities/gameplay_ability.gd`.

- `func execute_cue(tag: StringName) -> void` — consumer/integration operation.
- `func activate_persistent_cue( tag: StringName, params: GameplayCueParams = null ) -> GameplayCueHandle` — consumer/integration operation.
- `func deactivate_persistent_cue(handle: GameplayCueHandle) -> bool` — consumer/integration operation.
- `func accepts_target(target_asc: AbilitySystemComponent) -> bool` — extension hook.
- `func apply_effect_to_targets( effect_res: GameplayEffect, target_data: GameplayAbilityTargetData ) -> GameplayTargetApplicationResult` — consumer/integration operation.
- `static func find_asc_on(node: Node) -> AbilitySystemComponent` — consumer/integration operation.
- `func get_cooldown_tags() -> Array[StringName]` — consumer/integration operation.
- `func get_cooldown_state() -> AbilityCooldownState` — consumer/integration operation.
- `func wait_delay(seconds: float) -> AbilityTaskWaitDelay` — consumer/integration operation.
- `func wait_input_pressed(input_slot: int = -1) -> AbilityTaskWaitInput` — consumer/integration operation.
- `func wait_input_released(input_slot: int = -1) -> AbilityTaskWaitInput` — consumer/integration operation.
- `func wait_gameplay_event(tag: StringName) -> AbilityTaskWaitGameplayEvent` — consumer/integration operation.
- `func wait_gameplay_events( tag: StringName, only_match_exact: bool = false, from_asc: AbilitySystemComponent = null ) -> AbilityTaskWaitGameplayEvent` — consumer/integration operation.
- `func wait_target_data() -> AbilityTaskWaitTargetData` — consumer/integration operation.
- `func submit_target_data(data: GameplayAbilityTargetData) -> void` — consumer/integration operation.
- `func aim_with(provider: GameplayTargetProvider) -> void` — consumer/integration operation.
- `func wait_overlap( area: Node, filter: GameplayTargetFilter = null ) -> AbilityTaskWaitOverlap` — consumer/integration operation.
- `func wait_velocity_change( direction: Vector3 = Vector3.ZERO, min_magnitude: float = 0.0 ) -> AbilityTaskWaitVelocityChange` — consumer/integration operation.
- `func wait_effect_applied_to_target( query: GameplayEffectQuery = null ) -> AbilityTaskWaitEffectAppliedToTarget` — consumer/integration operation.
- `func start_ability_state(state_name: StringName) -> AbilityTaskAbilityState` — consumer/integration operation.
- `func end_ability_state(state_name: StringName) -> int` — consumer/integration operation.
- `func cancel_ability_state(state_name: StringName) -> int` — consumer/integration operation.
- `func end_task(instance_name: StringName) -> int` — consumer/integration operation.
- `func cancel_task(instance_name: StringName) -> int` — consumer/integration operation.
- `func aiming_providers() -> Array[GameplayTargetProvider]` — live or mutable reading; inspect only.

### Ability / authored contract (12 methods)

Source: `addons/GAS_Engine/abilities/gameplay_ability_contract.gd`.

- `func get_activation_event() -> GameplayEventData` — live or mutable reading; inspect only.
- `func get_activation_target_data() -> GameplayAbilityTargetData` — live or mutable reading; inspect only.
- `func on_granted() -> void` — extension hook.
- `func on_removed() -> void` — extension hook.
- `func on_avatar_changed(_old_avatar: Node, _new_avatar: Node) -> void` — extension hook.
- `func should_respond_to_event(_event: GameplayEventData) -> bool` — extension hook.
- `func set_can_be_cancelled(value: bool) -> void` — consumer/integration operation.
- `func is_cancellable() -> bool` — consumer/integration operation.
- `func can_be_cancelled() -> bool` — consumer/integration operation.
- `func get_ability_level() -> float` — consumer/integration operation.
- `func get_input_id() -> int` — consumer/integration operation.
- `func get_ability_handle() -> GameplayAbilityHandle` — consumer/integration operation.

Signals:

- `signal ability_ended(was_cancelled: bool)`

### Ability / execution (8 methods)

Source: `addons/GAS_Engine/abilities/gameplay_ability_execution_api.gd`.

- `func try_activate(context: GameplayEffectContext = null) -> bool` — consumer/integration operation.
- `func is_lifecycle_busy() -> bool` — runtime/integration plumbing.
- `func is_ending_activation() -> bool` — runtime/integration plumbing.
- `func is_activation_current(expected: int) -> bool` — consumer/integration operation.
- `func activation_scope() -> GameplayAbilityActivationScope` — runtime/integration plumbing.
- `func abort_ability( reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ABORTED ) -> void` — consumer/integration operation.
- `func completed() -> void` — consumer/integration operation.
- `func end_ability( was_cancelled: bool = false, reason: GameplayAbilityTask.CancelReason = GameplayAbilityTask.CancelReason.ABILITY_ENDED ) -> void` — consumer/integration operation.

### Ability / commit (5 methods)

Source: `addons/GAS_Engine/abilities/gameplay_ability_commit_api.gd`.

- `func check_cost() -> AbilityCommitPreflight` — consumer/integration operation.
- `func check_cooldown() -> AbilityCommitPreflight` — consumer/integration operation.
- `func apply_cooldown( preflight: AbilityCommitPreflight, result: AbilityCommitResult ) -> bool` — consumer/integration operation.
- `func apply_cost(preflight: AbilityCommitPreflight, result: AbilityCommitResult) -> bool` — consumer/integration operation.
- `func commit_ability() -> AbilityCommitResult` — consumer/integration operation.

### Network runtime (25 methods)

Source: `addons/GAS_Engine/networking/gameplay_network_runtime.gd`.

- `func enable_strict_authority() -> bool` — consumer/integration operation.
- `func forget_peer(id: int) -> void` — consumer/integration operation.
- `func set_transport(value: GameplayNetTransport) -> void` — consumer/integration operation.
- `func begin_batch(atomic: bool = true) -> void` — consumer/integration operation.
- `func end_batch() -> bool` — consumer/integration operation.
- `func is_batching() -> bool` — consumer/integration operation.
- `func flush_deferred_batch() -> bool` — runtime/integration plumbing.
- `func publish(message: GameplayNetMessage) -> bool` — runtime/integration plumbing.
- `func can_publish(message: GameplayNetMessage) -> bool` — runtime/integration plumbing.
- `func receive_packet(packet: PackedByteArray, from_peer: int) -> bool` — runtime/integration plumbing.
- `func poll_network() -> void` — consumer/integration operation.
- `func attach( asc: AbilitySystemComponent, id: GameplayNetEntityId, owner_peer: int = GameplayNetRegistry.NO_PEER ) -> bool` — consumer/integration operation.
- `func detach(asc: AbilitySystemComponent) -> void` — consumer/integration operation.
- `func dispose() -> void` — consumer/integration operation.
- `func grant(id: GameplayNetEntityId, definition: Resource) -> bool` — consumer/integration operation.
- `func revoke(id: GameplayNetEntityId, definition: Resource) -> bool` — consumer/integration operation.
- `func start(asc: AbilitySystemComponent, definition: Resource) -> GameplayNetAuthority.Start` — consumer/integration operation.
- `func release(asc: AbilitySystemComponent, definition: Resource) -> bool` — consumer/integration operation.
- `func snapshot_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage` — consumer/integration operation.
- `func delta_for(id: GameplayNetEntityId, to_peer: int) -> GameplayNetMessage` — consumer/integration operation.
- `func send_target_data( id: GameplayNetEntityId, data: GameplayAbilityTargetData, activation: GameplayNetActivationId = null, key: GameplayPredictionKey = null ) -> GameplayNetMessage` — consumer/integration operation.
- `func send_generic_confirm(id: GameplayNetEntityId) -> GameplayNetMessage` — consumer/integration operation.
- `func send_generic_cancel(id: GameplayNetEntityId) -> GameplayNetMessage` — consumer/integration operation.
- `func send_gameplay_event( id: GameplayNetEntityId, event: GameplayEventData ) -> GameplayNetMessage` — compatibility convenience.
- `func send_input( id: GameplayNetEntityId, definition: Resource, input_id: int, pressed: bool ) -> GameplayNetMessage` — consumer/integration operation.


### GF-06–07 terminal and target ownership follow-up

Baseline CI #38 all lanes green; candidate 5815d8c4f1e0c9e917b21abdedfe7029ea2c8b77. Existing state/cue signatures remain unchanged. Terminal retirement refuses new tag holds, actor initialization and durable or replicated attribute mutation (typed INVALID_OPERATION), and creation of new cue playback. Teardown releases and removal publication remain legal until their existing lifecycle settles. Target hit getters return detached hit values; use target-data mutators rather than modifying a returned hit to change aim. Target-specific spec copies attach an independently copied aim to the already copied context, invoking each payload copy hook only once per application copy and retaining explicit refusal on failure. Native Node identity is deliberately not cloned. These changes do not guarantee recursive immutability of arbitrary extension code or direct internal-field access; live legacy views remain a documented compatibility boundary. New regressions require fresh CI.


### Detached observation API and payload extension contract

Candidate 20ac975c2a2005bc21d90076c66cf3257ed2549a, prior baseline CI #40 green. Three additive signatures: read_attribute(attribute_name: StringName) -> AttributeData.Reading; read_ability(handle: GameplayAbilityHandle) -> GameplayAbilitySpec.Reading; read_active_effect(handle: GameplayEffectHandle) -> ActiveGameplayEffect.Reading. Return null for a missing entry. Results contain detached scalars and copied arrays, and copied sealed identity handles where applicable. Do not use a reading to write runtime state; use existing typed ASC mutation methods. Existing get_attribute/get_ability_spec/get_active_effect remain live compatibility accessors. Use the new reading APIs in UI and inspection code. Custom payload create_application_copy must return a distinct value, not self, another original payload or an already returned payload in the same copy. Nested semantic independence remains the extension author's responsibility. Network wire aliases remain monotonic and stable for live retained handles; local hash keys are never wire IDs. Candidate requires fresh CI; previous 177-method catalogue is extended by three declarations, not replaced.


### GF residual consumer and built-in payload audit

Baseline CI #44 passed all four lanes. The external strict consumer now includes the three additive detached reading APIs, mutation of returned attribute/ability/effect observations and arrays, and repeated reads to detect storage aliasing. Existing live accessors remain compatibility boundaries, not mutation authority. GameplayHitContextPayload previously shared its mutable GameplayTargetHit value across application copies; copies now detach value fields while preserving valid native collider identity. Null remains null. Custom payload hooks still own their arbitrary nested semantic state; no claim of recursive isolation across opaque extension internals. Fresh exact-revision execution required.


CI #45 at e78b34c: isolated consumer and both Windows export configurations PASS with GF_PUBLIC_READINGS_OK=true (distribution artifact 16690254516). This verifies detached reading behavior from a real consumer, not every auxiliary public contract. The hit-payload GUT regression still requires execution because the Full Verifier stopped at the missing UID invariant; no blanket deep-copy guarantee for arbitrary custom payloads is claimed.


### GF strict extension and declaration acceptance

The external consumer now additionally exercises independently copied nested RefCounted payloads and explicit refusal of a payload returning itself. The existing distribution acceptance emits gf-api-inventory.json from the complete shipped script tree, including named inner classes, declaration locations, exact file hashes, public callable differences and internal/hook candidates. This is a lexical evidence surface, not proof of arbitrary third-party behavior. The controlled A/B evidence and fresh exact-revision CI are prerequisites to certification.


### GF-07 executed consumer and API inventory evidence (CI #48)

At product source `e1f8d0d9ac3307f4bd49e7fe6eefce730e3a0cbd`, distribution artifact 16693688975 confirms 444 shipped scripts and 2,756 lexical public callable declarations against 442 scripts and 2,734 declarations at pre-GF baseline: 22 additions and zero removed/changed callable declarations. Strict detached observations, nested custom payload independence, alias refusal, consumer and Windows export acceptance PASS. Full Verifier also PASS with 114,844 assertions. The only CI #48 failure is the relocated other/test review reference, corrected separately without product changes. Existing live compatibility accessors and arbitrary third-party mutable callback state remain explicit boundaries; neither the lexical inventory nor the finite consumer test proves all possible extension behavior. GF-08 independent consumer validation remains separate; GF-09/S7 final semantic certification is not asserted.

## Subsequent verification — 2026-12-14

This document records its original audit scope and findings; its historical measurements, dispositions and source references are not retroactively changed. The frozen GF-01–07 runtime at `89d8295` passed the four main CI lanes, and the independent OpenRPG host at `3a9fd2d` passed its automated GF-08 gate without modifying the addon. For current status, residual boundaries and exact evidence, use [Verification status](../verification-status.md) and the [master runtime backlog](runtime-forensic-backlog-2026-12-07.md). The historical audit is not a complete current API or production certification.
