"""Validate the load graph of a prepared AddOns distribution."""
import argparse
import json
import posixpath
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from xml.parsers import expat

import normalize_tocs as tocs


def load_path(parent, value):
    value = value.replace('\\', '/')
    if value.startswith('/'):
        raise ValueError(f'Absolute load path: {value}')
    if value.lower().startswith('interface/'):
        parts = value.split('/', 2)
        if len(parts) == 3 and parts[1].lower() == 'addons':
            value = parts[2]
        else:
            # Blizzard-owned Interface paths are outside this distribution.
            return None
    else:
        value = posixpath.join(parent, value)
    result = posixpath.normpath(value)
    if result in ('.', '..') or result.startswith('../') or ':' in result:
        raise ValueError(f'Unsafe load path: {value}')
    return result


def toc_entries(data, client):
    for line in data.decode('utf-8-sig').splitlines():
        line = line.strip()
        if not line or line.startswith('#'):
            continue
        path, _, directives = line.partition('[')
        allowed = re.search(r'\[?AllowLoadGameType\s+([^\]]+)\]', directives, re.I)
        excluded = re.search(r'\[?ExcludeLoadGameType\s+([^\]]+)\]', directives, re.I)
        if allowed and client not in re.split(r'[,\s]+', allowed[1].strip().lower()):
            continue
        if excluded and client in re.split(r'[,\s]+', excluded[1].strip().lower()):
            continue
        yield path.strip()


def xml_entries(data):
    parser = expat.ParserCreate(namespace_separator='}')
    entries = []

    def element(tag, attrs):
        if tag.rsplit('}', 1)[-1] in ('Include', 'Script') and 'file' in attrs:
            entries.append(attrs['file'])

    def reject_doctype(*args):
        raise ValueError('DOCTYPE is unsupported in addon XML')

    parser.StartElementHandler = element
    parser.StartDoctypeDeclHandler = reject_doctype
    parser.Parse(data, True)
    return entries


def required_addons(data):
    dependencies = set()
    for line in data.decode('utf-8-sig').splitlines():
        match = re.match(r'^##\s*(?:Dependencies|RequiredDeps)\s*:\s*(.*)', line, re.I)
        if match:
            dependencies.update(re.split(r'[,\s]+', match[1].strip()))
    return dependencies


def check_load_graph(files, read, manifests, watched=None):
    """Return deterministic diagnostics for both supported game types."""
    errors = set()
    folded = {}
    for path in sorted(files):
        previous = folded.setdefault(path.casefold(), path)
        if previous != path:
            errors.add(f'Case collision: {previous} and {path}')
    packaged_addons = {path.partition('/')[0].casefold() for path in files}

    def walk(source, entries, active, visited, dependencies):
        for value in entries:
            try:
                target = load_path(posixpath.dirname(source), value)
                if target is None:
                    continue
                if watched and target in watched:
                    watched[target].add(source)
                if target not in files:
                    addon = target.partition('/')[0]
                    external = value.replace('\\', '/').lower().startswith('interface/addons/')
                    if external and addon in dependencies and addon.casefold() not in packaged_addons:
                        continue
                    hint = folded.get(target.casefold())
                    detail = f' (actual casing: {hint})' if hint else ''
                    errors.add(f'{source}: missing load path {target}{detail}')
                    continue
                if target in active:
                    errors.add(f'{source}: cyclic XML inclusion of {target}')
                    continue
                if target.lower().endswith('.xml') and target not in visited:
                    visited.add(target)
                    walk(target, xml_entries(read(target)), active | {target}, visited, dependencies)
            except (ValueError, expat.ExpatError) as error:
                errors.add(f'{source}: {value}: {error}')

    camelot_roots = {posixpath.dirname(name) for name, kind in manifests.items()
                     if kind == 'camelot'}
    for client in ('standard', 'camelot'):
        for name, kind in sorted(manifests.items()):
            parent = posixpath.dirname(name)
            if kind not in ('shared', 'retail' if client == 'standard' else 'camelot'):
                continue
            if client == 'camelot' and kind == 'shared' and parent in camelot_roots:
                continue
            if name not in files:
                errors.add(f'Missing packaged manifest: {name}')
                continue
            data = read(name)
            entries = list(toc_entries(data, client))
            if parent + '/Bindings.xml' in files:
                entries.append('Bindings.xml')
            walk(name, entries, set(), set(), required_addons(data))
    return sorted(errors)


def prepared_errors(root, manifests, watched=None):
    files = {path.relative_to(root).as_posix() for path in root.rglob('*') if path.is_file()}
    return check_load_graph(files, lambda name: (root / name).read_bytes(), manifests, watched)


def check_distribution(root, target, powershell, removals=()):
    # Use the shipping snapshot packager and inspect the resulting AddOns tree.
    from release_manifest import check_source, package_layout

    _, classification = check_source(root, target, policy_path=root / '.tools' / 'toc_policy.json')
    mapped, _ = package_layout(root)
    manifests = {}
    for path, kind in classification.items():
        name = mapped(path)
        if name and kind != 'embedded':
            if name in manifests:
                raise ValueError(f'Duplicate packaged manifest: {name}')
            manifests[name] = kind
    if not manifests:
        raise ValueError('No active addon manifests in distribution')
    watched = {name: set() for path in removals if (name := mapped(path))}
    script = Path(__file__).resolve().parent / 'prepare_distribution.ps1'
    with tempfile.TemporaryDirectory(prefix='eui-distribution-') as temporary:
        stage = Path(temporary)
        subprocess.run([powershell, '-NoProfile', '-NonInteractive', '-File', str(script),
                        str(root), str(stage), target], check=True)
        errors = prepared_errors(stage, manifests, watched)
    for name, consumers in sorted(watched.items()):
        for consumer in sorted(consumers):
            print(f'Active reference to a source removal: {consumer} -> {name}')
    return errors


def main():
    from audit_pkgmeta import resolve_powershell

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument('--target', required=True)
    parser.add_argument('--phase', choices=('baseline', 'candidate', 'sync-b-source'), required=True)
    parser.add_argument('--powershell')
    parser.add_argument('--removal-report', type=Path,
                        help='Report surviving load references from the frozen deletion inventory')
    args = parser.parse_args()
    try:
        tocs.require_target(tocs.load_policy()[0], args.target)
        if args.phase == 'sync-b-source' and args.target != 'new-features':
            raise ValueError('Sync B source must use the Retail target')
        removals = ()
        if args.removal_report:
            report = json.loads(args.removal_report.read_text(encoding='utf-8-sig'))
            removals = [entry['path'] for entry in report['source_removals']]
        errors = check_distribution(args.root.resolve(), args.target,
                                    resolve_powershell(args.powershell), removals)
        if errors:
            raise ValueError('\n'.join(errors))
    except (ValueError, OSError, KeyError, TypeError, expat.ExpatError, subprocess.CalledProcessError) as error:
        print(f'{args.phase} ({args.target}): {error}', file=sys.stderr)
        return 1
    print(f'{args.phase} ({args.target}): prepared distribution load graph passed')
    return 0


if __name__ == '__main__':
    sys.exit(main())
