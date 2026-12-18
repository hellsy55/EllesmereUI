"""Regression tests for the patch-note decision report."""

import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


TOOLS = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("patch_notes_history", TOOLS / "patch_notes_history.py")
NOTES = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(NOTES)


class PatchNotesHistoryTests(unittest.TestCase):
    def test_add_only(self):
        report = NOTES.compare({"1.0": "old"}, {"1.1": "new", "1.0": "old"}, {})
        self.assertEqual(report["added"], ["1.1"])
        self.assertFalse(report["removed"])

    def test_one_removal(self):
        report = NOTES.compare({"1.0": "old"}, {}, {})
        self.assertEqual(report["removed"], ["1.0"])
        self.assertTrue(report["recommend_combine"])
        self.assertTrue(report["history_checkpoint_required"])

    def test_multiple_removals(self):
        self.assertEqual(NOTES.compare({"1.0": "a", "1.1": "b"}, {}, {})["removed"],
                         ["1.0", "1.1"])

    def test_large_cut(self):
        prior = {f"1.{index}": str(index) for index in range(100)}
        self.assertEqual(len(NOTES.compare(prior, {"1.99": "99"}, prior)["removed"]), 99)

    def test_add_and_remove_reported_for_review(self):
        report = NOTES.compare({"1.0": "old"}, {"1.1": "new"}, {})
        self.assertEqual(report["removal_or_rename_review"], {"1.0": ["1.1"]})

    def test_fork_supplement_on_removed_version(self):
        report = NOTES.compare({"1.0": "old"}, {}, {"1.0": "old with fork supplement"})
        self.assertEqual(report["fork_blocks_for_review"], {"1.0": "old with fork supplement"})

    def test_fork_supplement_on_retained_version(self):
        report = NOTES.compare({"1.0": "old"}, {"1.0": "corrected"}, {"1.0": "fork entry"})
        self.assertEqual(report["fork_differences_on_retained_versions"], ["1.0"])

    def test_reorder_and_edit(self):
        report = NOTES.compare({"1.1": "a", "1.0": "b"}, {"1.0": "b2", "1.1": "a"}, {})
        self.assertTrue(report["reordered"])
        self.assertEqual(report["modified"], ["1.0"])
        self.assertFalse(report["removed"])

    def test_missing_version_can_have_moved_into_modified_retained_block(self):
        report = NOTES.compare({"1.1": "old", "1.0": "history"}, {"1.1": "old and history"}, {})
        self.assertEqual(report["removal_or_rename_review"], {"1.0": ["1.1"]})
        self.assertFalse(report["recommend_combine"])

    def test_consecutive_updates_keep_old_fork_block_visible(self):
        report = NOTES.compare({"1.1": "a"}, {"1.1": "a"}, {"1.0": "old"})
        self.assertIn("1.0", report["fork_blocks_for_review"])

    def test_line_endings_preserve_analysis(self):
        source = 'EllesmereUI._WHATSNEW_PATCHES = {\n    {\n        version = "1.0",\n    },\n}\n'
        self.assertEqual(NOTES.version_blocks(source), NOTES.version_blocks(source.replace("\n", "\r\n")))

    def test_empty_history(self):
        self.assertEqual(NOTES.version_blocks("EllesmereUI._WHATSNEW_PATCHES = {\n}\n"), {})

    def test_exact_rename_preserves_identity_for_review(self):
        report = NOTES.compare({"1.0": "same"}, {"1.1": "same"}, {})
        self.assertEqual(report["renamed_without_body_changes"], {"1.0": "1.1"})
        self.assertFalse(report["removed"])

    def test_fork_only_history_is_not_automatically_classified(self):
        report = NOTES.compare({"1.1": "current"}, {"1.1": "current"}, {"0.9": "ambiguous"})
        self.assertFalse(report["removed"])
        self.assertTrue(report["history_checkpoint_required"])
        self.assertIn("0.9", report["fork_blocks_for_review"])

    def test_unrelated_lua_is_outside_parser_scope(self):
        table = 'EllesmereUI._WHATSNEW_PATCHES = {\n    {\n        version = "1.0",\n    },\n}\n'
        self.assertEqual(NOTES.version_blocks(table), NOTES.version_blocks(
            'local version = "9.9"\n' + table + 'local function test() end\n'))

    def test_real_1017_cut(self):
        path = "EllesmereUIOptions/EUI__General_Options.lua"
        def read(revision):
            command = [str(Path(shutil.which("git")).resolve()), "show", f"{revision}:{path}"]
            data = subprocess.check_output(command, cwd=TOOLS.parent)
            return NOTES.version_blocks(data.decode("utf-8-sig"))

        prior, incoming, fork = map(read, ("d83ea70", "99641b4", "aee281e"))
        report = NOTES.compare(prior, incoming, fork)
        self.assertEqual(report["removal_or_rename_review"]["10.0.6"], ["10.1.7"])
        retired = {"10.0.4", "10.0.5", "10.0.6"}
        self.assertTrue(retired <= report["fork_blocks_for_review"].keys())
        for revision in ("b58b644", "b66a055"):
            self.assertFalse(retired & read(revision).keys())

    def test_review_and_combine_real_1017_then_sync_b(self):
        git = str(Path(shutil.which("git")).resolve())
        path = "EllesmereUIOptions/EUI__General_Options.lua"

        def source(ref):
            return subprocess.check_output([git, "show", f"{ref}:{path}"], cwd=TOOLS.parent)

        def append_note(data, version, note):
            marker = f'version = "{version}",'.encode()
            self.assertEqual(data.count(marker), 1)
            header = b"        features = {"
            position = data.index(header, data.index(marker)) + len(header)
            next_block = data.find(b"\n    {", data.index(marker))
            self.assertTrue(next_block == -1 or position < next_block)
            entry = b'\n            { module = "General", title = "' + note + b'", desc = "Fixture" },'
            return data[:position] + entry + data[position:]

        def table(data):
            start, end = NOTES.table_span(data)
            return data[start:end]

        def surrounding(data):
            start, end = NOTES.table_span(data)
            return data[:start], data[end:]

        old, incoming = source("d83ea70"), source("99641b4")
        fork = append_note(source("aee281e"), "10.0.6", b"historical supplement")
        fork = append_note(fork, "10.1.6", b"retained fork supplement")
        clean_candidate = source("b58b644")
        retail_review = table(append_note(clean_candidate, "10.1.6", b"retained fork supplement"))
        self.assertIn(b"historical supplement", fork)
        self.assertNotIn(b"<<<<<<<", clean_candidate)
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp)
            for label, data in (("old", old), ("incoming", incoming), ("fork", fork),
                                ("candidate", clean_candidate), ("reviewed", retail_review)):
                (work / label).write_bytes(data)
            command = [sys.executable, "-B", str(TOOLS / "patch_notes_history.py"),
                       "old", "incoming", "fork"]
            report = subprocess.check_output(command, cwd=work)
            self.assertIn(b"10.0.6", report)
            self.assertIn(b"historical supplement", report)
            self.assertIn(b'"history_checkpoint_required": true', report)
            reviewed = json.loads(subprocess.check_output(
                command + ["--confirmed-removal", "10.0.6"], cwd=work))
            self.assertTrue(reviewed["recommend_combine"])
            self.assertEqual(reviewed["removed"], ["10.0.6"])
            self.assertFalse((work / "approved").exists())
            # Simulate the user's decision only after inspecting the report.
            apply = command + ["--combine-approved", "reviewed", "--candidate", "candidate",
                               "--output", "approved", "--removed-version", "10.0.6"]
            denied = subprocess.run(apply, cwd=work, capture_output=True)
            self.assertNotEqual(denied.returncode, 0)
            self.assertIn(b"10.0.4, 10.0.5", denied.stderr)
            self.assertFalse((work / "approved").exists())
            subprocess.run(apply + ["--removed-version", "10.0.4", "--removed-version", "10.0.5"],
                           cwd=work, check=True)
            retail = (work / "approved").read_bytes()
        self.assertEqual(surrounding(retail), surrounding(clean_candidate))
        self.assertIn(b"retained fork supplement", table(retail))
        self.assertNotIn(b"historical supplement", table(retail))
        xptr = source("b66a055")
        xptr_review = append_note(table(retail), "10.1.7", b"retained XPTR supplement")
        xptr_result = NOTES.combine_candidate(xptr, xptr_review,
                                              NOTES.version_blocks(retail.decode()), {"10.0.6"})
        self.assertEqual(surrounding(xptr_result), surrounding(xptr))
        self.assertIn(b"retained XPTR supplement", table(xptr_result))
        subsequent = source("HEAD")
        second_review = table(append_note(subsequent, "10.1.7", b"retained XPTR supplement"))
        second = NOTES.combine_candidate(xptr_result, second_review,
                                         NOTES.version_blocks(subsequent.decode()), {"10.0.6"})
        self.assertEqual(surrounding(second), surrounding(xptr))
        self.assertNotIn("10.0.6", NOTES.version_blocks(second.decode()))
        self.assertIn(b"retained XPTR supplement", table(second))
        compiler = os.environ.get("EUI_PATCH_NOTES_TEST_LUA51_DLL")
        if compiler:
            with tempfile.TemporaryDirectory() as tmp:
                for label, data in (("retail", retail), ("xptr", xptr_result), ("subsequent", second)):
                    candidate = Path(tmp) / f"{label}.lua"
                    candidate.write_bytes(data)
                    subprocess.run([sys.executable, "-B", str(TOOLS / "lua_runtime.py"),
                                    "--dll", compiler, "-p", str(candidate)], check=True)
