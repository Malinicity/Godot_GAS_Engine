#!/usr/bin/env python3
"""Run strict S4 across three independent Godot processes, fail closed."""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tooling"))

from local_verify import find_godot, log_faults  # noqa: E402
import seal_policy  # noqa: E402
ROLES = ("authority", "owner", "observer")
EXPECTED = {
    "owner_terminal": "1|1|2",
    "owner_final": "63|0",
    "observer_final": "63|1",
    "authority_final": "63|1|2|1|1|1",
}
SCRIPT = "res://test/integration/s4_peer_main.gd"


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def marker(directory: Path, name: str) -> str:
    path = directory / (name + ".txt")
    return path.read_text(encoding="utf-8").strip() if path.is_file() else ""


def launch(godot: str, directory: Path, role: str) -> subprocess.Popen:
    command = [godot, "--headless", "--path", str(ROOT), "--log-file",
               str(directory / (role + ".engine.log")), "-s", SCRIPT,
               "--", role, str(directory)]
    with (directory / (role + ".console.log")).open("wb") as log:
        return subprocess.Popen(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)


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


def preflight() -> list[str]:
    faults: list[str] = []
    seal_policy.check(ROOT, faults)
    dirty = git("status", "--porcelain", "--untracked-files=no")
    if dirty:
        faults.append("tracked worktree must be clean; inspect git status --short")
        faults.extend("tracked change: " + line for line in dirty.splitlines())
    return faults


def run(godot: str, directory: Path, timeout: int) -> dict:
    head = git("rev-parse", "HEAD")
    faults = preflight()
    if faults:
        return {"head": head, "verdict": "FAIL", "phase": "preflight",
                "processes": {}, "checks": {}, "faults": faults}
    processes: dict[str, subprocess.Popen] = {}
    deadline = time.monotonic() + timeout
    try:
        processes["authority"] = launch(godot, directory, "authority")
        wait_marker(directory, "port", processes["authority"], deadline)
        processes["owner"] = launch(godot, directory, "owner")
        wait_marker(directory, "owner_initial", processes["owner"], deadline)
        processes["observer"] = launch(godot, directory, "observer")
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
    checks = {name: marker(directory, name) for name in EXPECTED}
    for name, expected in EXPECTED.items():
        if checks[name] != expected:
            faults.append("missing or incorrect checkpoint: " + name)
    if git("rev-parse", "HEAD") != head:
        faults.append("HEAD changed during execution")
    dirty = git("status", "--porcelain", "--untracked-files=no")
    if dirty:
        faults.extend("tracked change during execution: " + line for line in dirty.splitlines())
    return {"head": head, "verdict": "FAIL" if faults else "PASS", "phase": "scenario",
            "processes": evidence, "checks": checks, "faults": faults}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot")
    parser.add_argument("--timeout", type=int, default=60)
    args = parser.parse_args()
    godot = find_godot(args.godot)
    directory = ROOT / "artifacts" / "gates" / "full" / ("s4-" + uuid.uuid4().hex)
    directory.mkdir(parents=True)
    receipt = run(godot, directory, args.timeout)
    (directory / "receipt.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print(json.dumps(receipt, indent=2), flush=True)
    if receipt["verdict"] == "FAIL" and receipt["phase"] == "scenario":
        for role in ROLES:
            for suffix in (".console.log", ".engine.log"):
                path = directory / (role + suffix)
                if path.is_file():
                    print(f"--- {path.name} ---", flush=True)
                    print(path.read_text(encoding="utf-8", errors="replace"), flush=True)
    print("S4_MULTIPROCESS_" + receipt["verdict"], directory, flush=True)
    return 0 if receipt["verdict"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
