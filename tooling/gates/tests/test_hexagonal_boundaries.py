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
            "abilities/ability_query_runtime.gd": "AbilityRuntime",
            "abilities/ability_instancing_runtime.gd": "AbilityRuntime",
            "abilities/ability_activation_policy_runtime.gd": "AbilityRuntime",
            "abilities/ability_lifecycle_runtime.gd": "AbilityRuntime",
            "effects/gameplay_effect_inhibition_runtime.gd": "GameplayEffectRuntime",
            "effects/gameplay_effect_stacking_runtime.gd": "GameplayEffectRuntime",
            "abilities/ability_tag_semantics_runtime.gd": "AbilityRuntime",
            "abilities/ability_cooldown_runtime.gd": "AbilityRuntime",
            "effects/gameplay_effect_handle_registry.gd": "GameplayEffectRuntime",
            "effects/gameplay_effect_chain_runtime.gd": "GameplayEffectRuntime",
            "cues/gameplay_cue_params_runtime.gd": "GameplayEffectRuntime",
            "effects/gameplay_live_magnitude_registry.gd": "GameplayEffectRuntime",
        }
        for filename, coordinator in boundaries.items():
            with self.subTest(script=filename):
                source = (ADDON / filename).read_text(encoding="utf-8")
                self.assertNotIn(coordinator, identifiers(source))

    def test_activation_receipt_contains_no_scene_object_dependencies(self) -> None:
        for filename in (
            "application/abilities/gameplay_ability_activation_receipt.gd",
            "abilities/gameplay_ability_handle.gd",
        ):
            source = (ADDON / filename).read_text(encoding="utf-8")
            forbidden = APPLICATION_FORBIDDEN | {"GameplayAbility", "WeakRef", "Object", "Resource", "instance_from_id"}
            self.assertFalse(identifiers(source) & forbidden, filename)
