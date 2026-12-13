"""Focused Lua behavior examples for the update audit, using synthetic builders."""

from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from test_nameplates_extras_layout import run


class SemanticAuditExamples(unittest.TestCase):
    def test_focused_lua_contracts(self):
        run(Path(__file__).with_suffix(".lua").read_bytes())

    def test_clean_merge_can_break_a_fork_caller_in_another_file(self):
        git = shutil.which("git")
        self.assertIsNotNone(git, "Git is required for the semantic audit fixture")
        with tempfile.TemporaryDirectory(prefix="eui-semantic-audit-") as directory:
            root = Path(directory)

            def command(*args):
                return subprocess.run(
                    [git, "-c", "core.hooksPath=no-hooks", *args], cwd=root,
                    capture_output=True, text=True, check=True, timeout=30,
                ).stdout

            def commit(message):
                command("add", "-A")
                command("commit", "--quiet", "--no-gpg-sign", "-m", message)

            provider = root / "Bags.lua"
            caller = root / "CurrencyCount.lua"
            command("init", "--quiet", "--initial-branch=fork")
            command("config", "user.name", "Semantic Audit Fixture")
            command("config", "user.email", "fixture@example.invalid")
            provider.write_bytes(b"function currencyCount() return 7 end\n")
            commit("Add upstream currency provider")
            command("branch", "incoming")
            caller.write_bytes(b"function refreshCurrency() return currencyCount() end\n")
            commit("Add fork currency display")
            run(provider.read_bytes() + caller.read_bytes() + b"assert(refreshCurrency() == 7)")

            command("switch", "--quiet", "incoming")
            provider.write_bytes(b"function countCurrency() return 7 end\n")
            commit("Rename upstream currency provider")
            command("switch", "--quiet", "fork")
            command("merge", "--no-commit", "--no-ff", "incoming")
            self.assertEqual(command("ls-files", "-u"), "")
            self.assertEqual(command("diff", "--cached", "--name-only").strip(), "Bags.lua")
            run(
                provider.read_bytes() + caller.read_bytes() +
                b"assert(countCurrency() == 7)\n"
                b"assert(not pcall(refreshCurrency), 'Expected the surviving caller to fail')\n"
            )


if __name__ == "__main__":
    unittest.main()
