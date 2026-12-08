#!/usr/bin/env python3
"""Run the complete local verification chain without a CI service.

Close other Godot instances using this project first. All generated logs and
fresh receipts stay in artifacts/gates/full, which is ignored by Git.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

import engine_cli
import engine_evidence
import project_invariants
import seal_policy
from _gatelib import VERIFY_SCRIPT, gate_io

ROOT = Path(__file__).resolve().parent.parent
RECEIPTS = ROOT / "artifacts/gates/full"
PROJECT = ROOT / project_invariants.PROJECT_FILE
VERDICT = re.compile(
    r"^GAS_ENGINE_GUT_RESULT: PASS passed=([1-9][0-9]*) failed=0 pending=0 orphans=0\s*$",
    re.MULTILINE,
)
FAULTS = {
    "script errors": r"SCRIPT ERROR:|Parse Error:|Failed to load script",
    "engine internal errors": r"ERROR: BUG:",
    "ObjectDB leaks": r"[1-9][0-9]* ObjectDB instances? (?:were|was) leaked",
    "resource leaks": r"[1-9][0-9]* resources? still in use at exit",
    "unfreed test children": r"Test script has [1-9][0-9]* unfreed children|Test script still has children",
    "nested projects": r"Detected another project\.godot",
}


def repair_warning_contract(source: str) -> str:
    """Add omitted settings; refuse conflicts, duplicate keys or strict mode."""
    lines = source.splitlines()
    sections = [i for i, line in enumerate(lines) if line.strip() == "[debug]"]
    if len(sections) > 1:
        raise ValueError("duplicate [debug] sections")
    if "STRICT-TYPING-PASS ACTIVE" in source:
        raise ValueError("finish the strict typing pass first")
    if sections:
        start = sections[0]
        end = next(
            (i for i in range(start + 1, len(lines))
             if lines[i].strip().startswith("[")), len(lines)
        )
    else:
        start = len(lines)
        lines.extend(["[debug]", ""])
        end = len(lines)
    missing = []
    for required in project_invariants.STRICT_WARNING_LINES:
        key, value = required.split("=", 1)
        matches = [
            line.split("=", 1)[1].strip()
            for line in lines[start + 1:end]
            if "=" in line and line.split("=", 1)[0].strip() == key
        ]
        if len(matches) > 1 or (matches and matches[0] != value):
            raise ValueError("conflicting warning setting: " + key)
        if not matches:
            missing.append(required)
    if not missing:
        return source
    lines[end:end] = missing + [""]
    return "\n".join(lines).rstrip("\n") + "\n"


def atomic_write(path: Path, data: bytes) -> None:
    """Replace the configuration without leaving a truncated file on error."""
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as output:
        temporary = Path(output.name)
        output.write(data)
    try:
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def repair_project() -> bytes:
    original = PROJECT.read_bytes()
    repaired = repair_warning_contract(original.decode("utf-8"))
    canonical = repaired.encode("utf-8")
    if canonical != original:
        atomic_write(PROJECT, canonical)
        print("Restored omitted GDScript warning settings.", flush=True)
    return canonical


def remove_local_project(relative: str) -> None:
    """Delete only an explicitly requested, ignored nested project in docs."""
    candidate = Path(relative)
    if candidate.is_absolute() or ".." in candidate.parts:
        raise ValueError("use a relative path below docs")
    path = ROOT / candidate
    docs = ROOT / "docs"
    if not path.exists():
        print("Local project already absent:", candidate)
        return
    if (not path.resolve().is_relative_to(docs.resolve())
            or path.resolve() == docs.resolve()
            or path.resolve() != path.absolute()
            or path.is_symlink() or getattr(path, "is_junction", lambda: False)()):
        raise ValueError("refusing unsafe or redirected directory")
    if not (path / "project.godot").is_file():
        raise ValueError("not a nested Godot project")
    relative_git = candidate.as_posix() + "/"
    tracked = subprocess.check_output(
        ["git", "ls-files", "--", relative_git], cwd=ROOT, text=True
    )
    ignored = subprocess.run(
        ["git", "check-ignore", "-q", "--", relative_git], cwd=ROOT
    )
    if tracked.strip() or ignored.returncode != 0:
        raise ValueError("refusing to delete tracked or non-ignored content")
    shutil.rmtree(path)
    print("Removed explicitly selected ignored project:", candidate, flush=True)


def find_godot(explicit: str | None) -> str:
    if explicit:
        path = Path(explicit).expanduser()
        if not path.is_file():
            raise ValueError("Godot executable not found: " + str(path))
        return str(path.resolve())
    for name in (engine_cli.GODOT_NAME, "godot4"):
        found = shutil.which(name)
        if found:
            return found
    steam = Path(os.environ.get("ProgramFiles(x86)", "C:/Program Files (x86)"))
    installed = steam / "Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
    if installed.is_file():
        return str(installed)
    raise ValueError("Godot not found; supply --godot with the executable path")


def log_faults(log: str, suite: bool) -> list[str]:
    failures = [name for name, pattern in FAULTS.items() if re.search(pattern, log, re.I)]
    if suite:
        verdicts = re.findall(r"^GAS_ENGINE_GUT_RESULT:.*$", log, re.MULTILINE)
        if not verdicts or any(not VERDICT.fullmatch(line) for line in verdicts):
            failures.append("missing or failing GUT verdict")
    return failures


def _summarize_faults(log: str, limit: int = 80) -> list[str]:
    """Extract failing test names, assertions, and engine errors for console output."""
    markers = (
        "[Failed]:", "failing tests ----", "SCRIPT ERROR:", "Parse Error:",
        "ERROR: BUG:", "ObjectDB instances", "resources still in use",
        "unfreed children", "GAS_ENGINE_GUT_RESULT:", "GAS_ENGINE_GUT_DETAIL:",
    )
    out: list[str] = []
    last_test = ""
    for line in log.splitlines():
        stripped = line.strip()
        if stripped.startswith("* test_"):
            last_test = stripped
            continue
        if any(m in line for m in markers):
            if last_test and "[Failed]:" in line:
                out.append(last_test)
                last_test = ""
            out.append(line.rstrip())
    return list(dict.fromkeys(out))[-limit:]


_VERBOSE_ENGINE: bool = False
_JOBS: int = 1
_DEFAULT_JOBS: int = min(12, os.cpu_count() or 4)


def run_engine(godot: str, stage: str, args: list[str], config: bytes,
               timeout: int) -> bool:
    """Keep the exact pre-run config and require fresh, clean process output."""
    console = RECEIPTS / (stage + "-console.log")
    engine_log = RECEIPTS / (stage + ".log")
    engine_log.unlink(missing_ok=True)
    started = time.perf_counter()
    print(f"{stage}: starting; timeout {timeout}s", flush=True)
    before = engine_evidence.fingerprint()
    code = -1
    interrupted = False
    command = [godot, "--headless"]
    if _VERBOSE_ENGINE:
        command.append("--verbose")
    command.extend(["--path", str(ROOT), "--log-file", str(engine_log), *args])
    try:
        with console.open("wb") as output:
            code = subprocess.run(
                command, cwd=ROOT, stdout=output, stderr=subprocess.STDOUT, timeout=timeout
            ).returncode
    except subprocess.TimeoutExpired:
        print(stage + ": timed out", flush=True)
    except KeyboardInterrupt:
        interrupted = True
    finally:
        if PROJECT.read_bytes() != config:
            (RECEIPTS / (stage + "-project-rewrite.txt")).write_bytes(PROJECT.read_bytes())
            atomic_write(PROJECT, config)
    log = console.read_text(encoding="utf-8", errors="replace")
    if engine_log.is_file():
        log += "\n" + engine_log.read_text(encoding="utf-8", errors="replace")
    faults = log_faults(log, stage == engine_evidence.GUT_SUITE)
    if interrupted:
        faults.append("execution interrupted by operator")
    elif code != 0:
        faults.append("process exit code " + str(code))
    if before != engine_evidence.fingerprint():
        faults.append("covered sources changed during execution")
    if not log.strip():
        faults.append("no engine output")
    if stage == engine_evidence.GODOT_IMPORT and "Godot Engine" not in log:
        faults.append("missing Godot startup evidence")
    passed = not faults
    detail = "Clean process exit." if passed else "; ".join(faults)
    engine_evidence.record(RECEIPTS, stage, "PASS" if passed else "FAIL", detail)
    elapsed = round(time.perf_counter() - started, 2)
    print(f"{stage}: {'PASS' if passed else 'FAIL'} ({elapsed}s) - {detail}", flush=True)
    if passed:
        console.unlink(missing_ok=True)
        engine_log.unlink(missing_ok=True)
    else:
        for summary_line in _summarize_faults(log):
            print("  | " + summary_line, flush=True)
        print("  | Full log:", console, flush=True)
    if interrupted:
        raise KeyboardInterrupt
    return passed


def _parse_shard_counts(log: str) -> tuple[int, int, int, int]:
    """Extract (passed, failed, pending, orphans) from a shard log."""
    verdicts = re.findall(r"^GAS_ENGINE_GUT_RESULT:.*$", log, re.MULTILINE)
    line = verdicts[-1] if verdicts else ""
    counts = re.search(r"passed=(-?\d+) failed=(-?\d+) pending=(-?\d+) orphans=(\d+|unknown)", line)
    if not counts:
        return -1, -1, -1, -1
    p, f, pending, orphans = counts.groups()
    return int(p), int(f), int(pending), -1 if orphans == "unknown" else int(orphans)


def _run_gut_shard(godot: str, shard_idx: int, total: int,
                   timeout: int) -> tuple[int, str, list[str], tuple[int, int, int, int]]:
    """Run one GUT shard process and return its log, faults and counts."""
    shard_log = RECEIPTS / f"gut-shard-{shard_idx}.log"
    command = [godot, "--headless"] + (["--verbose"] if _VERBOSE_ENGINE else []) + [
        "--path", str(ROOT), "--log-file", str(shard_log),
        "res://test/gut_headless_runner.tscn", "--", f"--shard={shard_idx}/{total}",
    ]
    code = -1
    out_bytes = b""
    try:
        proc = subprocess.run(command, cwd=ROOT, capture_output=True, timeout=timeout)
        code = proc.returncode
        out_bytes = (proc.stdout or b"") + b"\n" + (proc.stderr or b"")
    except subprocess.TimeoutExpired:
        out_bytes = b"shard timed out\n"
    log = out_bytes.decode("utf-8", errors="replace")
    if shard_log.is_file():
        log += "\n" + shard_log.read_text(encoding="utf-8", errors="replace")
    faults = log_faults(log, True)
    if code != 0 and not faults:
        faults.append(f"shard {shard_idx} exit code {code}")
    if faults or code != 0:
        shard_log.write_text(log, encoding="utf-8")
    return code, log, faults, _parse_shard_counts(log)


def _run_gut_parallel(godot: str, config: bytes, timeout: int) -> bool:
    """Execute GUT across up to 12 parallel Godot workers with dynamic batch stealing."""
    stage, jobs, started = engine_evidence.GUT_SUITE, max(1, _JOBS), time.perf_counter()
    batches = max(jobs, jobs * 3) if jobs > 1 else 1
    print(f"{stage}: starting {batches} batches across {jobs} parallel workers; timeout {timeout}s", flush=True)
    before = engine_evidence.fingerprint()
    all_faults: list[str] = []
    failed_logs: list[str] = []
    totals = (0, 0, 0, 0)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        futures = [pool.submit(_run_gut_shard, godot, idx, batches, timeout) for idx in range(batches)]
        for fut in as_completed(futures):
            code, log, faults, (p, f, pend, orph) = fut.result()
            totals = tuple(a + b if a >= 0 and b >= 0 else -1 for a, b in zip(totals, (p, f, pend, orph)))
            if faults or code != 0:
                all_faults.extend(faults or [f"exit code {code}"])
                failed_logs.append(log)
    if PROJECT.read_bytes() != config:
        atomic_write(PROJECT, config)
    if before != engine_evidence.fingerprint():
        all_faults.append("covered sources changed during execution")
    passed = not all_faults and totals[0] > 0 and totals[1:] == (0, 0, 0)
    counts = " ".join(f"{k}={v if v >= 0 else 'unknown'}" for k, v in zip(("passed", "failed", "pending", "orphans"), totals))
    verdict_line = (
        f"GAS_ENGINE_GUT_RESULT: {'PASS' if passed else 'FAIL'} " + counts
    )
    detail = verdict_line if passed else "; ".join(dict.fromkeys(all_faults))
    engine_evidence.record(RECEIPTS, stage, "PASS" if passed else "FAIL", detail)
    print(f"{stage}: {'PASS' if passed else 'FAIL'} ({round(time.perf_counter() - started, 2)}s) - {verdict_line}", flush=True)
    if not passed:
        for log in failed_logs:
            for summary_line in _summarize_faults(log):
                print("  | " + summary_line, flush=True)
    return passed


def run_suite_after_import(godot: str, config: bytes, timeout: int, imported: bool) -> bool:
    """Never execute a suite on a project known to have failed import."""
    stage = engine_evidence.GUT_SUITE
    if imported:
        if _JOBS > 1:
            return _run_gut_parallel(godot, config, timeout)
        return run_engine(godot, stage, ["res://test/gut_headless_runner.tscn"],
                          config, timeout)
    detail = "Not executed: Godot import failed."
    clear_engine_logs(stage)
    engine_evidence.record(RECEIPTS, stage, "FAIL", detail)
    print(stage + ": SKIPPED - " + detail, flush=True)
    return False


def clear_engine_logs(stage: str) -> None:
    for suffix in (".log", "-console.log", "-project-rewrite.txt"):
        (RECEIPTS / (stage + suffix)).unlink(missing_ok=True)


def verify_gates(skip_engine_stages: bool = False) -> bool:
    """One complete canonical gate run, including fresh engine evidence."""
    command = ["pwsh", "-NoProfile", "-File", VERIFY_SCRIPT]
    if skip_engine_stages:
        command.append("-SkipEngineStages")
    return subprocess.run(command, cwd=ROOT).returncode == 0


def preflight() -> bool:
    """Reject invalid policy/configuration before launching the engine."""
    reasons: list[str] = []
    sealed = seal_policy.check(ROOT, reasons)
    if sealed:
        reasons = project_invariants.problems(ROOT)
    for reason in reasons:
        print("Local preflight refused: " + reason, flush=True)
    return sealed and not reasons


def run_full_verification(godot: str, config: bytes, timeout: int,
                          fast: bool = False) -> bool:
    """Engine first after cheap safety checks; overlap static gates with GUT shards."""
    imported = suite = False
    if preflight():
        import_args = [engine_cli.EDITOR_FLAG, engine_cli.IMPORT_FLAG]
        imported = run_engine(
            godot, engine_evidence.GODOT_IMPORT, import_args, config, timeout
        )
        if fast:
            print("gut-suite: SKIPPED (--fast mode; static gates + import only)", flush=True)
            verified = verify_gates(skip_engine_stages=True)
            return imported and verified
        if _JOBS > 1 and imported:
            with ThreadPoolExecutor(max_workers=2) as pool:
                gates_future = pool.submit(verify_gates, True)
                suite = run_suite_after_import(godot, config, timeout, imported)
                static_ok = gates_future.result()
            evidence_ok = subprocess.run(
                [sys.executable, engine_evidence.__file__, str(RECEIPTS)], cwd=ROOT
            ).returncode == 0
            return imported and suite and static_ok and evidence_ok
        suite = run_suite_after_import(godot, config, timeout, imported)
    else:
        print("Engine stages not started: preflight refused.", flush=True)
    verified = verify_gates(skip_engine_stages=True) if fast else verify_gates()
    return imported and suite and verified


def clean_receipts() -> None:
    """Remove all generated logs and receipts from previous verification runs."""
    if RECEIPTS.exists():
        shutil.rmtree(RECEIPTS, ignore_errors=True)
    RECEIPTS.mkdir(parents=True, exist_ok=True)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot")
    parser.add_argument("--remove-local-project")
    parser.add_argument("--timeout", type=int, default=300)
    parser.add_argument("--jobs", type=int, default=_DEFAULT_JOBS, help="Parallel GUT workers (up to 12).")
    parser.add_argument("--repair-only", action=gate_io.STORE_TRUE)
    parser.add_argument("--fast", action=gate_io.STORE_TRUE, help="Skip GUT for rapid verification.")
    parser.add_argument("--verbose", action=gate_io.STORE_TRUE, help="Pass --verbose to Godot.")
    parser.add_argument("--clean", action=gate_io.STORE_TRUE, help="Clean logs even when verification fails.")
    parser.add_argument("--keep-logs", action=gate_io.STORE_TRUE, help="Keep receipts and shard logs in artifacts/gates/full.")
    parser.add_argument("--clean-only", action=gate_io.STORE_TRUE, help="Delete logs and exit.")
    args = parser.parse_args()
    os.chdir(ROOT)
    if args.timeout <= 0:
        parser.error("timeout must be positive")
    if args.clean_only:
        clean_receipts()
        print("Cleaned generated logs in:", RECEIPTS)
        return 0
    started = time.perf_counter()
    try:
        if args.remove_local_project:
            remove_local_project(args.remove_local_project)
        config = repair_project()
        if args.repair_only:
            return 0
        godot = find_godot(args.godot)
        if not shutil.which("pwsh"):
            raise ValueError("PowerShell 7 (pwsh) is required")
        clean_receipts()
        global _VERBOSE_ENGINE, _JOBS
        _VERBOSE_ENGINE = bool(args.verbose)
        _JOBS = max(1, min(12, int(args.jobs)))
        passed = run_full_verification(
            godot, config, args.timeout, fast=args.fast
        )
        if not args.keep_logs and (passed or args.clean):
            clean_receipts()
        total_elapsed = round(time.perf_counter() - started, 2)
        print(f"Total local verification: {total_elapsed}s", flush=True)
        print("GAS_ENGINE_LOCAL_VERIFY_" + ("FAST_" if args.fast else "") + ("PASS" if passed else "FAIL"), flush=True)
        if args.keep_logs or (not passed and not args.clean):
            print("Local evidence:", RECEIPTS)
        return 0 if passed else 1
    except KeyboardInterrupt:
        print("GAS_ENGINE_LOCAL_VERIFY_FAIL: interrupted", file=sys.stderr)
        print("Local evidence:", RECEIPTS)
        return 130
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print("GAS_ENGINE_LOCAL_VERIFY_FAIL:", error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
