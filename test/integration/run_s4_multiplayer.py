#!/usr/bin/env python3
"""Run strict S4 across three independent Godot processes, fail closed."""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
import time
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tooling"))

from local_verify import find_godot, log_faults  # noqa: E402
import seal_policy  # noqa: E402
from engine_cli import EDITOR_FLAG, IMPORT_FLAG  # noqa: E402
ROLES = ("authority", "owner", "observer")
EXPECTED = {
    "owner_terminal": "1|1|2",
    "owner_final": "63|0",
    "observer_final": "63|1",
    "authority_final": "63|1|2|1|1|1",
}
SCRIPT = "res://test/integration/gf_real_soak_peer.gd"
SOAK_ROUNDS = 101
SOAK_EFFECTS = 1000
SOAK_TICKS = 128


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def marker(directory: Path, name: str) -> str:
    path = directory / (name + ".txt")
    return path.read_text(encoding="utf-8").strip() if path.is_file() else ""


def launch(godot: str, project: Path, directory: Path, role: str) -> subprocess.Popen:
    command = [godot, "--headless", "--path", str(project), "--log-file",
               str(directory / (role + ".engine.log")), "-s", SCRIPT,
               "--", role, str(directory)]
    with (directory / (role + ".console.log")).open("wb") as log:
        return subprocess.Popen(command, cwd=project, stdout=log, stderr=subprocess.STDOUT)


def wait_marker(directory: Path, name: str, process: subprocess.Popen, deadline: float) -> None:
    while not marker(directory, name):
        if process.poll() is not None or time.monotonic() >= deadline:
            raise RuntimeError("missing checkpoint: " + name)
        time.sleep(0.025)


def collect(directory: Path, processes: dict, faults: list[str]) -> dict:
    evidence = {}
    for role in ROLES:
        process = processes.get(role)
        if process is None:
            faults.append("process not launched: " + role)
            continue
        logs = []
        for suffix in (".console.log", ".engine.log"):
            path = directory / (role + suffix)
            if path.exists():
                logs.append(path.read_text(encoding="utf-8", errors="replace"))
        output = "\n".join(logs)
        claimed = marker(directory, role + "_pid")
        expected = f"S4_PASS {role} pid={process.pid}"
        if process.returncode != 0 or claimed != str(process.pid) or expected not in output:
            faults.append("missing successful process receipt: " + role)
        faults.extend(role + ": " + item for item in log_faults(output, suite=False))
        if "S4_FAIL" in output:
            faults.append(role + ": scenario reported failure")
        evidence[role] = {"pid": process.pid, "exit_code": process.returncode}
    if len({p.pid for p in processes.values()}) != len(ROLES):
        faults.append("expected three distinct OS processes")
    return evidence


def checkout_status(project: Path) -> str:
    return subprocess.check_output(
        ["git", "status", "--porcelain", "--untracked-files=no"],
        cwd=project, text=True,
    ).rstrip()


def preflight() -> list[str]:
    faults: list[str] = []
    seal_policy.check(ROOT, faults)
    runner = Path(__file__).resolve().relative_to(ROOT).as_posix()
    if git("diff", "HEAD", "--", runner):
        faults.append("integration runner differs from the committed revision")
    return faults


def failed(head: str, phase: str, faults: list[str]) -> dict:
    return {"head": head, "verdict": "FAIL", "phase": phase,
            "processes": {}, "checks": {}, "faults": faults}


def import_project(godot: str, project: Path, directory: Path) -> list[str]:
    config = project / "project.godot"
    original = config.read_bytes()
    console = directory / "import.console.log"
    engine = directory / "import.engine.log"
    command = [godot, "--headless", "--path", str(project), "--log-file",
               str(engine), EDITOR_FLAG, IMPORT_FLAG]
    try:
        with console.open("wb") as output:
            result = subprocess.run(command, cwd=project, stdout=output,
                                    stderr=subprocess.STDOUT, timeout=300)
    finally:
        if config.read_bytes() != original:
            (directory / "import-project-rewrite.txt").write_bytes(config.read_bytes())
            config.write_bytes(original)
    output = console.read_text(encoding="utf-8", errors="replace")
    if engine.is_file():
        output += "\n" + engine.read_text(encoding="utf-8", errors="replace")
    faults = log_faults(output, suite=False)
    if result.returncode != 0 or "Godot Engine" not in output:
        faults.append("isolated import failed: exit " + str(result.returncode))
    dirty = checkout_status(project)
    if dirty:
        faults.extend("isolated import changed: " + line for line in dirty.splitlines())
    return faults


def run(godot: str, directory: Path, timeout: int) -> dict:
    head = git("rev-parse", "HEAD")
    faults = preflight()
    if faults:
        return failed(head, "preflight", faults)
    original_status = checkout_status(ROOT)
    with tempfile.TemporaryDirectory(prefix="gas-s4-") as temporary:
        project = Path(temporary) / "checkout"
        added = False
        receipt = failed(head, "checkout", ["isolated checkout not created"])
        try:
            git("worktree", "add", "--quiet", "--detach", str(project), head)
            added = True
            faults = []
            seal_policy.check(project, faults)
            dirty = checkout_status(project)
            if dirty:
                faults.extend("isolated checkout changed: " + line for line in dirty.splitlines())
            if faults:
                receipt = failed(head, "checkout", faults)
            else:
                faults = import_project(godot, project, directory)
                receipt = failed(head, "import", faults) if faults else scenario(
                    godot, project, directory, head, timeout
                )
        except (OSError, RuntimeError, subprocess.SubprocessError) as error:
            receipt = failed(head, "checkout_or_import", [str(error)])
        finally:
            if added:
                try:
                    git("worktree", "remove", "--force", str(project))
                except (OSError, subprocess.SubprocessError) as error:
                    receipt["faults"].append("isolated checkout cleanup: " + str(error))
                    receipt["verdict"] = "FAIL"
    receipt["source_checkout_changes"] = original_status.splitlines()
    receipt["checkout"] = "isolated committed revision"
    if git("rev-parse", "HEAD") != head:
        receipt["faults"].append("source HEAD changed during execution")
        receipt["verdict"] = "FAIL"
    return receipt


