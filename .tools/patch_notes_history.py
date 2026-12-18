"""Compare the in-game patch-note version blocks without executing Lua."""

import argparse
import json
from pathlib import Path
import re


TABLE = "EllesmereUI._WHATSNEW_PATCHES = {"
TABLE_OPEN = re.compile(rb"^" + re.escape(TABLE.encode("ascii")) + rb"\r?\n", re.MULTILINE)
TABLE_CLOSE = re.compile(rb"^\}(?=\r?$)", re.MULTILINE)
HEADER = re.compile(
    r'^    \{\n(?:        --[^\n]*\n)*        version = "(\d+(?:\.\d+)+)",[ \t]*(?:--[^\n]*)?$',
    re.MULTILINE,
)


def version_blocks(source):
    lines = source.splitlines()
    if lines.count(TABLE) != 1:
        raise ValueError("Expected exactly one patch-note table")
    start = lines.index(TABLE) + 1
    try:
        end = lines.index("}", start)
    except ValueError as error:
        raise ValueError("Patch-note table has no closing line") from error
    table = "\n".join(lines[start:end])
    if not table.strip():
        return {}
    markers = list(HEADER.finditer(table))
    if not markers or table[:markers[0].start()].strip():
        raise ValueError("Unknown patch-note block structure")
    offsets = [marker.start() for marker in markers[1:]] + [len(table)]
    versions = {}
    for marker, stop in zip(markers, offsets):
        version = marker[1]
        body = table[marker.end():stop].strip("\n")
        if (version in versions or body.rstrip().split("\n")[-1] != "    },"
                or len(re.findall(r"^    \{", body, re.MULTILINE))):
            raise ValueError(f"Invalid or duplicate patch-note block: {version}")
        versions[version] = body
    return versions


def compare(previous, incoming, fork, confirmed_removed=()):
    added = incoming.keys() - previous.keys()
    missing = previous.keys() - incoming.keys()
    comparable = incoming.keys() & previous.keys()
    modified = sorted(version for version in comparable if previous[version] != incoming[version])
    fork_only = fork.keys() - incoming.keys()
    exact_moves = {}
    ambiguous = {}
    removed = []
    if set(confirmed_removed) - missing:
        raise ValueError("A confirmed removal must be absent from incoming upstream history")
    for version in sorted(missing):
        matches = sorted(new for new in added if incoming[new] == previous[version])
        if version in confirmed_removed:
            if matches:
                raise ValueError(f"The confirmed removal {version} has an exact incoming match")
            removed.append(version)
        elif len(matches) == 1 and sum(previous[old] == previous[version] for old in missing) == 1:
            exact_moves[version] = matches[0]
        elif matches or added or modified:
            # An edited or reordered block can also acquire a new version label.
            # Review the presented bodies before approving a deletion.
            ambiguous[version] = matches or sorted(added.union(modified))
        else:
            removed.append(version)
    return {
        "recommend_combine": bool(removed),
        "history_checkpoint_required": bool(missing or fork_only or modified),
        "added": sorted(added.difference(exact_moves.values())),
        "modified": modified,
        "reordered": [version for version in previous if version in comparable]
        != [version for version in incoming if version in comparable],
        "renamed_without_body_changes": exact_moves,
        "removed": removed,
        "removal_or_rename_review": ambiguous,
        "fork_blocks_for_review": {
            version: fork[version] for version in sorted(fork_only)
        },
        "fork_differences_on_retained_versions": sorted(
            version for version in fork.keys() & incoming.keys()
            if fork[version] != incoming[version]
        ),
    }


def table_span(data):
    starts = list(TABLE_OPEN.finditer(data))
    if len(starts) != 1:
        raise ValueError("Expected exactly one patch-note table")
    end = TABLE_CLOSE.search(data, starts[0].end())
    if end is None:
        raise ValueError("Patch-note table has no closing line")
    return starts[0].start(), end.end()


def combine_candidate(candidate, reviewed_table, incoming, approved_removed):
    start, end = table_span(candidate)
    first, last = table_span(reviewed_table)
    if reviewed_table[:first] or reviewed_table[last:].strip():
        raise ValueError("The reviewed file must contain only the patch-note table")
    versions = version_blocks(reviewed_table.decode("utf-8"))
    if approved_removed & versions.keys():
        raise ValueError("An approved removal is still in the proposed table")
    if list(versions) != list(incoming):
        raise ValueError("The proposed table must use the incoming version list and order")
    newline = b"\r\n" if candidate[start:end].startswith(TABLE.encode() + b"\r\n") else b"\n"
    table = reviewed_table[first:last].replace(b"\r\n", b"\n").replace(b"\n", newline)
    return candidate[:start] + table + candidate[end:]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("previous", "incoming", "fork"):
        parser.add_argument(arg, type=Path, help="Complete Lua source from the corresponding revision")
    parser.add_argument("--combine-approved", type=Path, metavar="TABLE",
                        help="Apply the reviewed table after the maintainer selects Combine")
    parser.add_argument("--candidate", type=Path, help="Complete integrated Lua source")
    parser.add_argument("--output", type=Path, help="New file for the approved candidate")
    parser.add_argument("--removed-version", action="append", default=[])
    parser.add_argument("--confirmed-removal", action="append", default=[],
                        help="Record a reviewed disappearance before making the recommendation")
    args = parser.parse_args()
    try:
        previous, incoming, fork = (
            version_blocks(path.read_text(encoding="utf-8-sig"))
            for path in (args.previous, args.incoming, args.fork)
        )
        if args.combine_approved:
            if not args.candidate or not args.output:
                parser.error("--combine-approved requires --candidate and --output")
            removed = set(args.removed_version)
            dropped = fork.keys() - incoming.keys()
            if dropped - removed:
                raise ValueError("Destination versions missing explicit approval: "
                                 + ", ".join(sorted(dropped - removed)))
            unknown = removed - (fork.keys() | previous.keys())
            if unknown:
                raise ValueError("Approved versions absent from both previous sources: "
                                 + ", ".join(sorted(unknown)))
            result = combine_candidate(args.candidate.read_bytes(), args.combine_approved.read_bytes(),
                                       incoming, removed)
            with args.output.open("xb") as output:
                output.write(result)
            return
        if args.candidate or args.output or args.removed_version:
            parser.error("application arguments require --combine-approved")
        result = compare(previous, incoming, fork, args.confirmed_removal)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    print(json.dumps(result, ensure_ascii=True, indent=2))


if __name__ == "__main__":
    main()
