"""GF-08 game-consumer gate, not a replacement for the frozen main suite."""
from pathlib import Path
import argparse
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "89d829527a036e6b4610966087f993c6e98172b6"
ADDON = "e66601a3dd13114a1e38df31a0b09a1f830f66b8"
BASELINE = "b3bc15888bbfddb1da597ccdb72d8c3551542075"
LOG = ROOT / "artifacts" / "gf08"
ERROR = re.compile(r"(?im)^\s*(?:SCRIPT ERROR|ERROR|Parse Error|Failed to load script)\s*:")

def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()

def run(godot: str, name: str, args: list[str], marker: str = "", timeout: int = 300) -> None:
    path = LOG / (name + ".log")
    print(f"GF08: {name}", flush=True)
    with path.open("w", encoding="utf-8") as stream:
        try:
            result = subprocess.run([godot, "--headless", "--path", str(ROOT), *args],
                                    cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                    timeout=timeout, check=False)
        except subprocess.TimeoutExpired as exc:
            raise RuntimeError(f"{name}: timeout; see {path}") from exc
    output = path.read_text(encoding="utf-8", errors="replace")
    print(output, flush=True)
    if result.returncode or ERROR.search(output) or (marker and marker not in output):
        raise RuntimeError(f"{name}: failed; exit={result.returncode}, marker={marker!r}")

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    args = parser.parse_args()
    LOG.mkdir(parents=True, exist_ok=True)
    actual = git("rev-parse", "HEAD:addons/GAS_Engine")
    if actual != ADDON or git("rev-parse", SOURCE + ":addons/GAS_Engine") != ADDON:
        raise RuntimeError("The deployed addon is not byte-identical to the frozen source")
    for path in ("assets", "combat", "overworld", "src", "media"):
        if git("rev-parse", "HEAD:" + path) != git("rev-parse", BASELINE + ":" + path):
            raise RuntimeError(f"Unexpected change to host tree: {path}")
    # Only the two reviewed consumer-side Dialogic files may differ from
    # the original host. The entire GAS tree remains strictly immutable.
    allowed_dialogic = {
        "addons/dialogic/Core/DialogicGameHandler.gd",
        "addons/dialogic/Core/DialogicUtil.gd",
    }
    changed_dialogic = set(git("diff", "--name-only", BASELINE, "HEAD", "--", "addons/dialogic").splitlines())
    if changed_dialogic != allowed_dialogic:
        raise RuntimeError(f"Unexpected Dialogic changes: {changed_dialogic ^ allowed_dialogic}")
    version = subprocess.check_output([args.godot, "--version"], text=True).strip()
    if not version.startswith("4.7.2.stable."):
        raise RuntimeError(f"Unexpected engine version: {version}")
    print(f"GF08_PROVENANCE: host={git('rev-parse', 'HEAD')} source={SOURCE} addon={actual} Godot={version}")
    (LOG / "provenance.txt").write_text(f"host={git('rev-parse', 'HEAD')}\nsource={SOURCE}\naddon={actual}\nGodot={version}\n", encoding="utf-8")
    # A clean Godot cache cannot load the host's imported custom font yet.
    # Bootstrap the assets without the theme, then verify the complete project.
    # Restore the original bytes even if either import fails; never ignore errors.
    settings = ROOT / "project.godot"
    original = settings.read_bytes()
    config = original.decode("utf-8")
    bootstrap, removed = re.subn(r"(?m)^theme/custom=[^\r\n]*\r?\n", "", config)
    if removed != 1:
        raise RuntimeError("Expected exactly one custom project theme setting")
    try:
        settings.write_bytes(bootstrap.encode("utf-8"))
        run(args.godot, "01a-cache-bootstrap", ["--editor", "--import"], timeout=600)
    finally:
        settings.write_bytes(original)
    try:
        run(args.godot, "01b-full-theme-import", ["--editor", "--import"], timeout=600)
    finally:
        # Dialogic may rewrite its directories on first import.
        settings.write_bytes(original)
    # Each game process is independent. Collect all failing probes instead of
    # obscuring the remaining integration errors behind the first one.
    failures: list[str] = []
    cases = [
        ("02-registries", ["--verbose", "res://test/gf08_registry_probe.tscn"], "GF08_REGISTRY_RESULT: PASS", 300),
        ("03-startup", ["--verbose", "--quit-after", "180"], "", 120),
        ("04-contracts", ["--verbose", "res://test/gas_contract_probe.tscn"], "GAS_CONTRACT_RESULT: PASS", 300),
        ("05-overlay", ["--verbose", "res://test/gas_overlay_probe.tscn"], "GAS_OVERLAY_RESULT: PASS", 300),
        ("06-dialogic", ["--verbose", "res://test/dialogic_bridge_probe.tscn"], "DIALOGIC_BRIDGE_RESULT: PASS", 300),
        ("07-real-battles", ["--verbose", "res://test/gas_probe.tscn", "--", "--seed=8"], "GAS_BATTLE_RESULT: PASS arenas=2/2", 300),
    ]
    for name, arguments, marker, timeout in cases:
        try:
            run(args.godot, name, arguments, marker, timeout)
        except RuntimeError as error:
            failures.append(str(error))
        if name == "02-registries" and git("status", "--porcelain", "--", "gas_engine"):
            failures.append("Registry regeneration changed host files; review and commit the generated sources")
    if git("diff", "--name-only", "--", "addons/GAS_Engine", "addons/dialogic"):
        failures.append("A tracked addon file mutated during consumer verification")
    if failures:
        raise RuntimeError("; ".join(failures))
    print("GF08_AUTOMATED_RESULT: PASS")

if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, subprocess.SubprocessError, OSError) as error:
        print(f"GF08_AUTOMATED_RESULT: FAIL: {error}", file=sys.stderr)
        sys.exit(1)
