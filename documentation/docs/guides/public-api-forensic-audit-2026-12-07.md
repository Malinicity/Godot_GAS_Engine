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
