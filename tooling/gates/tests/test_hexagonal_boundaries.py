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
