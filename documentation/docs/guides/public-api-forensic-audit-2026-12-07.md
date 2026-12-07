# Public API forensic audit — 2026-12-07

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
