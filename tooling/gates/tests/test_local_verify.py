#!/usr/bin/env python3
"""Negative and positive contracts for the local verification driver."""
import sys
import unittest
from unittest.mock import patch
from tempfile import TemporaryDirectory
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import local_verify as driver


class WarningRepairTests(unittest.TestCase):
    def test_restores_all_required_settings_without_replacing_other_sections(self):
        source = '[application]\nconfig/name="A"\n[debug]\ncustom=true\n[gas_engine]\nmarker=1\n'
        repaired = driver.repair_warning_contract(source)
        for setting in driver.project_invariants.STRICT_WARNING_LINES:
            self.assertIn(setting, repaired)
        self.assertIn('config/name="A"', repaired)
        self.assertIn("custom=true", repaired)
        self.assertIn("[gas_engine]\nmarker=1", repaired)
        self.assertEqual(driver.repair_warning_contract(repaired), repaired)

    def test_refuses_explicitly_different_settings(self):
        with self.assertRaises(ValueError):
            driver.repair_warning_contract("[debug]\ngdscript/warnings/exclude_addons=false\n")

    def test_refuses_duplicate_keys_and_sections(self):
        for source in (
            "[debug]\n[debug]\n",
            "[debug]\ngdscript/warnings/exclude_addons=true\ngdscript/warnings/exclude_addons=true\n",
        ):
            with self.subTest(source=source), self.assertRaises(ValueError):
                driver.repair_warning_contract(source)

    def test_creates_missing_debug_section(self):
        repaired = driver.repair_warning_contract("[application]\nconfig/name=\"A\"\n")
        self.assertIn("[debug]", repaired)
        self.assertIn(driver.project_invariants.EXCLUDE_ADDONS_LINE, repaired)


class ProcessEvidenceTests(unittest.TestCase):
    PASS = "GAS_ENGINE_GUT_RESULT: PASS passed=42 failed=0 pending=0 orphans=0"

    def test_clean_suite_passes(self):
        self.assertEqual(driver.log_faults(self.PASS, True), [])

    def test_no_verdict_is_not_success(self):
        self.assertTrue(driver.log_faults("All tests passed!", True))

    def test_partial_verdict_is_not_success(self):
        for invalid in ("failed=1", "pending=1", "orphans=unknown"):
            log = self.PASS.replace(invalid.split("=")[0] + "=0", invalid)
            self.assertTrue(driver.log_faults(log, True))

    def test_assertion_pass_cannot_hide_shutdown_faults(self):
        for warning in (
            "WARNING: 3376 ObjectDB instances were leaked at exit",
            "ERROR: 82 resources still in use at exit",
            "Test script has 3 unfreed children",
            "SCRIPT ERROR: Parse Error: invalid script",
            "ERROR: BUG: Unreferenced static string to 0: _skip_save_",
            "Detected another project.godot at res://docs/example",
        ):
            with self.subTest(warning=warning):
                self.assertTrue(driver.log_faults(self.PASS + "\n" + warning, True))

    def test_expected_domain_rejection_is_not_a_parse_error(self):
        self.assertEqual(driver.log_faults(self.PASS + "\nERROR: expected rejection", True), [])


class ImportBoundaryTests(unittest.TestCase):
    def test_failed_import_never_runs_gut_or_keeps_old_logs(self):
        with TemporaryDirectory() as scratch:
            receipts = Path(scratch)
            old = receipts / (driver.engine_evidence.GUT_SUITE + ".log")
            old.write_text("old evidence", encoding="utf-8")
            with (
                patch.object(driver, "RECEIPTS", receipts),
                patch.object(driver, "run_engine") as run,
                patch.object(driver.engine_evidence, "record") as record,
            ):
                self.assertFalse(driver.run_suite_after_import("engine", b"", 1, False))
                run.assert_not_called()
                self.assertFalse(old.exists())
                self.assertEqual(record.call_args.args[1:3], (driver.engine_evidence.GUT_SUITE, "FAIL"))

    def test_clean_import_runs_suite_and_returns_its_actual_result(self):
        with patch.object(driver, "run_engine", return_value=False) as run:
            self.assertFalse(driver.run_suite_after_import("engine", b"", 1, True))
            run.assert_called_once_with("engine", driver.engine_evidence.GUT_SUITE,
                                        ["res://test/gut_headless_runner.tscn"], b"", 1)


if __name__ == "__main__":
    unittest.main()
