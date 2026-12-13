#!/usr/bin/env python3
"""Source-bound S6 review packets and public-facade continuity evidence.

A similarity score is not semantic equivalence. Only explicitly reviewed
source families receive a disposition; everything else stays open.
"""
from __future__ import annotations

import hashlib
import json
import re
import subprocess
from collections import Counter
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ADDON = "addons/GAS_Engine/"
REVIEWED = "2d2518ce905888ea2315058256b255dd99af1a7a"
BEFORE_SPLIT = "c61d33eb96a79a2fe458bfa1d065586b58b94a2b"
LOCATION = re.compile(r"^(.+):(\d+)-(\d+):(.+)$")
MEMBER = re.compile(r"(?m)^(?:@\w+(?:\([^\n]*\))?\s+)*(?:static\s+)?(?:func|signal|enum|class|const|var)\s+([A-Za-z_]\w*)\b")

# These are exact member families inspected at REVIEWED. Every pair inside
# one family retains separate typed contracts for the stated reason.
FAMILIES = (
    ("abilities/tasks/ability_task_factory.gd",
     ("wait_attribute_threshold", "wait_attribute_ratio_threshold", "wait_tag_query",
      "wait_gameplay_effect_applied", "wait_ability_commit", "play_animation_and_wait",
      "network_sync_point"),
     "Factory ownership is already shared via _own; task types, inputs, events and results differ."),
    ("debug/gas_debug_channel.gd",
     ("_on_ability_committed", "_on_ability_refused", "_on_effect_refused", "_on_effect_removed"),
     "Trace publication is shared; kinds, subject identity and status enum vocabularies differ."),
    ("editor/effects/gameplay_effect_document.gd",
     ("set_modifier_attribute", "set_modifier_operation", "add_modifier", "add_cue"),
     "Different authored resources and mutation targets; attribute edits synchronize the legacy name."),
    ("editor/effects/gameplay_effect_editor.gd", ("_component_rows", "_cue_rows"),
     "Shared removable widget; different component and cue schemas and removal destinations."),
    ("utilities/gdscript_source.gd", ("write", "_store", "_swap_in"),
     "Distinct transactional staging, read-back and rename phases with different failure cleanup."),
    ("gameplay_tag/gameplay_tag_query.gd", ("matches_tags", "validate"),
     "Evaluation and validation have separate traversal contracts and result types."),
    ("adapters/godot/effects/gameplay_effect_mutations.gd", ("set_level", "update_set_by_caller"),
     "Different admissibility and state mutations; recomposition is already shared."),
    ("adapters/godot/abilities/ability_activation_policy_runtime.gd",
     ("_declares_trigger", "_present_trigger_satisfied"),
     "Acquisition checks the event tag; level triggers check current runtime membership."),
    ("adapters/godot/abilities/ability_query_runtime.gd", ("blocked_externally", "specs_matching"),
     "Existential block over external queries versus ordered result projection over grants."),
    ("networking/gameplay_net_request_runtime.gd", ("target_data", "gameplay_event"),
     "Aim carries activation/prediction identity; event carries its distinct encoded payload."),
    ("animation/gameplay_animation_surface.gd", ("play", "halt"),
     "Start admission and stop lifetime checks differ; both dispatch to typed animation surfaces."),
)
CROSS = (
    ("cues/gameplay_cue_generator.gd", "_body_of", "gameplay_tag/gameplay_tag_generator.gd",
     "_body_of", "Cue parser checks a full declaration boundary; tag parser uses a prefix. Unification requires parser regression tests, not a blind merge."),
)
CROSS_GROUPS = (
    ((
        ("abilities/tasks/ability_task_network_sync_point.gd", "create"),
        ("abilities/tasks/ability_task_play_animation_and_wait.gd", "create"),
        ("abilities/tasks/ability_task_root_motion.gd", "create"),
        ("abilities/tasks/ability_task_visualize_targeting.gd", "create"),
        ("abilities/tasks/ability_task_wait_velocity_change.gd", "create"),
        ("abilities/tasks/ability_task_spawn_actor.gd", "create"),
        ("abilities/tasks/ability_task_wait_state.gd", "create"),
        ("abilities/tasks/ability_task_wait_gameplay_effect_applied.gd", "create"),
        ("abilities/tasks/ability_task_wait_tag_query.gd", "create"),
    ), "Constructors bind different typed task inputs: prediction key, animation, movement, provider, velocity, scene, callable, effect query and tag query. Ownership is handled by the task factory."),
    ((
        ("abilities/gameplay_ability.gd", "wait_gameplay_events"),
        ("abilities/tasks/ability_task_factory.gd", "wait_ability_commit"),
        ("abilities/tasks/ability_task_factory.gd", "wait_tag_query"),
        ("abilities/tasks/ability_task_factory.gd", "wait_gameplay_effect_applied"),
        ("abilities/tasks/ability_task_factory.gd", "network_sync_point"),
        ("networking/gameplay_net_replication.gd", "snapshot_from"),
    ), "Typed task registration delegates ownership, while network projection delegates recipient-filtered state. Parameters and return contracts differ."),
    ((
        ("abilities/costs/gameplay_resolved_cost_entry.gd", "<file>"),
        ("targeting/gameplay_raycast_request_2d.gd", "<file>"),
        ("targeting/gameplay_raycast_request_3d.gd", "<file>"),
    ), "Resolved cost arithmetic record versus dimension-specific ray endpoints and collision request. Different typed fields and use sites."),
    ((
        ("cooldowns/ability_cooldown_state.gd", "<file>"),
        ("targeting/gameplay_overlap_request_2d.gd", "<file>"),
        ("targeting/gameplay_overlap_request_3d.gd", "<file>"),
    ), "Cooldown readout tracks duration/turns/tags; overlap requests track geometric center, radius and collision filters in distinct dimensions."),
    ((
        ("cues/notifies/gameplay_cue_placement.gd", "<file>"),
        ("integrations/dialogic/dialogic_gas_command.gd", "<file>"),
    ), "Authored placement Resource controls transform placement; Dialogic command carries event/tag operations."),
    ((
        ("effects/components/gameplay_effect_grant_abilities_state.gd", "<file>"),
        ("integrations/gloot/gloot_gas_equipment_receipt.gd", "<file>"),
    ), "Prepared grant transaction state versus applied equipment receipt; their ownership and lifecycle differ."),
    ((
        ("debug/gas_debug_page.gd", "row_of"),
        ("networking/gameplay_prediction_operation.gd", "tag"),
    ), "Debug UI cells and notable marker versus prediction compensation record with old/new tag counts."),
    ((
        ("editor/tags/gameplay_tag_query_editor_property.gd", "_row_of"),
        ("integrations/quest_system/quest_system_gas_bridge.gd", "_quest_id_of"),
    ), "Tree metadata lookup yields a typed row or null; quest property lookup yields a checked integer or zero."),
    ((
        ("effects/gameplay_effect_component_runtime.gd", "prepare_all"),
        ("targeting/gameplay_targeting_service.gd", "raycast_2d"),
        ("targeting/gameplay_targeting_service.gd", "raycast_3d"),
    ), "Component preparation handles absent spec/session and typed effects; raycasts use distinct physics world/query types, sharing hit handling."),
    ((
        ("gameplay_tag/gameplay_tag_inspector_plugin.gd", "_matches_one"),
        ("magnitudes/gameplay_attribute_based_magnitude.gd", "_reading"),
    ), "Text filtering dispatches prefix/suffix/contains; magnitude calculation dispatches typed capture results."),
    ((
        ("abilities/gameplay_ability.gd", "accepts_target"),
        ("adapters/godot/ability_activation_gate.gd", "source_gate_error"),
    ), "Target checks live target tags required-first and returns bool; source gate checks event snapshot blocked-first and returns a failure code."),
    ((
        ("adapters/godot/godot_replication_entity.gd", "_capture_reading"),
        ("networking/gameplay_event_translator.gd", "from_wire"),
    ), "Atomic replication capture records storage and revisions; event translation resolves network identities and copies tags."),
    ((
        ("adapters/godot/events/gameplay_event_runtime.gd", "dispatch"),
        ("attributes/gameplay_attribute_index.gd", "storage"),
        ("effects/active_gameplay_effect.gd", "has_requirements"),
    ), "Event delivery ledger, indexed attribute storage fallback, and effect definition query dependencies are different contracts."),
)

