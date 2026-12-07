"""Conservative dependency inventory, including transitive native-boundary paths.

Class references and literal script loads are evidence of coupling, not a
GDScript compiler call graph. Run independently of the sealed quality gates.
"""
from __future__ import annotations

from collections import deque
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from lib.gdscript_lexing import iter_string_literals, mask_source

ROOT = Path(__file__).resolve().parents[3]
ADDON = ROOT / "addons" / "GAS_Engine"
DECLARATION = re.compile(r"^class_name\s+(\w+)", re.M)
IDENTIFIERS = re.compile(r"\b[A-Za-z_]\w*\b")
LOAD_PREFIX = re.compile(r"\b(?:preload|load)\s*\(\s*$")
SCRIPT_PREFIX = "res://addons/GAS_Engine/"


def graph_of(addon: Path) -> dict[str, set[str]]:
    sources = {
        p.relative_to(addon).as_posix(): p.read_text(encoding="utf-8")
        for p in sorted(addon.rglob("*.gd"))
    }
    masked = {path: mask_source(source) for path, source in sources.items()}
    names: dict[str, str] = {}
    for path, source in masked.items():
        for name in DECLARATION.findall(source):
            if name in names:
                raise ValueError(f"duplicate global class {name}: {names[name]} and {path}")
            names[name] = path
    graph: dict[str, set[str]] = {}
    for path, source in masked.items():
        edges = {names[name] for name in IDENTIFIERS.findall(source) if name in names}
        # Include literal load/preload references only when their call token
        # survives comment/string masking at the same source location.
        for literal in iter_string_literals(sources[path]):
            if not literal.value.startswith(SCRIPT_PREFIX):
                continue
            if LOAD_PREFIX.search(source[:literal.start]) is None:
                continue
            target = literal.value.removeprefix(SCRIPT_PREFIX)
            if target in sources:
                edges.add(target)
        graph[path] = edges - {path}
    return graph


def native_path(graph: dict[str, set[str]], start: str) -> list[str]:
    pending: deque[list[str]] = deque([[start]])
    visited = {start}
    while pending:
        path = pending.popleft()
        current = path[-1]
        if current != start and (
            current.startswith(("adapters/", "editor/", "composition/",
                                "components/ability_system_component/",
                                "effects/gameplay_effect_runtime/"))
            or current == "networking/gameplay_network_runtime.gd"
        ):
            return path
        for following in sorted(graph[current] - visited):
            visited.add(following)
            pending.append([*path, following])
    return []


def main() -> None:
    graph = graph_of(ADDON)
    print(f"Scripts: {len(graph)}; dependency edges: {sum(map(len, graph.values()))}")
    roots = [path for path in graph if path.startswith(("domain/", "application/"))]
    print("Shortest observed paths to native boundaries (including legacy bridges):")
    routes = [route for path in roots if (route := native_path(graph, path))]
    for route in routes:
        print(" -> ".join(route))
    print(f"Roots reaching native boundaries: {len(routes)}/{len(roots)}")
    print("Lexical evidence only; native authoring compatibility is not a proof of full transitive isolation.")


if __name__ == "__main__":
    main()
