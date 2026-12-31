"""Build an offline protected XPTR installer from two verified snapshots."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
BRANCH = "12.2-PTR-features"
REF = "refs/remotes/origin/" + BRANCH
README = "EllesmereUI/Libs/LibDataBroker-1.1/README.textile"
POLICY = ".tools/toc_policy.json"


def git(repo, *args):
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith("GIT_")}
    env.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
               GIT_OPTIONAL_LOCKS="0", GIT_TERMINAL_PROMPT="0")
    exe = shutil.which("git")
    if not exe:
        raise ValueError("Native Git is required")
    return subprocess.check_output([str(Path(exe).resolve()), "-C", str(repo),
                                    "--no-replace-objects", "-c", "core.autocrlf=false",
                                    "-c", "protocol.allow=never", *args], env=env)


def prove(repo, base, final):
    if Path(os.fsdecode(git(repo, "rev-parse", "--show-toplevel").strip())).resolve() != repo:
        raise ValueError("Expected the exact checkout root")
    origin = git(repo, "remote", "get-url", "--all", "origin").decode().strip()
    if not re.fullmatch(r"(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)hellsy55/EllesmereUI(?:\.git)?/?", origin):
        raise ValueError("Unexpected origin")
    if git(repo, "rev-parse", "--is-shallow-repository").strip() != b"false":
        raise ValueError("Shallow checkout is not valid proof")
    for item in ("info/grafts", "objects/info/alternates"):
        resolved = Path(os.fsdecode(git(repo, "rev-parse", "--git-path", item).strip()))
        if (repo / resolved).exists():
            raise ValueError(f"Unsupported proof repository: {item}")
    objects = Path(os.fsdecode(git(repo, "rev-parse", "--git-path", "objects/pack").strip()))
    if any((repo / objects).glob("*.promisor")):
        raise ValueError("Offline proof cannot use promisor objects")
    head = git(repo, "rev-parse", "--verify", REF + "^{commit}").decode().strip()
    for revision in (base, final):
        if git(repo, "cat-file", "-t", revision).strip() != b"commit":
            raise ValueError("Each snapshot must identify a Git commit")
    if base == final:
        raise ValueError("The base must be a strict ancestor of the final revision")
    git(repo, "merge-base", "--is-ancestor", base, final)
    git(repo, "merge-base", "--is-ancestor", final, head)
    baseline_policy = json.loads(git(repo, "show", head + ":" + POLICY))
    for revision in (base, final):
        policy = json.loads(git(repo, "show", revision + ":" + POLICY))
        if (policy["targets"][BRANCH], policy["camelot_interface"]) != (
                baseline_policy["targets"][BRANCH], baseline_policy["camelot_interface"]):
            raise ValueError("TOC Interface policy differs from the verified branch")
    return head


def safe_components(name):
    parts = name.rstrip("/").split("/")
    for part in parts:
        if (not part or part in (".", "..") or part.rstrip(" .") != part
                or re.search(r'[\x00-\x1f"<>|:*?\\]', part)
                or re.match(r"^(CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(?:\.|$)", part, re.I)):
            raise ValueError(f"Unsafe path: {name}")
    return parts


def unpack_native(archive, source):
    entries = {}
    with zipfile.ZipFile(archive) as data:
        for entry in data.infolist():
            parts = safe_components(entry.filename)
            mode = (entry.external_attr >> 16) & 0o170000
            key = "/".join(parts).casefold()
            if key in entries or mode not in (0, stat.S_IFDIR if entry.is_dir() else stat.S_IFREG):
                raise ValueError(f"Unsafe archive member: {entry.filename}")
            entries[key] = entry.is_dir()
        for key in entries:
            parents = key.split("/")[:-1]
            if any(entries.get("/".join(parents[:i])) is False for i in range(1, len(parents)+1)):
                raise ValueError(f"Archive directory collision: {key}")
        data.extractall(source)


def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def inventory(root):
    seen = set()
    result = {}
    for path in sorted(root.rglob("*")):
        name = path.relative_to(root).as_posix()
        safe_components(name)
        status = path.lstat()
        if path.is_symlink() or getattr(status, "st_file_attributes", 0) & 0x400 or name.casefold() in seen:
            raise ValueError(f"Unsafe prepared entry: {name}")
        seen.add(name.casefold())
        if stat.S_ISREG(status.st_mode):
            result[name] = digest(path)
        elif not stat.S_ISDIR(status.st_mode):
            raise ValueError(f"Unsupported prepared entry: {name}")
    return result


def check_delta(base, final):
    aliases = {name.casefold(): name for name in final}
    removed = {}
    for old, value in base.items():
        new = aliases.get(old.casefold())
        if new == old:
            continue
        if old.casefold().endswith(".toc"):
            raise ValueError(f"TOC removal or rename is unsupported: {old}")
        if new and old.rpartition("/")[0] != new.rpartition("/")[0]:
            raise ValueError(f"Case-only directory rename is unsupported: {old}")
        if not new:
            removed[old] = value
    return removed


def verify(path, expected, locator):
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)) or set(names) != expected.keys():
            raise ValueError("ZIP inventory differs")
        if json.loads(archive.comment) != locator:
            raise ValueError("Protected locator differs")
        for name, value in expected.items():
            with archive.open(name) as stream:
                if hashlib.file_digest(stream, "sha256").hexdigest() != value:
                    raise ValueError(f"ZIP bytes differ: {name}")


def build(repo, base_revision, final_revision, output, reference, report=None):
    head = prove(repo, base_revision, final_revision)
    locator = dict(eui_snapshot_export=2, repository="hellsy55/EllesmereUI", branch=BRANCH,
                   base_revision=base_revision, revision=final_revision)
    pwsh = shutil.which("pwsh")
    if not pwsh:
        raise ValueError("PowerShell 7 (pwsh) is required")
    with tempfile.TemporaryDirectory(prefix="eui-cloud-proof-") as directory:
        work = Path(directory)
        stages = []
        for name, revision in (("base", base_revision), ("final", final_revision)):
            archive = work / (name + ".zip")
            git(repo, "archive", "--format=zip", f"--output={archive}", revision)
            source = work / (name + "-source")
            source.mkdir()
            unpack_native(archive, source)
            if (source / POLICY).read_bytes() != git(repo, "show", revision + ":" + POLICY):
                raise ValueError("Snapshot policy bytes differ from the verified Git blob")
            stage = work / (name + "-stage")
            stage.mkdir()
            subprocess.run([pwsh, "-NoProfile", "-NonInteractive", "-File",
                            str(HERE / "prepare.ps1"), "-Source", str(source), "-Staging", str(stage)],
                           check=True)
            stages.append(stage)
        base, final = map(inventory, stages)
        removed = check_delta(base, final)
        if reference is not None:
            if removed != reference["removed"]:
                raise ValueError("Distributed deletion paths or base hashes differ")
            if final != reference["files"]:
                mismatched = sorted(name for name in final.keys() | reference["files"].keys()
                                    if final.get(name) != reference["files"].get(name))
                raise ValueError(f"Prepared payload differs at {len(mismatched)} paths: {mismatched[:20]}")
        if README in final:
            readme = stages[1] / README
            if readme.read_bytes() != git(repo, "show", final_revision + ":" + README.split("/", 1)[1]):
                raise ValueError("README.textile differs byte for byte from the final Git blob")
        if prove(repo, base_revision, final_revision) != head:
            raise ValueError("Verified branch reference changed during the build")
        with tempfile.TemporaryDirectory(prefix=".eui-output-", dir=output.parent) as pending:
            archive = Path(pending) / output.name
            with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED, allowZip64=False) as result:
                result.comment = json.dumps(locator, separators=(",", ":")).encode("ascii")
                for name in final:
                    result.write(stages[1] / name, name)
            verify(archive, final, locator)
            result = dict(status="PASS", head=head, locator=locator, files=final,
                          removed=removed, readme_sha256=final.get(README),
                          archive_sha256=digest(archive))
            if report is None:
                os.link(archive, output)
                return result

            evidence = Path(pending) / "evidence.json"
            result["archive_name"] = output.name
            evidence.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
            os.link(evidence, report)
            try:
                os.link(archive, output)
            except OSError:
                if report.exists() and report.samefile(evidence):
                    report.unlink()
                raise
            return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--base", required=True)
    parser.add_argument("--final", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--reference", type=Path, help="Independently verified fixture inventory")
    parser.add_argument("--report", type=Path,
                        help="Write full evidence to an unused sibling JSON file and print a compact result")
    args = parser.parse_args()
    output = args.output.resolve()
    if (output.exists() or not output.parent.is_dir()
            or not re.fullmatch(r"EllesmereUI_[A-Za-z0-9._-]+_XPTR_installer\.zip", output.name)):
        parser.error("Use an unused EllesmereUI XPTR installer path in an existing directory")
    if any(not re.fullmatch("[0-9a-f]{40}", revision) for revision in (args.base, args.final)):
        parser.error("Use full lowercase Git SHAs")
    report = args.report.resolve() if args.report else None
    if report is not None and (report.parent != output.parent or report == output
                               or report.suffix.lower() != ".json" or report.exists()):
        parser.error("Use an unused sibling .json evidence path distinct from the output")
    try:
        repo = args.repo.resolve()
        if output.is_relative_to(repo):
            raise ValueError("Output must stay outside the repository")
        reference = json.loads(args.reference.read_bytes()) if args.reference else None
        result = build(repo, args.base, args.final, output, reference, report)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"FAIL: {error}\n")
    if report is None:
        print(json.dumps(result, indent=2))
    else:
        print(json.dumps(dict(status=result["status"], locator=result["locator"],
                              files=len(result["files"]), removed=len(result["removed"]),
                              archive_sha256=result["archive_sha256"], report=str(report)),
                         separators=(",", ":")))
