"""Transitive dependency and semantic contract tests."""
from __future__ import annotations

import unittest
from pathlib import Path

from test_hexagonal_boundaries import ADDON, ENGINE_DEPENDENCIES, identifiers, mask_source


class HexagonalTransitiveTests(unittest.TestCase):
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
        self.assertIn("spec.stack_identity()", source)
        spec = (ADDON / "effects/gameplay_effect_spec.gd").read_text(encoding="utf-8")
        self.assertIn("source_identity()", spec.split("func stack_identity()", 1)[1])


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
        self.assertIn("extends GameplayEffectIndexedRow", active)
        indexed = (ADDON / "domain/effects/gameplay_effect_indexed_row.gd").read_text(encoding="utf-8")
        self.assertIn("extends GameplayEffectTimingState", indexed)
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
        submit = bridge.split("\tfunc submit(index: int) -> void:", 1)[1].split("\n\n", 1)[0]
        self.assertRegex(
            submit,
            r"var materialized: GameplayEffectSpec = bridge\._build_child\(child, parent\)\n"
            r"\t\t\tif is_available\(\):\n\t\t\t\tbridge\.delivery\.submit\(materialized\)",
        )
        self.assertIn("bridge.delivery.accepts_generation(epoch)", bridge)
        resolver = (ADDON / "abilities/costs/gameplay_ability_cost_resolver.gd").read_text(encoding="utf-8")
        self.assertIn("GameplayCostMath.price(", resolver)
        self.assertIn("pricing.can_afford(resolved.absolute_effect)", resolver)
        self.assertEqual(resolver.count("resolved.absolute_effect = _build_effect("), 1)
        pricing = (ADDON / "application/ports/gameplay_cost_pricing_port.gd").read_text(encoding="utf-8")
        self.assertFalse(identifiers(pricing) & {"GameplayEffect", "AttributeData", "GameplayAttributeRef"})


    def test_effect_membership_requirement_and_publication_contracts_are_inward(self) -> None:
        from hexagonal_dependency_report import graph_of, native_path
        graph = graph_of(ADDON)
        for path in (
            "domain/effects/gameplay_effect_indexed_row.gd",
            "application/effects/gameplay_effect_membership.gd",
            "application/effects/gameplay_effect_membership_index.gd",
            "application/effects/gameplay_effect_requirement_dependencies.gd",
            "application/ports/gameplay_activation_publication_port.gd",
            "application/ports/gameplay_purge_publication_port.gd",
        ):
            with self.subTest(script=path):
                self.assertIn(path, graph)
                self.assertEqual(native_path(graph, path), [], path)

    def test_native_membership_has_no_second_ordered_store(self) -> None:
        adapter = (ADDON / "adapters/godot/effects/gameplay_effect_active_registry.gd").read_text(encoding="utf-8")
        self.assertNotIn("_ordered", identifiers(adapter))
        self.assertIn("_membership.extract(active)", adapter)
        self.assertIn("_membership.restore(active, at_index)", adapter)
        self.assertIn("_membership.index as GameplayEffectActiveIndex", adapter)
        native = (ADDON / "effects/active_gameplay_effect.gd").read_text(encoding="utf-8")
        self.assertNotRegex(mask_source(native), r"\bvar\s+application_order\s*:")


    def test_all_domain_and_application_roots_have_no_native_route(self) -> None:
        from hexagonal_dependency_report import graph_of, native_path
        graph = graph_of(ADDON)
        roots = [path for path in graph if path.startswith(("domain/", "application/"))]
        self.assertTrue(roots)
        for path in roots:
            with self.subTest(script=path):
                self.assertEqual(native_path(graph, path), [], path)

    def test_remaining_native_bridges_keep_typed_contracts_and_use_inner_policies(self) -> None:
        bridges = {
            "adapters/godot/abilities/gameplay_ability_instancing_port.gd": "GameplayGrantLifecyclePort",
            "adapters/godot/abilities/gameplay_ability_rule_port.gd": "GameplayOwnedTagPort",
            "adapters/godot/effects/gameplay_effect_component_target_port.gd": "GameplayEffectGrantRetirementPort",
            "adapters/godot/effects/gameplay_effect_evaluation_port.gd": "GameplayEffectReadEnvironment",
            "adapters/godot/effects/gameplay_effect_operations_port.gd": "GameplayEffectStatePublicationPort",
        }
        for path, parent in bridges.items():
            source = (ADDON / path).read_text(encoding="utf-8")
            self.assertIn("extends " + parent, source)
            previous = ADDON / "application/ports" / Path(path).name
            self.assertFalse(previous.exists())
            self.assertTrue((ADDON / (path + ".uid")).is_file())
        component = (ADDON / "effects/gameplay_effect_component_runtime.gd").read_text(encoding="utf-8")
        self.assertIn("GameplayComponentPreparation.prepare(session)", component)
        self.assertIn("GameplayComponentPreparation.discard(session)", component)
        self.assertIn("extends GameplayComponentPreparationPort", component)
        instancing = (ADDON / "adapters/godot/abilities/ability_instancing_runtime.gd").read_text(encoding="utf-8")
        self.assertIn("begin_retirement(spec)", instancing)
        self.assertIn("notify_if_retired(spec)", instancing)
        self.assertIn("GameplayGrantPolicy.accepts_source(", instancing)


    def test_integrity_boundaries_keep_observational_storage_and_checked_ack(self) -> None:
        membership = (ADDON / "application/effects/gameplay_effect_membership.gd").read_text(encoding="utf-8")
        self.assertIn("return rows_snapshot()", membership)
        self.assertEqual(membership.count("if active == null or contains(active):"), 2)
        queue = (ADDON / "abilities/gameplay_ability_command_queue.gd").read_text(encoding="utf-8")
        self.assertIn("Receipt.new(_sequence, request.kind, _executing_sequence)", queue)
        self.assertNotRegex(queue, r"receipt\.(?:sequence|kind|status|parent_sequence|activation_id)\s*=")
        state = (ADDON / "networking/gameplay_net_state_runtime.gd").read_text(encoding="utf-8")
        body = state.split("func _commit(", 1)[1].split("static func _merge(", 1)[0]
        self.assertLess(body.index("if not applied:"), body.index("_applied_sequence["))
        self.assertLess(body.index("_applied_sequence["), body.index("Kind.STATE_ACK"))

    def test_frozen_definition_and_prediction_reconciliation_contracts(self) -> None:
        from hexagonal_dependency_report import graph_of, native_path
        graph = graph_of(ADDON)
        self.assertEqual(native_path(graph, "domain/networking/gameplay_prediction_rejection.gd"), [])
        snapshot = (ADDON / "abilities/gameplay_ability_definition_snapshot.gd").read_text(encoding="utf-8")
        self.assertIn("value.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)", snapshot)
        for field in ("query", "cost", "trigger"):
            self.assertIn(field + ".freeze_definition()", snapshot)
        journal = (ADDON / "networking/gameplay_prediction_journal.gd").read_text(encoding="utf-8")
        rejection = journal.split("func reject_detailed_with(", 1)[1].split("func _forget(", 1)[0]
        self.assertLess(rejection.index("_forget(owed, key)"), rejection.index("operation.reverse_with(target)"))
        self.assertIn("GameplayPredictionRejection.new(reversed_count, no_change, unresolved)", rejection)

    def test_delivery_retries_and_captured_clock_rules(self) -> None:
        state = (ADDON / "networking/gameplay_net_state_runtime.gd").read_text(encoding="utf-8")
        retry = state.split("func _retry(", 1)[1].split("func acknowledge(", 1)[0]
        self.assertIn("message.sequence = stream.pending_sequence", retry)
        self.assertIn("message.state = stream.pending.copied()", retry)
        self.assertNotIn("_counted[", retry)
        self.assertIn("stream.visibility != exchange.visibility_for", state)
        active = (ADDON / "effects/active_gameplay_effect.gd").read_text(encoding="utf-8")
        self.assertIn("return _clock_rules.policy()", active)
        self.assertIn("return _stack_key", active)
        mutations = (ADDON / "adapters/godot/effects/gameplay_effect_mutations.gd").read_text(encoding="utf-8")
        self.assertIn("active.spec.stack_count = previous_count", mutations)

    def test_revision_checked_prediction_and_terminal_cost_rollback(self) -> None:
        operation = (ADDON / "networking/gameplay_prediction_operation.gd").read_text(encoding="utf-8")
        reversal = operation.split("func _take_back_the_change(", 1)[1].split("func _take_off_the_effect(", 1)[0]
        self.assertLess(reversal.index("base_revision() != _expected_revision"), reversal.index("target.restore_attribute("))
        self.assertIn("made._attribute_receipt = captured", operation)
        transaction = (ADDON / "abilities/costs/gameplay_ability_cost_transaction.gd").read_text(encoding="utf-8")
        undo = transaction.split("func undo(", 1)[1].split("func _restore_attributes(", 1)[0]
        self.assertLess(undo.index("_undoing = true"), undo.index("cost.rollback()"))
        self.assertIn("return _rolled_back and _rollback_ok", undo)
