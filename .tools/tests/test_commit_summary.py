import importlib.util
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    "commit_summary", Path(__file__).resolve().parents[1] / "commit_summary.py",
)
policy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(policy)


class CommitSummaryTests(unittest.TestCase):
    def test_valid_subjects(self):
        for message in (
            b"Profiles (fix): retain overrides\n",
            b"EUI (chore): merge upstream release v10.2.8\r\n",
            b"EUI (chore): merge Retail changes into PTR; preserve settings",
        ):
            with self.subTest(message=message):
                policy.validate(message)

    def test_reject_references_bodies_and_malformed_subjects(self):
        prefix = b"Profiles (fix): retain overrides"
        for message in (
            prefix + b"\n\nFunctional details\n",
            prefix + b"\n\nSigned-off-by: Developer\n",
            prefix + b"\n\n",
            prefix + b" #4171",
            prefix + b" from PR 4171",
            prefix + b" from commit bf87f7e",
            prefix + b" https://github.com/upstream/project/pull/4171",
            prefix + b" bf87f7eb8f9198661059955b05755cfce53d6721",
            b"",
            b"Missing module prefix",
        ):
            with self.subTest(message=message), self.assertRaises(ValueError):
                policy.validate(message)

    def test_range_excludes_preexisting_and_inherited_commits(self):
        with tempfile.TemporaryDirectory() as root:
            env = dict(os.environ, GIT_AUTHOR_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.invalid",
                       GIT_COMMITTER_NAME="Fixture", GIT_COMMITTER_EMAIL="fixture@example.invalid")

            def git(*args):
                return subprocess.check_output(["git", "-C", root, *args], env=env).decode().strip()

            git("init", "--quiet")
            tree = git("write-tree")
            old = git("commit-tree", tree, "-m", "Historical body\n\nRetained")
            upstream = git("commit-tree", tree, "-p", old, "-m", "Upstream PR #123")
            merge = git("commit-tree", tree, "-p", old, "-p", upstream, "-m", "EUI (chore): merge release v2.0")
            bad = git("commit-tree", tree, "-p", merge, "-m", "EUI (fix): restore feature", "-m", "Forbidden body")
            git("update-ref", "refs/heads/fork", bad)
            # git -C is supplied through an isolated temporary current directory.
            previous = Path.cwd()
            try:
                os.chdir(root)
                self.assertEqual(policy.validate_range("git", old, merge, upstream), 1)
                with self.assertRaisesRegex(ValueError, bad):
                    policy.validate_range("git", old, bad, upstream)
            finally:
                os.chdir(previous)


if __name__ == "__main__":
    unittest.main()
