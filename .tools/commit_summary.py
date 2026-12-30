"""Validate fork commit summaries and outgoing revision ranges."""
import argparse
import re
import subprocess
import sys
import unicodedata
from pathlib import Path

PREFIX = re.compile(r"[^():]+ \([a-z][a-z-]*\): \S")
REFERENCE = re.compile(
    r"(?:https?://|www\.|(?:github|gitlab)\.com[/:]|"
    r"#\s*\d+|\b(?:pr|pull request|commit|sha)\s*[:#-]?\s*\d+\b|"
    r"\b[0-9a-f]{7,64}\b)", re.IGNORECASE
)


def validate(data):
    # Git normally adds one terminal LF. A message file may have none or use CRLF.
    subject = data.decode("utf-8").replace("\r\n", "\n").removesuffix("\n")
    if not subject or any(unicodedata.category(c)[0] == "C" or c in "\u2028\u2029" for c in subject):
        raise ValueError("Commit message must contain exactly one subject and no body")
    if subject.strip() != subject or subject.endswith(".") or not PREFIX.match(subject):
        raise ValueError("Use an English Module (type): change subject")
    if REFERENCE.search(subject):
        raise ValueError("Keep upstream references in the review report")


def run_git(git, *args):
    return subprocess.run(
        [git, *args], check=True, capture_output=True,
    ).stdout


def validate_range(git, before, after, upstream):
    # Resolve all endpoints before constructing Git revision arguments.
    base, head, inherited = (
        run_git(git, "rev-parse", "--verify", "--end-of-options", ref + "^{commit}").decode().strip()
        for ref in (before, after, upstream)
    )
    commits = run_git(git, "rev-list", head, "^" + base, "^" + inherited, "--").splitlines()
    for raw_oid in commits:
        oid = raw_oid.decode()
        raw = run_git(git, "cat-file", "commit", oid)
        try:
            validate(raw.split(b"\n\n", 1)[1])
        except ValueError as error:
            raise ValueError(f"{oid}: {error}") from error
    return len(commits)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--message-file", type=Path)
    mode.add_argument("--outgoing", nargs=3, metavar=("BEFORE", "AFTER", "UPSTREAM"))
    parser.add_argument("--git", default="git", help="Path to the native Git executable")
    args = parser.parse_args()
    try:
        if args.message_file:
            validate(args.message_file.read_bytes())
            print("Commit subject passed.")
        else:
            count = validate_range(args.git, *args.outgoing)
            print(f"Validated {count} new fork commit message(s).")
    except subprocess.CalledProcessError as error:
        print(error.stderr.decode(errors="replace").strip(), file=sys.stderr)
        return 1
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
