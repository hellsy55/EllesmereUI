"""Report three-way path removals and verify incremental ZIP reconstruction."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import zipfile


def git(repo, executable, *args):
    result = subprocess.run([executable, '-C', str(repo), *args], capture_output=True, shell=False)
    if result.returncode:
        raise ValueError(f'Git {args[0]} failed ({result.returncode}): {result.stderr.decode(errors="replace")}')
    return result.stdout


def tree(repo, executable, revision):
    revision = git(repo, executable, 'rev-parse', '--verify', f'{revision}^{{tree}}').decode().strip()
    records = git(repo, executable, 'ls-tree', '-rz', revision).decode('utf-8').split('\0')
    paths = {}
    for record in filter(None, records):
        metadata, path = record.split('\t', 1)
        paths[path] = metadata
    return paths


def deletion_report(base, destination, incoming, candidate=None):
    removed = base.keys() - incoming.keys()
    added = incoming.keys() - base.keys()
    replacements = {}
    for path in sorted(added):
        replacements.setdefault(incoming[path], []).append(path)
    report = {
        'source_removals': [
            {'path': path, 'identical_new_paths': replacements.get(base[path], []),
             'fork_changed': path in destination and destination[path] != base[path]}
            for path in sorted(removed)
        ],
    }
    if candidate is not None:
        report['retained_source_removals'] = sorted(removed & candidate.keys())
        report['candidate_only_removals'] = sorted((destination.keys() & incoming.keys()) - candidate.keys())
        report['removed_fork_only_paths'] = sorted((destination.keys() - base.keys() - incoming.keys()) - candidate.keys())
    return report


def digest(data):
    return hashlib.sha256(data).hexdigest()


def inventory(root):
    files = {}
    for directory, dirs, names in os.walk(root):
        parent = Path(directory)
        for name in dirs + names:
            path = parent / name
            if path.is_symlink():
                raise ValueError(f'Symlink in snapshot: {path}')
        for name in names:
            path = parent / name
            files[path.relative_to(root).as_posix()] = digest(path.read_bytes())
    return files


def verify_zip(archive, before, after, target, purpose):
    deletion_key = 'deleted_files' if purpose == 'commit' else 'installer_deleted_files'
    removed = before.keys() - after.keys()
    changed = {path for path in after if before.get(path) != after[path]}
    with zipfile.ZipFile(archive) as package:
        meta = json.loads(package.comment)
        if meta.get('repository') != 'EllesmereUI':
            raise ValueError('Unexpected ZIP repository')
        records = meta.get(deletion_key)
        if not isinstance(records, list) or sorted(records) != sorted(removed):
            raise ValueError(f'Incorrect {deletion_key}; expected {sorted(removed)}')
        names = package.namelist()
        if len({name.casefold() for name in names}) != len(names) or set(names) != changed:
            raise ValueError('ZIP inventory does not match candidate changes')
        if package.testzip() is not None:
            raise ValueError('ZIP CRC validation failed')
        payload = {name: digest(package.read(name)) for name in names}
        reconstructed = {path: value for path, value in before.items() if path not in removed}
        reconstructed.update(payload)
        if reconstructed != after:
            raise ValueError('ZIP does not reconstruct the exact candidate bytes')
        if purpose == 'commit' or target == '12.2-PTR-features':
            protection = meta.get('file_protection', {})
            if (meta.get('schema_version') != 2 or protection.get('version') != 1
                    or protection.get('hash_mode') != 'sha256-raw-v1'
                    or protection.get('target_branch') != target):
                raise ValueError('Incorrect protected ZIP target or schema')
            if purpose == 'commit':
                expected = {
                    path: ('delete' if path in removed else 'replace' if path in before else 'add',
                           before.get(path), after.get(path)) for path in changed | removed
                }
                rows = protection.get('files', [])
                actual = {row['path']: (row['operation'], row['base_sha256'], row['final_sha256'])
                          for row in rows}
                if len(rows) != len(actual) or actual != expected:
                    raise ValueError('Commit ZIP protection differs from snapshot delta')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest='mode', required=True)
    audit = modes.add_parser('audit')
    audit.add_argument('--git', required=True, type=Path)
    audit.add_argument('--repo', type=Path, default=Path(__file__).resolve().parents[1])
    for argument in ('base', 'destination', 'incoming'):
        audit.add_argument('--' + argument, required=True)
    audit.add_argument('--candidate')
    archive = modes.add_parser('zip')
    for argument in ('before', 'after', 'archive'):
        archive.add_argument('--' + argument, required=True, type=Path)
    archive.add_argument('--target', required=True, choices=('new-features', '12.2-PTR-features'))
    archive.add_argument('--purpose', required=True, choices=('commit', 'installer'))
    args = parser.parse_args()
    try:
        if args.mode == 'audit':
            if not args.git.is_absolute() or not args.git.is_file():
                raise ValueError('An absolute native Git executable is required')
            paths = [tree(args.repo, str(args.git), rev) for rev in
                     (args.base, args.destination, args.incoming)]
            if args.candidate:
                paths.append(tree(args.repo, str(args.git), args.candidate))
            print(json.dumps(deletion_report(*paths), indent=2))
        else:
            if not args.before.is_dir() or not args.after.is_dir():
                raise ValueError('Both snapshot directories must exist')
            verify_zip(args.archive, inventory(args.before), inventory(args.after), args.target, args.purpose)
            print('ZIP reconstructs the exact candidate snapshot')
    except (ValueError, OSError, KeyError, TypeError, AttributeError, zipfile.BadZipFile) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
