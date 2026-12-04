#!/usr/bin/env python3
"""Dependency checks for migrated hexagonal packages (not a full graph audit)."""
from __future__ import annotations

import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from lib.gdscript_lexing import mask_source  # noqa: E402

ADDON = Path(__file__).resolve().parents[3] / "addons" / "GAS_Engine"
IDENTIFIER = re.compile(r"\b[A-Za-z_]\w*\b")
CLASS_DECLARATION = re.compile(r"^class_name\s+(\w+)", re.M)
ENGINE_DEPENDENCIES = frozenset({
    "Node", "Node2D", "Node3D", "SceneTree", "Engine", "FileAccess",
    "DirAccess", "ProjectSettings", "ResourceLoader", "ResourceSaver",
    "EditorInterface", "MultiplayerAPI", "get_tree", "load", "preload",
})
APPLICATION_FORBIDDEN = ENGINE_DEPENDENCIES | frozenset({
    "AbilitySystemComponent", "AbilityRuntime", "AbilitySystemLocator",
    "GodotAbilityCommandTarget", "GodotGameplayEventDelivery",
    "GodotEffectChainDelivery", "GodotAttributePublication", "GameplayEffectRuntime",
    "GodotEffectLifecycleCommands", "GodotEffectOperations", "AbilityActivationGate",
    "GodotAbilityActivationPublication", "GameplayAbilityActivationResult",
})


def identifiers(source: str) -> set[str]:
    return set(IDENTIFIER.findall(mask_source(source)))