RUN10_REVIEWED = "33097207cf20f9f070e40618629c2bea145ad634"
RUN10_GROUPS = (
    ((
        ("abilities/tasks/ability_task_network_sync_point.gd", "create"),
        ("effects/gameplay_effect_application_result.gd", "failure"),
        ("abilities/tasks/ability_task_wait_gameplay_event.gd", "create"),
        ("abilities/gameplay_ability_event_trigger.gd", "for_tag"),
        ("domain/effects/gameplay_effect_clock_rules.gd", "_init"),
    ), "Prediction sync, event subscription, event-query construction, effect failure and clock-policy initialization have different typed fields and lifetimes."),
    ((
        ("abilities/tasks/ability_task_spawn_actor.gd", "create"),
        ("abilities/tasks/ability_task_wait_state.gd", "create"),
        ("abilities/tasks/ability_task_play_animation_and_wait.gd", "create"),
        ("abilities/tasks/ability_task_root_motion.gd", "create"),
        ("abilities/tasks/ability_task_visualize_targeting.gd", "create"),
        ("abilities/tasks/ability_task_wait_velocity_change.gd", "create"),
        ("effects/gameplay_effect_purge_transaction.gd", "open"),
        ("networking/gameplay_prediction_operation.gd", "_of"),
        ("effects/components/gameplay_effect_component_validation_result.gd", "invalid"),
    ), "Task construction binds scenes, callables, animation, motion or targeting; purge owns reversible registries, prediction owns operation identity and delta, validation owns component refusal."),
    ((
        ("abilities/tasks/ability_task_wait_gameplay_effect_applied.gd", "create"),
        ("abilities/tasks/ability_task_wait_tag_query.gd", "create"),
        ("abilities/tasks/ability_task_wait_ability_commit.gd", "create"),
        ("attributes/gameplay_attribute_dependency_plan.gd", "_write_for"),
    ), "Typed task queries/handles select notifications; staged attribute mutation carries storage revision, committed/requested base and execute data."),
    ((
        ("debug/gas_debug_page_effects.gd", "rows"),
        ("debug/gas_debug_page_tags.gd", "rows"),
    ), "Effect rows show stacks, seconds, turns and inhibition; tag rows show direct/family counts; common row builder already shared."),
    ((
        ("adapters/godot/abilities/ability_query_runtime.gd", "blocked_externally"),
        ("adapters/godot/abilities/ability_query_runtime.gd", "specs_matching"),
        ("integrations/gloot/gloot_gas_equipment_catalog.gd", "is_valid"),
        ("networking/gameplay_prediction_key.gd", "depends_on"),
    ), "External block and spec projection query effective tags, equipment catalog validates unique prototypes, prediction dependency inspects causal keys."),
    ((
        ("abilities/tasks/ability_task_wait_attribute_threshold.gd", "create"),
        ("application/abilities/gameplay_ingress_ledger.gd", "reserve"),
    ), "Threshold task binds an attribute and comparison; ledger allocates causal identity, parent and entity."),
    ((
        ("adapters/godot/godot_ability_command_target.gd", "send_self_event"),
        ("attributes/gameplay_attribute_evaluation.gd", "_compose_from"),
        ("adapters/godot/godot_prediction_reversal.gd", "restore_attribute"),
    ), "Command dispatch constructs gameplay event; evaluation folds attribute contributions; reversal restores guarded attribute state."),
    ((
        ("editor/effects/gameplay_effect_document.gd", "add_modifier"),
        ("editor/effects/gameplay_effect_document.gd", "add_cue"),
        ("networking/gameplay_net_request_runtime.gd", "target_data"),
        ("networking/gameplay_net_request_runtime.gd", "gameplay_event"),
        ("adapters/godot/attributes/gameplay_attribute_rollback.gd", "capture_storage"),
    ), "Editor mutates authored resources and signals changes; requests publish encoded aim or event; rollback captures storage identity and revisions."),
    ((
        ("editor/debugger/gas_runtime_debugger_panel.gd", "_build"),
        ("gameplay_tag/gameplay_tag_editor_property.gd", "_build_body"),
        ("editor/tags/gameplay_tag_query_editor_property.gd", "_build_body"),
        ("gameplay_tag/gameplay_tag_editor_property.gd", "_init"),
    ), "Debugger entity selection, tag search and editable query tree have distinct widget hierarchy and signal wiring."),
    ((
        ("components/ability_system_component/ability_system_component.gd", "give_ability_and_activate_once"),
        ("effects/gameplay_effect_evaluation_stages.gd", "_composed_execution_base"),
    ), "Grant/activate facade checks entity admission; execution fold stages arithmetic and errors."),
    ((
        ("networking/gameplay_prediction_journal.gd", "accept"),
        ("networking/wire/gameplay_net_bit_reader.gd", "read_names"),
    ), "Journal accepts and retires predicted operations; bit reader decodes a bounded list and clears on failure."),
    ((
        ("adapters/godot/godot_net_exchange.gd", "refuse_state"),
        ("editor/tags/gameplay_tag_query_editor_property.gd", "_on_row_button"),
    ), "Network refusal dispatches protocol reasons, editor callback dispatches row mutations."),
    ((
        ("abilities/tasks/ability_task_repeat.gd", "create"),
        ("adapters/godot/godot_gameplay_event_delivery.gd", "open_dispatch"),
    ), "Repeat configures interval and repetition; dispatch session owns delivery generation, event and grant snapshot."),
    ((
        ("application/abilities/gameplay_ability_activation_receipt.gd", "_init"),
        ("domain/networking/gameplay_remote_input_grant.gd", "_init"),
    ), "Activation receipt carries status and execution identity; remote input grant captures slot and security flags."),
    ((
        ("abilities/ability_commit_preflight.gd", "as_commit_status"),
        ("effects/gameplay_effect_evaluation_stages.gd", "_translate_magnitude_status"),
        ("magnitudes/gameplay_attribute_based_magnitude.gd", "_translate"),
    ), "Different source/destination enums and failure fallbacks; a single untyped translator would erase semantic contracts."),
    ((
        ("abilities/gameplay_ability.gd", "wait_gameplay_events"),
        ("abilities/tasks/ability_task_factory.gd", "play_animation_and_wait"),
        ("networking/gameplay_net_replication.gd", "snapshot_from"),
    ), "Typed wait registration shares task ownership, replication delegates recipient projection, return contracts differ."),
    ((
        ("abilities/tasks/ability_task_wait_effect_applied_to_target.gd", "_on_applied"),
        ("abilities/tasks/ability_task_wait_overlap.gd", "_on_entered"),
        ("abilities/tasks/gameplay_ability_task.gd", "succeed"),
    ), "Effect and overlap handlers filter different event payloads; succeed enforces activation scope and terminal publication."),
    ((
        ("editor/authoring/gameplay_effect_asset.gd", "missing_fields"),
        ("gameplay_tag/gameplay_tag_generator.gd", "comments_in_file"),
    ), "Property reflection validates authored fields; comment parser maps tag to authored text."),
    ((
        ("adapters/godot/abilities/ability_instancing_runtime.gd", "instance_for_activation"),
        ("gameplay_tag/gameplay_tag_query.gd", "same_definition"),
    ), "Instance creation and adoption checks native lifecycle; query equivalence validates and compares expression trees."),
)