def scenario(godot: str, project: Path, directory: Path, head: str, timeout: int) -> dict:
    faults: list[str] = []
    processes: dict[str, subprocess.Popen] = {}
    deadline = time.monotonic() + timeout
    try:
        processes["authority"] = launch(godot, project, directory, "authority")
        wait_marker(directory, "port", processes["authority"], deadline)
        processes["owner"] = launch(godot, project, directory, "owner")
        wait_marker(directory, "owner_initial", processes["owner"], deadline)
        processes["observer"] = launch(godot, project, directory, "observer")
        while any(p.poll() is None for p in processes.values()):
            if any(p.poll() not in (None, 0) for p in processes.values()):
                raise RuntimeError("a Godot peer exited nonzero")
            if time.monotonic() >= deadline:
                raise TimeoutError("multiprocess deadline")
            time.sleep(0.025)
    except (OSError, RuntimeError, TimeoutError) as error:
        faults.append(str(error))
    finally:
        for process in processes.values():
            if process.poll() is None:
                process.kill()
            process.wait(timeout=10)
    evidence = collect(directory, processes, faults)
    soak = verify_soak(directory, faults)
    checks = {name: marker(directory, name) for name in EXPECTED}
    for name, expected in EXPECTED.items():
        if checks[name] != expected:
            faults.append("missing or incorrect checkpoint: " + name)
    for name in ("request", "terminal"):
        owner = marker(directory, "owner_trace_" + name)
        authority = marker(directory, "authority_trace_" + name)
        checks["owner_trace_" + name] = owner
        checks["authority_trace_" + name] = authority
        if not owner or owner != authority:
            faults.append("cross-process causal correlation mismatch: " + name)
    if subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=project, text=True).strip() != head:
        faults.append("isolated HEAD changed during execution")
    dirty = checkout_status(project)
    if dirty:
        faults.extend("isolated checkout changed during execution: " + line for line in dirty.splitlines())
    return {"head": head, "verdict": "FAIL" if faults else "PASS", "phase": "scenario",
            "processes": evidence, "checks": checks, "soak": soak, "faults": faults}


def verify_soak(directory: Path, faults: list[str]) -> dict:
    """Require every peer checkpoint and the authority's raw measured samples."""
    try:
        receipt = json.loads(marker(directory, "gf_soak_authority"))
        if not isinstance(receipt, dict):
            raise ValueError("expected an authority receipt object")
        samples = receipt.get("round_usec", [])
        objects = receipt.get("object_counts", [])
        memory = receipt.get("static_bytes", [])
        if (receipt.get("rounds") != SOAK_ROUNDS or receipt.get("effects") != SOAK_EFFECTS
                or receipt.get("ticks") != SOAK_ROUNDS * SOAK_TICKS
                or len(samples) != SOAK_ROUNDS
                or any(not isinstance(value, (int, float)) or value <= 0 for value in samples)
                or len(objects) != SOAK_ROUNDS or len(memory) != SOAK_ROUNDS):
            raise ValueError("incomplete authority soak receipt")
        for role in ("owner", "observer"):
            for step in range(SOAK_ROUNDS + 1):
                if marker(directory, f"gf_{role}_{step}") != str(step):
                    faults.append(f"missing real-transport checkpoint: {role}/{step}")
            expected_drops = "3" if role == "owner" else "0"
            if marker(directory, f"gf_{role}_drops") != expected_drops:
                faults.append(f"incorrect fault-injection receipt: {role}")
        ordered = sorted(samples)
        receipt["p50_usec"] = ordered[50]
        receipt["p95_usec"] = ordered[95]
        receipt["p99_usec"] = ordered[99]
        return receipt
    except (TypeError, ValueError) as error:
        faults.append("GF real-transport soak: " + str(error))
        return {}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot")
    parser.add_argument("--timeout", type=int, default=300)
    parser.add_argument("--code-first", action="store_true", help="use a script grant in all three real peers")
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error("timeout must be positive")
    godot = find_godot(args.godot)
    directory = ROOT / "artifacts" / "gates" / "full" / ("s4-" + uuid.uuid4().hex)
    directory.mkdir(parents=True)
    if args.code_first:
        (directory / "source_mode.txt").write_text("script", encoding="utf-8")
    receipt = run(godot, directory, args.timeout)
    receipt["source_mode"] = "script" if args.code_first else "scene"
    (directory / "receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print(json.dumps(receipt, indent=2), flush=True)
    if receipt["verdict"] == "FAIL":
        for role in ("import", *ROLES):
            for suffix in (".console.log", ".engine.log"):
                path = directory / (role + suffix)
                if path.is_file():
                    print(f"--- {path.name} ---", flush=True)
                    print(path.read_text(encoding="utf-8", errors="replace"), flush=True)
    print("S4_MULTIPROCESS_" + receipt["verdict"], directory, flush=True)
    return 0 if receipt["verdict"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