class HexagonalBoundaryTests(unittest.TestCase):
    def test_lexical_check_ignores_comments_and_literal_values(self) -> None:
        source = '# Node and FileAccess\nvar label: String = "SceneTree"\n'
        self.assertFalse(identifiers(source) & ENGINE_DEPENDENCIES)
        self.assertIn("Node", identifiers("var owner: Node"))

    def test_domain_has_no_outward_class_or_engine_dependencies(self) -> None:
        domain = ADDON / "domain"
        files = sorted(domain.rglob("*.gd"))
        self.assertTrue(files, "domain package missing")
        external: set[str] = set()
        for path in ADDON.rglob("*.gd"):
            if not path.is_relative_to(domain):
                external.update(CLASS_DECLARATION.findall(mask_source(path.read_text(encoding="utf-8"))))
        forbidden = external | ENGINE_DEPENDENCIES | {"Resource", "Object"}
        for path in files:
            with self.subTest(script=path.relative_to(ADDON)):
                found = identifiers(path.read_text(encoding="utf-8")) & forbidden
                self.assertFalse(found, f"outward domain dependency: {sorted(found)}")

    def test_migrated_application_avoids_concrete_scene_dependencies(self) -> None:
        application = ADDON / "application"
        files = sorted(application.rglob("*.gd"))
        self.assertTrue(files, "application package missing")
        for path in files:
            with self.subTest(script=path.relative_to(ADDON)):
                found = identifiers(path.read_text(encoding="utf-8")) & APPLICATION_FORBIDDEN
                self.assertFalse(found, f"concrete application dependency: {sorted(found)}")

    def test_migrated_collaborators_do_not_depend_on_owning_coordinator(self) -> None:
        boundaries = {
            "adapters/godot/abilities/ability_query_runtime.gd": "AbilityRuntime",
            "adapters/godot/abilities/ability_instancing_runtime.gd": "AbilityRuntime",
            "adapters/godot/abilities/ability_activation_policy_runtime.gd": "AbilityRuntime",
            "abilities/ability_lifecycle_runtime.gd": "AbilityRuntime",
            "adapters/godot/effects/gameplay_effect_inhibition_runtime.gd": "GameplayEffectRuntime",
            "effects/gameplay_effect_stacking_runtime.gd": "GameplayEffectRuntime",
            "adapters/godot/abilities/ability_tag_semantics_runtime.gd": "AbilityRuntime",
            "adapters/godot/abilities/ability_cooldown_runtime.gd": "AbilityRuntime",
            "adapters/godot/effects/gameplay_effect_handle_registry.gd": "GameplayEffectRuntime",
            "adapters/godot/effects/gameplay_effect_chain_runtime.gd": "GameplayEffectRuntime",
            "adapters/godot/cues/gameplay_cue_params_runtime.gd": "GameplayEffectRuntime",
            "adapters/godot/effects/gameplay_live_magnitude_registry.gd": "GameplayEffectRuntime",
        }
        for filename, coordinator in boundaries.items():
            with self.subTest(script=filename):
                source = (ADDON / filename).read_text(encoding="utf-8")
                self.assertNotIn(coordinator, identifiers(source))

    def test_activation_receipt_contains_no_scene_object_dependencies(self) -> None:
        for filename in (
            "application/abilities/gameplay_ability_activation_receipt.gd",
            "domain/abilities/gameplay_ability_handle.gd",
        ):
            source = (ADDON / filename).read_text(encoding="utf-8")
            forbidden = APPLICATION_FORBIDDEN | {"GameplayAbility", "WeakRef", "Object", "Resource", "instance_from_id"}
            self.assertFalse(identifiers(source) & forbidden, filename)

    def test_relocated_classes_are_in_their_own_physical_layer(self) -> None:
        # A relocation includes the UID. Do not leave a second class or a
        # dead script at the old path after reorganizing an implementation.
        relocations = {
            "attributes/attribute_evaluation_result.gd": "domain/attributes/attribute_evaluation_result.gd",
            "attributes/attribute_aggregate_validation_result.gd": "domain/attributes/attribute_aggregate_validation_result.gd",
            "attributes/attribute_mutation_result.gd": "domain/attributes/attribute_mutation_result.gd",
            "effects/attribute_capture_result.gd": "domain/attributes/attribute_capture_result.gd",
            "abilities/gameplay_ability_handle.gd": "domain/abilities/gameplay_ability_handle.gd",
            "abilities/ability_grant_validation_result.gd": "domain/abilities/ability_grant_validation_result.gd",
            "effects/gameplay_effect_handle.gd": "domain/effects/gameplay_effect_handle.gd",
            "magnitudes/gameplay_magnitude_result.gd": "domain/magnitudes/gameplay_magnitude_result.gd",
            "abilities/ability_commit_contract.gd": "adapters/godot/abilities/ability_commit_contract.gd",
            "effects/gameplay_effect_chain_runtime.gd": "adapters/godot/effects/gameplay_effect_chain_runtime.gd",
            "effects/gameplay_effect_requirement_dependencies.gd": "application/effects/gameplay_effect_requirement_dependencies.gd",
            "abilities/ability_instancing_runtime.gd": "adapters/godot/abilities/ability_instancing_runtime.gd",
            "abilities/ability_activation_policy_runtime.gd": "adapters/godot/abilities/ability_activation_policy_runtime.gd",
            "abilities/ability_query_runtime.gd": "adapters/godot/abilities/ability_query_runtime.gd",
            "abilities/ability_tag_semantics_runtime.gd": "adapters/godot/abilities/ability_tag_semantics_runtime.gd",
            "abilities/ability_cooldown_runtime.gd": "adapters/godot/abilities/ability_cooldown_runtime.gd",
            "abilities/ability_failure_tags.gd": "adapters/godot/abilities/ability_failure_tags.gd",
            "abilities/gameplay_ability_activation_result.gd": "adapters/godot/abilities/gameplay_ability_activation_result.gd",
            "effects/gameplay_effect_handle_registry.gd": "adapters/godot/effects/gameplay_effect_handle_registry.gd",
            "effects/gameplay_effect_inhibition_runtime.gd": "adapters/godot/effects/gameplay_effect_inhibition_runtime.gd",
            "effects/gameplay_live_magnitude_registry.gd": "adapters/godot/effects/gameplay_live_magnitude_registry.gd",
            "effects/gameplay_effect_mutations.gd": "adapters/godot/effects/gameplay_effect_mutations.gd",
            "effects/gameplay_effect_scheduler.gd": "adapters/godot/effects/gameplay_effect_scheduler.gd",
            "effects/gameplay_effect_refusal_log.gd": "adapters/godot/effects/gameplay_effect_refusal_log.gd",
            "effects/gameplay_effect_refusal_record.gd": "adapters/godot/effects/gameplay_effect_refusal_record.gd",
            "attributes/gameplay_attribute_rollback.gd": "adapters/godot/attributes/gameplay_attribute_rollback.gd",
            "cues/gameplay_cue_params_runtime.gd": "adapters/godot/cues/gameplay_cue_params_runtime.gd",
            "events/gameplay_event_runtime.gd": "adapters/godot/events/gameplay_event_runtime.gd",
            "attributes/gameplay_attribute_editor_property.gd": "editor/attributes/gameplay_attribute_editor_property.gd",
            "attributes/gameplay_attribute_inspector_plugin.gd": "editor/attributes/gameplay_attribute_inspector_plugin.gd",
            "gameplay_tag/gameplay_tag_query_editor_property.gd": "editor/tags/gameplay_tag_query_editor_property.gd",
            "gameplay_tag/gameplay_tag_query_inspector_plugin.gd": "editor/tags/gameplay_tag_query_inspector_plugin.gd",
            "gameplay_tag/gameplay_tag_query_edits.gd": "editor/tags/gameplay_tag_query_edits.gd",
        }
        for previous, current in relocations.items():
            with self.subTest(script=current):
                self.assertFalse((ADDON / previous).exists())
                self.assertFalse((ADDON / (previous + ".uid")).exists())
                self.assertTrue((ADDON / current).is_file())
                self.assertTrue((ADDON / (current + ".uid")).is_file())

    def test_application_does_not_import_relocated_adapters_or_editor_classes(self) -> None:
        outward: set[str] = set()
        for layer in ("adapters", "editor", "composition"):
            for path in (ADDON / layer).rglob("*.gd"):
                outward.update(CLASS_DECLARATION.findall(mask_source(path.read_text(encoding="utf-8"))))
        for path in (ADDON / "application").rglob("*.gd"):
            with self.subTest(script=path.relative_to(ADDON)):
                found = identifiers(path.read_text(encoding="utf-8")) & outward
                self.assertFalse(found, f"outward application dependency: {sorted(found)}")

    def test_inspector_implementations_are_not_runtime_feature_files(self) -> None:
        # These two historic paths are pinned by the sealed quality policy.
        pinned = {
            "gameplay_tag/gameplay_tag_editor_property.gd",
            "gameplay_tag/gameplay_tag_inspector_plugin.gd",
        }
        inspector = re.compile(r"\\bextends\\s+(?:EditorProperty|EditorInspectorPlugin|GASResourceInspectorPlugin)\\b")
        for path in ADDON.rglob("*.gd"):
            relative = path.relative_to(ADDON).as_posix()
            if relative.startswith("editor/") or relative in pinned:
                continue
            self.assertIsNone(inspector.search(mask_source(path.read_text(encoding="utf-8"))), relative)


    def test_runtime_collaborators_publish_scene_signals_only_through_adapters(self) -> None:
        collaborators = (
            "abilities/ability_lifecycle_runtime.gd",
            "abilities/gameplay_ability.gd",
            "components/ability_runtime.gd",
            "effects/gameplay_effect_runtime.gd",
            "effects/gameplay_effect_stacking_runtime.gd",
            "effects/gameplay_effect_purge_transaction.gd",
            "adapters/godot/effects/gameplay_effect_inhibition_runtime.gd",
            "adapters/godot/effects/gameplay_live_magnitude_registry.gd",
            "adapters/godot/godot_effect_operations.gd",
        )
        direct = re.compile(r"\bowner_asc\s*\.\s*\w+\s*\.\s*emit\s*\(")
        for filename in collaborators:
            with self.subTest(script=filename):
                source = (ADDON / filename).read_text(encoding="utf-8")
                self.assertIsNone(direct.search(mask_source(source)))


    def test_scheduler_and_rule_collaborators_do_not_address_scene_facade(self) -> None:
        for filename in (
            "adapters/godot/effects/gameplay_effect_scheduler.gd",
            "adapters/godot/effects/gameplay_effect_handle_registry.gd",
            "adapters/godot/ability_activation_gate.gd",
            "adapters/godot/abilities/ability_tag_semantics_runtime.gd",
            "adapters/godot/godot_effect_lifecycle_commands.gd",
        ):
            with self.subTest(script=filename):
                source = (ADDON / filename).read_text(encoding="utf-8")
                self.assertFalse(identifiers(source) & {"AbilitySystemComponent", "owner_asc"})
        scheduler = (ADDON / "adapters/godot/effects/gameplay_effect_scheduler.gd").read_text(encoding="utf-8")
        self.assertNotIn("GameplayEffectRuntime", identifiers(scheduler))


    def test_identity_allocation_and_purge_publication_have_inverted_dependencies(self) -> None:
        for filename in (
            "application/abilities/gameplay_ability_grant_registry.gd",
            "adapters/godot/effects/gameplay_effect_handle_registry.gd",
        ):
            source = (ADDON / filename).read_text(encoding="utf-8")
            names = identifiers(source)
            self.assertIn("GameplayEntityIdentitySequence", names)
            self.assertNotIn("_next_id", names)
            self.assertNotIn("_owner_identity", names)
        for filename in (
            "abilities/ability_lifecycle_runtime.gd",
            "effects/gameplay_effect_purge_transaction.gd",
        ):
            source = (ADDON / filename).read_text(encoding="utf-8")
            self.assertFalse(identifiers(source) & {
                "AbilitySystemComponent", "owner_asc", "GameplayEffectRuntime",
                "GodotAbilityActivationPublication", "GodotEffectPublication",
                "GodotAttributePublication",
            }, filename)


    def test_coordinators_do_not_address_concrete_scene_facades_or_output_adapters(self) -> None:
        for filename in (
            "components/ability_runtime.gd",
            "abilities/ability_lifecycle_runtime.gd",
            "effects/gameplay_effect_runtime.gd",
            "effects/gameplay_effect_stacking_runtime.gd",
            "adapters/godot/effects/gameplay_effect_inhibition_runtime.gd",
            "attributes/gameplay_attribute_runtime.gd",
        ):
            with self.subTest(script=filename):
                source = (ADDON / filename).read_text(encoding="utf-8")
                self.assertFalse(identifiers(source) & {
                    "AbilitySystemComponent", "owner_asc", "GodotEffectOperations",
                    "GodotEffectPublication", "GodotAttributePublication",
                    "GodotAbilityActivationPublication", "AbilityInstancingRuntime",
                })

    def test_network_and_cost_compatibility_wrappers_do_not_leak_into_port_use_cases(self) -> None:
        methods = (
            ("abilities/costs/gameplay_ability_cost_resolver.gd", "static func resolve_with("),
            ("networking/gameplay_prediction_operation.gd", "func reverse_with("),
        )
        for filename, start in methods:
            source = (ADDON / filename).read_text(encoding="utf-8")
            self.assertIn(start, source)
            self.assertNotIn("AbilitySystemComponent", identifiers(source.split(start, 1)[1]))
        source = (ADDON / "application/networking/gameplay_replication_use_case.gd").read_text(encoding="utf-8")
        self.assertIn("static func snapshot_from(", source)
        self.assertIn("static func apply_to(", source)
        self.assertFalse(identifiers(source) & {
            "AbilitySystemComponent", "GameplayAbilitySpec", "ActiveGameplayEffect",
            "GameplayNetRegistry", "GodotReplicationEntity", "GameplayAbility",
        })


    def test_evaluation_and_exchange_cases_do_not_traverse_scene_or_network_facades(self) -> None:
        for filename in (
            "application/effects/gameplay_capture_ledger.gd",
            "magnitudes/gameplay_attribute_based_magnitude.gd",
            "networking/gameplay_net_state_runtime.gd",
            "networking/gameplay_net_batch_runtime.gd",
            "abilities/tasks/ability_task_runtime.gd",
        ):
            with self.subTest(script=filename):
                source = (ADDON / filename).read_text(encoding="utf-8")
                self.assertFalse(identifiers(source) & {
                    "AbilitySystemComponent", "owner_asc", "GameplayNetworkRuntime",
                    "GodotNetExchange", "GodotEvaluationRead",
                })
        source = (ADDON / "effects/gameplay_effect_evaluator.gd").read_text(encoding="utf-8")
        body = source.split("static func _evaluate_inner(", 1)[1].split("static func can_afford(", 1)[0]
        self.assertFalse(identifiers(body) & {
            "AbilitySystemComponent", "owner_asc", "source_asc", "GodotEffectEvaluation",
        })

    def test_native_network_exchange_does_not_retain_network_runtime(self) -> None:
        source = (ADDON / "adapters/godot/godot_net_exchange.gd").read_text(encoding="utf-8")
        self.assertIn("var _runtime: WeakRef", source)
        self.assertNotRegex(mask_source(source), r"\bvar\s+\w+\s*:\s*GameplayNetworkRuntime\s*=\s*null")


    def test_network_commands_and_builtin_components_use_injected_capabilities(self) -> None:
        for filename in (
            "networking/gameplay_net_request_runtime.gd",
            "networking/gameplay_net_activation_runtime.gd",
            "effects/components/gameplay_effect_grant_abilities_component.gd",
            "effects/components/gameplay_effect_cancel_ability_tags_component.gd",
            "effects/components/gameplay_effect_target_tag_requirements_component.gd",
        ):
            with self.subTest(script=filename):
                names = identifiers((ADDON / filename).read_text(encoding="utf-8"))
                self.assertFalse(names & {
                    "AbilitySystemComponent", "AbilityRuntime", "GameplayNetworkRuntime",
                    "GameplayNetRegistry", "GodotNetCommand", "GodotNetActor",
                    "GodotEffectComponentTarget", "target_asc", "owner_asc",
                })

    def test_registration_ledger_has_no_native_object_bindings(self) -> None:
        source = (ADDON / "domain/networking/gameplay_net_registration_ledger.gd").read_text(encoding="utf-8")
        self.assertFalse(identifiers(source) & (ENGINE_DEPENDENCIES | {
            "AbilitySystemComponent", "GameplayNetRegistry", "Resource", "Object",
            "GameplayNetReplication", "get_instance_id",
        }))


    def test_full_class_graph_keeps_domain_transitively_inward(self) -> None:
        from hexagonal_dependency_report import graph_of
        graph = graph_of(ADDON)
        self.assertTrue(graph)
        for root in (path for path in graph if path.startswith("domain/")):
            with self.subTest(script=root):
                seen = {root}
                pending = [root]
                while pending:
                    current = pending.pop()
                    for following in graph[current] - seen:
                        self.assertTrue(following.startswith("domain/"), (root, current, following))
                        seen.add(following)
                        pending.append(following)


    def test_component_orchestration_uses_context_factory_not_scene_facade(self) -> None:
        source = (ADDON / "effects/gameplay_effect_component_runtime.gd").read_text(encoding="utf-8")
        names = identifiers(source)
        self.assertIn("GameplayEffectComponentContextPort", names)
        self.assertFalse(names & {
            "AbilitySystemComponent", "owner_asc", "target_asc", "source_asc",
            "GodotEffectComponentTarget", "GodotEffectComponentContexts",
        })

    def test_native_entity_bindings_do_not_use_object_ids_as_registration_tokens(self) -> None:
        registry = (ADDON / "networking/gameplay_net_registry.gd").read_text(encoding="utf-8")
        self.assertNotIn("get_instance_id", identifiers(registry))
        self.assertIn("_bindings.propose_token(asc)", registry)
        self.assertIn("_bindings.existing_token(asc)", registry)
        bindings = (ADDON / "adapters/godot/networking/godot_net_entity_bindings.gd").read_text(encoding="utf-8")
        self.assertIn("_next_token += 1", bindings)
        self.assertIn("var scene: WeakRef", bindings)
        self.assertIn("row.owner() == owner", bindings)

    def test_dependency_report_detects_class_and_literal_load_edges(self) -> None:
        from tempfile import TemporaryDirectory
        from hexagonal_dependency_report import graph_of, native_path
        with TemporaryDirectory() as directory:
            addon = Path(directory)
            for path in ("domain", "application", "adapters"):
                (addon / path).mkdir()
            (addon / "domain/value.gd").write_text(
                "class_name Value extends RefCounted\n# Native\n", encoding="utf-8")
            (addon / "application/use.gd").write_text(
                "class_name Use extends RefCounted\nvar value: Value\n"
                "const NativeScript = preload('res://addons/GAS_Engine/adapters/native.gd')\n",
                encoding="utf-8")
            (addon / "adapters/native.gd").write_text(
                "class_name Native extends RefCounted\n", encoding="utf-8")
            graph = graph_of(addon)
            self.assertEqual(graph["domain/value.gd"], set())
            self.assertEqual(graph["application/use.gd"],
                             {"domain/value.gd", "adapters/native.gd"})
            self.assertEqual(native_path(graph, "application/use.gd"),
                             ["application/use.gd", "adapters/native.gd"])


    def test_capture_reader_and_ledger_do_not_reach_native_boundaries(self) -> None:
        from hexagonal_dependency_report import graph_of, native_path
        graph = graph_of(ADDON)
        for path in (
            "application/ports/gameplay_attribute_read_port.gd",
            "application/effects/gameplay_capture_ledger.gd",
        ):
            self.assertIn(path, graph)
            self.assertEqual(native_path(graph, path), [], path)

    def test_remote_input_admission_uses_scalar_policy_and_exact_handle(self) -> None:
        source = (ADDON / "networking/gameplay_net_request_runtime.gd").read_text(encoding="utf-8")
        names = identifiers(source)
        self.assertIn("GameplayRemoteInputGrant", names)
        self.assertFalse(names & {"GameplayAbility", "GameplayAbilitySpec", "GameplayAbilityDefinitionSnapshot"})
        actor = (ADDON / "adapters/godot/godot_net_actor.gd").read_text(encoding="utf-8")
        self.assertIn("spec.definition.source_resource() != definition", actor)
        self.assertIn("_owner.get_ability_spec(handle)", actor)

    def test_effect_index_does_not_read_native_entity(self) -> None:
        source = (ADDON / "effects/gameplay_effect_active_index.gd").read_text(encoding="utf-8")
        self.assertFalse(identifiers(source) & {"AbilitySystemComponent", "source_asc"})
        self.assertIn("spec.source_identity()", source)


    def test_value_replication_event_and_evaluation_boundaries_are_transitively_inward(self) -> None:
        from hexagonal_dependency_report import graph_of, native_path
        graph = graph_of(ADDON)
        for path in (
            "application/networking/gameplay_replication_use_case.gd",
            "application/ports/gameplay_replication_entity_port.gd",
            "application/ports/gameplay_net_exchange_port.gd",
            "application/events/gameplay_event_dispatcher.gd",
            "application/ports/gameplay_event_dispatch_port.gd",
            "application/ports/gameplay_evaluation_read_port.gd",
            "application/ports/gameplay_prediction_reversal_port.gd",
        ):
            with self.subTest(script=path):
                self.assertIn(path, graph)
                self.assertEqual(native_path(graph, path), [], path)

    def test_native_replication_readings_and_event_sessions_do_not_leak_live_rows(self) -> None:
        replication = (ADDON / "application/ports/gameplay_replication_entity_port.gd").read_text(encoding="utf-8")
        self.assertFalse(identifiers(replication) & {"GameplayAbilitySpec", "ActiveGameplayEffect", "GameplayNetRegistry"})
        event = (ADDON / "application/ports/gameplay_event_dispatch_port.gd").read_text(encoding="utf-8")
        self.assertFalse(identifiers(event) & {"GameplayEventData", "GameplayAbilitySpec", "GameplayAbility", "Node"})
        adapter = (ADDON / "adapters/godot/godot_gameplay_event_delivery.gd").read_text(encoding="utf-8")
        self.assertIn("var session: DispatchSession = DispatchSession.new()", adapter)
        self.assertIn("session.specs.assign(specs)", adapter)
        self.assertIn("_selected[handle] = spec", adapter)


    def test_semantic_grants_timing_and_lifecycle_have_no_native_route(self) -> None:
        from hexagonal_dependency_report import graph_of, native_path
        graph = graph_of(ADDON)
        for path in (
            "domain/abilities/gameplay_ability_grant_state.gd",
            "application/abilities/gameplay_ability_grant_registry.gd",
            "domain/effects/gameplay_effect_timing_state.gd",
            "application/effects/gameplay_effect_timing_queries.gd",
            "application/ports/gameplay_effect_lifecycle_port.gd",
        ):
            with self.subTest(script=path):
                self.assertIn(path, graph)
                self.assertEqual(native_path(graph, path), [], path)

    def test_native_grants_and_effects_inherit_single_semantic_state(self) -> None:
        spec = (ADDON / "abilities/gameplay_ability_spec.gd").read_text(encoding="utf-8")
        active = (ADDON / "effects/active_gameplay_effect.gd").read_text(encoding="utf-8")
        self.assertIn("extends GameplayAbilityGrantState", spec)
        self.assertIn("extends GameplayEffectTimingState", active)
        self.assertNotRegex(mask_source(spec), r"\bvar\s+(?:active_count|input_id|pending_remove|handle)\s*:")
        self.assertNotRegex(mask_source(active), r"\bvar\s+(?:time_remaining|state_attached|granted_tags)\s*:")
        commands = (ADDON / "adapters/godot/godot_effect_lifecycle_commands.gd").read_text(encoding="utf-8")
        self.assertIn("runtime.handles.resolve(handle)", commands)


    def test_commit_chain_and_pricing_semantics_have_no_native_route(self) -> None:
        from hexagonal_dependency_report import graph_of, native_path
        graph = graph_of(ADDON)
        for path in (
            "domain/abilities/gameplay_commit_rules.gd",
            "domain/abilities/gameplay_cost_math.gd",
            "domain/attributes/gameplay_cost_reference_reading.gd",
            "application/effects/gameplay_effect_chain_use_case.gd",
            "application/ports/gameplay_effect_chain_port.gd",
            "application/ports/gameplay_cost_pricing_port.gd",
        ):
            with self.subTest(script=path):
                self.assertIn(path, graph)
                self.assertEqual(native_path(graph, path), [], path)

    def test_chain_and_cost_native_materialization_remain_outside_application(self) -> None:
        bridge = (ADDON / "adapters/godot/effects/gameplay_effect_chain_runtime.gd").read_text(encoding="utf-8")
        self.assertIn("GameplayEffectChainUseCase.run(session)", bridge)
        self.assertIn("var session: ChainSession = ChainSession.new()", bridge)
        self.assertIn("bridge.delivery.submit(bridge._build_child(child, parent))", bridge)
        resolver = (ADDON / "abilities/costs/gameplay_ability_cost_resolver.gd").read_text(encoding="utf-8")
        self.assertIn("GameplayCostMath.price(", resolver)
        self.assertIn("pricing.can_afford(resolved.absolute_effect)", resolver)
        self.assertEqual(resolver.count("resolved.absolute_effect = _build_effect("), 1)
        pricing = (ADDON / "application/ports/gameplay_cost_pricing_port.gd").read_text(encoding="utf-8")
        self.assertFalse(identifiers(pricing) & {"GameplayEffect", "AttributeData", "GameplayAttributeRef"})