FACADES = {
    "abilities/gameplay_ability.gd": ("abilities/gameplay_ability_contract.gd",
        "abilities/gameplay_ability_commit_api.gd", "abilities/gameplay_ability_execution_api.gd"),
    "effects/gameplay_effect_spec.gd": ("effects/gameplay_effect_spec_state.gd",),
    "components/ability_runtime.gd": ("components/ability_runtime_grants.gd",),
    "effects/gameplay_effect_evaluator.gd": ("effects/gameplay_effect_evaluation_stages.gd",),
    "attributes/gameplay_attribute_runtime.gd": ("attributes/gameplay_attribute_evaluation.gd",),
    "managers/gameplay_cue_manager.gd": ("managers/gameplay_cue_pool.gd",),
    "networking/gameplay_network_runtime.gd": ("networking/gameplay_network_receive_api.gd",),
}


def source_at(revision: str, path: str) -> str:
    return subprocess.check_output(["git", "show", revision + ":" + path], cwd=ROOT, encoding="utf-8")


def stable_sources() -> set[str]:
    candidates = {ADDON + path for path, _, _ in FAMILIES}
    for left, _, right, _, _ in CROSS:
        candidates.update((ADDON + left, ADDON + right))
    for members, _ in CROSS_GROUPS:
        candidates.update(ADDON + path for path, _ in members)
    return {path for path in candidates
            if (ROOT / path).read_text(encoding="utf-8") == source_at(REVIEWED, path)}


def run10_stable_sources() -> set[str]:
    candidates = {ADDON + path for members, _ in RUN10_GROUPS for path, _ in members}
    return {path for path in candidates
            if (ROOT / path).read_text(encoding="utf-8") == source_at(RUN10_REVIEWED, path)}


def disposition(left: dict, right: dict, stable: set[str], run10_stable: set[str]) -> tuple[str, str]:
    if left["path"] in run10_stable and right["path"] in run10_stable:
        for members, reason in RUN10_GROUPS:
            identities = {(ADDON + path, member) for path, member in members}
            if {(left["path"], left["member"]), (right["path"], right["member"])} <= identities:
                return "retain_distinct_contract", reason
    if left["path"] not in stable or right["path"] not in stable:
        return "requires_review", "Source family not adjudicated at this exact revision."
    for path, names, reason in FAMILIES:
        if left["path"] == right["path"] == ADDON + path:
            if left["member"] in names and right["member"] in names:
                return "retain_distinct_contract", reason
    for lp, lm, rp, rm, reason in CROSS:
        identities = {(left["path"], left["member"]), (right["path"], right["member"])}
        if identities == {(ADDON + lp, lm), (ADDON + rp, rm)}:
            return "investigate_shared_parser", reason
    for members, reason in CROSS_GROUPS:
        identities = {(ADDON + path, member) for path, member in members}
        if {(left["path"], left["member"]), (right["path"], right["member"])} <= identities:
            return "retain_distinct_contract", reason
    return "requires_review", "No explicit source-reviewed disposition."


@lru_cache(maxsize=1)
def pair_review_batches() -> list[dict]:
    path = Path(__file__).with_name("s6_pair_dispositions.json")
    batches = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(batches, list) or not batches:
        raise ValueError("Missing pair review batches")
    revisions = set()
    for batch in batches:
        revision, reasons = batch["baseline"], batch["reasons"]
        if not re.fullmatch(r"[a-f0-9]{40}", revision) or revision in revisions:
            raise ValueError("Invalid or repeated review revision")
        revisions.add(revision)
        if not isinstance(reasons, dict) or not reasons or any(
            not re.fullmatch(r"[a-f0-9]{24}", key) or not isinstance(reason, str) or not reason.strip()
            for key, reason in reasons.items()
        ):
            raise ValueError("Invalid pair disposition data")
    return batches


@lru_cache(maxsize=None)
def reviewed_source_unchanged(revision: str, path: str, blob: str | None = None) -> bool:
    if blob is not None:
        if not re.fullmatch(r"[a-f0-9]{40}", blob):
            raise ValueError("Invalid exact reviewed source blob")
        reviewed = subprocess.check_output(["git", "cat-file", "blob", blob], cwd=ROOT, encoding="utf-8")
    else:
        reviewed = source_at(revision, path)
    return (ROOT / path).read_text(encoding="utf-8") == reviewed


def reviewed_manifest_source(manifest: dict, path: str) -> bool:
    return reviewed_source_unchanged(manifest["baseline"], path, manifest.get("source_blobs", {}).get(path))


def exact_pair_disposition(left: dict, right: dict) -> tuple[str, str] | None:
    identities = sorted(unit["path"] + ":" + unit["member"] + ":" + unit["sha256"]
                        for unit in (left, right))
    key = hashlib.sha256("\n".join(identities).encode()).hexdigest()[:24]
    for batch in reversed(pair_review_batches()):
        reason = batch["reasons"].get(key)
        if reason is None or not all(reviewed_manifest_source(batch, unit["path"]) for unit in (left, right)):
            continue
        if reason.startswith("INVESTIGATE:"):
            return "investigate_shared_contract", reason
        return "retain_distinct_contract", reason
    return None


def read_source_unit(identity: str, cached: dict) -> dict:
    match = LOCATION.fullmatch(identity)
    if match is None:
        raise ValueError("Unresolved code unit: " + identity)
    path, start, end, member = match.groups()
    if path not in cached:
        cached[path] = (ROOT / path).read_text(encoding="utf-8").splitlines()
    lines = cached[path]
    if not 1 <= int(start) <= int(end) <= len(lines):
        raise ValueError("Invalid unit range: " + identity)
    source = "\n".join(lines[int(start) - 1:int(end)])
    return {"path": path, "member": member, "source": source,
            "sha256": hashlib.sha256(source.encode()).hexdigest()}


def behavioral_packets(findings: list[dict], output: Path) -> dict:
    stable = stable_sources()
    run10_stable = run10_stable_sources()
    units = {}
    pairs = []
    cached = {}
    for finding in findings:
        if finding["kind"] != "behavioral" or finding["scope"] != "runtime/runtime":
            continue
        for key in ("left", "right"):
            identity = finding[key]
            if identity in units:
                continue
            units[identity] = read_source_unit(identity, cached)
        left, right = units[finding["left"]], units[finding["right"]]
        reviewed = exact_pair_disposition(left, right)
        status, reason = reviewed if reviewed is not None else disposition(left, right, stable, run10_stable)
        pairs.append({"left": finding["left"], "right": finding["right"],
                      "score": finding["score"], "disposition": status, "reason": reason})
    counts = dict(Counter(pair["disposition"] for pair in pairs))
    output.write_text(json.dumps({"review_baseline": REVIEWED, "additional_review_baseline": RUN10_REVIEWED, "pair_review_baseline": pair_review_batches()[0]["baseline"], "latest_pair_review_baseline": pair_review_batches()[-1]["baseline"], "units": units, "pairs": pairs,
                                  "counts": counts}, indent=2) + "\n", encoding="utf-8")
    return {"pairs": len(pairs), "units": len(units), "counts": counts,
            "complete": all(pair["disposition"] == "retain_distinct_contract" for pair in pairs)}


def method_headers(source: str) -> dict[str, str]:
    """Compare all top-level method signatures, including static/private."""
    lines = source.splitlines()
    headers = {}
    index = 0
    while index < len(lines):
        match = re.match(r"^(?:static )?func\s+(\w+)\(", lines[index])
        if match:
            header = lines[index]
            while not header.rstrip().endswith(":") and index + 1 < len(lines):
                index += 1
                header += "\n" + lines[index]
            for alias, public in (
                ("GameplayAbilityContract.", "GameplayAbility."),
                ("AbilityRuntimeGrants.", "AbilityRuntime."),
                ("GameplayEffectEvaluationStages.", "GameplayEffectEvaluator."),
            ):
                header = header.replace(alias, public)
            headers[match.group(1)] = re.sub(r"\s+", "", header)
        index += 1
    return headers


def authored_declaration_lines(source: str) -> list[str]:
    """Lexical export annotations/defaults and top-level signal lines."""
    rows = []
    for line in source.splitlines():
        if not line.startswith(("@export", "signal ")):
            continue
        for alias, public in (
            ("GameplayAbilityContract.", "GameplayAbility."),
            ("AbilityRuntimeGrants.", "AbilityRuntime."),
            ("GameplayEffectEvaluationStages.", "GameplayEffectEvaluator."),
        ):
            line = line.replace(alias, public)
        rows.append(re.sub(r"\s+", "", line))
    return sorted(rows)


def facade_inventory() -> dict:
    rows = []
    faults = []
    for facade, facets in FACADES.items():
        path = ADDON + facade
        old = source_at(BEFORE_SPLIT, path)
        current = (ROOT / path).read_text(encoding="utf-8")
        inherited = "\n".join((ROOT / (ADDON + name)).read_text(encoding="utf-8") for name in facets)
        prior_members = {name for name in MEMBER.findall(old) if not name.startswith("_")}
        now_members = set(MEMBER.findall(current + "\n" + inherited))
        missing = sorted(prior_members - now_members)
        same_uid = (ROOT / (path + ".uid")).read_text(encoding="utf-8") == source_at(BEFORE_SPLIT, path + ".uid")
        old_class = re.search(r"(?m)^class_name\s+(\w+)", old)
        new_class = re.search(r"(?m)^class_name\s+(\w+)", current)
        same_class = (old_class.group(1) if old_class else None) == (new_class.group(1) if new_class else None)
        previous_headers = method_headers(old)
        current_headers = method_headers(current + "\n" + inherited)
        changed_signatures = sorted(name for name, signature in previous_headers.items()
                                    if current_headers.get(name) != signature)
        previous_authored = authored_declaration_lines(old)
        current_authored = authored_declaration_lines(current + "\n" + inherited)
        same_authored = previous_authored == current_authored
        if missing or changed_signatures or not same_uid or not same_class or not same_authored:
            faults.append(path)
        rows.append({"path": path, "members_checked": len(prior_members), "missing": missing,
                     "same_uid": same_uid, "same_class": same_class,
                     "methods_checked": len(previous_headers), "changed_signatures": changed_signatures,
                     "authored_lines_checked": len(previous_authored), "same_authored_lines": same_authored})
    return {"baseline": BEFORE_SPLIT, "rows": rows, "faults": faults,
            "scope": "declaration names, lexical method signatures, class identity and script UID; exported metadata and behavior require consumer/GUT evidence"}
