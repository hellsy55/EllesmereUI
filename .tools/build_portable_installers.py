"""Adapt the supplied portable installers without changing their transaction records."""
import argparse
from pathlib import Path, PurePosixPath
import re
import zipfile

from normalize_tocs import load_policy, require_confirmed_interface

ROOT = Path(__file__).resolve().parents[1]
PTR_TARGET = '12.2-PTR-features'


def adapt(text, target):
    start = text.index("    $core = Join-Path $stage 'EllesmereUI'")
    end = text.index('    foreach ($file in Get-ChildItem -LiteralPath $stage', start)
    message = "    Write-Host 'Normalizing text files"
    if message in text[start:end]:
        end = text.index(message, start)
    text = text[:start] + ("    New-Item -ItemType Directory -Path $stage -ErrorAction Stop | Out-Null\n"
                           f"    $null = New-EuiPackage -Source $source -Staging $stage -Target '{target}' -ForInstall\n") + text[end:]
    for old, new in [('Copy-Tree $Stage $staging', 'Copy-Tree $Stage $staging -Exact'),
                     ('Copy-Tree $stage $OutputPath', 'Copy-Tree $stage $OutputPath -Exact')]:
        if text.count(old) != 1:
            raise ValueError('Unexpected portable copy boundary: ' + old)
        text = text.replace(old, new)
    # PrepareOnly must not merge with a stale output or overwrite an existing directory.
    text = text.replace("    $work = Join-Path ([IO.Path]::GetTempPath())", """    if ($PrepareOnly -and (Test-Path -LiteralPath $OutputPath)) { throw 'PrepareOnly requires a new output directory.' }
    $work = Join-Path ([IO.Path]::GetTempPath())""", 1)
    insertion = """
. (Join-Path $PSScriptRoot 'eui-package.ps1')
function Invoke-Robocopy {
    param([string]$Source, [string]$Destination, [string[]]$ExtraArgs = @())
    & robocopy.exe $Source $Destination /E /MT:16 /R:2 /W:1 /NFL /NDL /NJH /NJS /NC /NS @ExtraArgs | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Package copy failed: $LASTEXITCODE" }
}
"""
    pos = text.index('$work = $null')
    text = text[:pos] + insertion + text[pos:]
    # Use the hardened archive validator before extraction, retaining the portable record format.
    text = text.replace('    Assert-ArchiveEntries $ArchivePath', '    Assert-EuiArchive $ArchivePath')
    return text


def exporter(text):
    needle = '        foreach ($file in Get-ChildItem -LiteralPath $Prepared -Recurse -File -Force) {'
    start = text.index(needle)
    end = text.index('    } finally {', start)
    text = text[:end] + """        $payloadFiles = @(Get-ChildItem -LiteralPath $Prepared -Recurse -File -Force)
        if (@($zip.Entries | Where-Object { -not $_.FullName.EndsWith('/') }).Count -ne $payloadFiles.Count) { throw 'Export file count differs from prepared payload.' }
        foreach ($file in $payloadFiles) {
            $relative = Get-ZipRelativePath -Root $Prepared -FullPath $file.FullName
            $entry = $zip.GetEntry($relative)
            if ($entry.Length -ne $file.Length) { throw "Export size differs: $relative" }
            $stream = $entry.Open(); $sha = [Security.Cryptography.SHA256]::Create()
            try { $hash = ([BitConverter]::ToString($sha.ComputeHash($stream))).Replace('-','') }
            finally { $stream.Dispose(); $sha.Dispose() }
            if ($hash -cne (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash) { throw "Export hash differs: $relative" }
        }
""" + text[end:]
    return text


def correct_portable(text, target):
    # This migration accepts both original adapters and our earlier generated bundle.
    approved_call = f"    $archiveRoot = Assert-EuiPortableArchive $ArchivePath '{target}'"
    if approved_call in text:
        forwarded_archive = ("-ArchivePath '$quotedArchive'" in text
                             or """'-ArchivePath', ('"' + $ArchivePath + '"')""" in text)
        if (text.count(approved_call) != 1 or text.count('Invoke-EuiWriteProbe $addons') != 1
                or text.index('Invoke-EuiWriteProbe $addons') < text.index('[void](Get-PreparedFolders $stage)')
                or not forwarded_archive):
            raise ValueError('Unexpected corrected portable boundaries')
        return text
    archive_call = '    Assert-EuiArchive $ArchivePath'
    if text.count(archive_call) != 1:
        raise ValueError('Unexpected archive validation boundary')
    text = text.replace(archive_call, approved_call, 1)
    root_block = """    $roots = @(Get-ChildItem -LiteralPath $extracted -Directory)
    if ($roots.Count -ne 1) { throw 'Unexpected download structure.' }
    $source = $roots[0].FullName"""
    if text.count(root_block) != 1:
        raise ValueError('Unexpected extracted root boundary')
    text = text.replace(root_block, '    $source = Get-EuiPortableSource $extracted $archiveRoot', 1)
    start = text.index("        $probe = Join-Path $addons ")
    end = text.index('    } elseif (-not $ArchivePath', start)
    probe = text[start:end]
    expected = """        try {
            New-Item -ItemType Directory -Path $probe | Out-Null
            Remove-Item -LiteralPath $probe -Force
        } catch [UnauthorizedAccessException] {"""
    probe_start = probe.index('        try {')
    probe = probe[probe_start:]
    if expected not in probe:
        raise ValueError('Unexpected write probe boundary')
    probe = probe.replace(expected, """        try {
            Invoke-EuiWriteProbe $addons
        } catch [UnauthorizedAccessException] {""", 1)
    # Reuse the already downloaded archive after elevation; the child validates it again.
    marker = '            $command = "& \'$quotedPath\' -AddOnsPath'
    if marker not in probe:
        raise ValueError('Unexpected elevation boundary')
    probe = probe.replace(marker, "            $quotedArchive = $ArchivePath.Replace(\"'\", \"''\")\n" + marker, 1)
    probe = probe.replace("-ReportPath '$quotedResult';", "-ReportPath '$quotedResult' -ArchivePath '$quotedArchive';", 1)
    text = text[:start] + text[end:]
    transaction = '        $installResult = Install-Prepared $stage $addons'
    if text.count(transaction) != 1:
        raise ValueError('Unexpected portable transaction boundary')
    text = text.replace(transaction, probe + transaction, 1)
    text = text.replace('    if (-not $PrepareOnly) {\n        $ArchivePath = Join-Path $work',
                        '    if (-not $PrepareOnly -and -not $ArchivePath) {\n        $ArchivePath = Join-Path $work', 1)
    return text


def bind_portable_snapshot(text, target):
    # Refuse unknown templates rather than leave a mutable or unverified path.
    begin = text.index('    if (-not $PrepareOnly -and -not $ArchivePath) {')
    end_marker = '    $source = Get-EuiPortableSource $extracted $archiveRoot'
    end = text.index(end_marker, begin) + len(end_marker)
    text = text[:begin] + (
        "    $extracted = Join-Path $work 'extracted'\n"
        f"    $snapshot = Expand-EuiTrustedSnapshot -Branch '{target}' -Work $work -Extracted $extracted `\n"
        "        -ArchivePath $ArchivePath -ExpectedRevision $ExpectedRevision -ExpectedDigest $ExpectedDigest\n"
        "    $ArchivePath = $snapshot.Archive\n"
        "    $archiveRoot = $snapshot.Root\n"
        "    $source = $snapshot.Source"
    ) + text[end:]
    parameter = '[string]$ReportPath)'
    if text.count(parameter) != 1:
        raise ValueError('Unexpected portable parameter declaration')
    text = text.replace(parameter, '[string]$ReportPath, [string]$ExpectedRevision, [string]$ExpectedDigest)')
    helper = ". (Join-Path $PSScriptRoot 'eui-package.ps1')"
    if text.count(helper) != 1:
        raise ValueError('Unexpected portable helper import')
    text = text.replace(helper, helper + "\n. (Join-Path $PSScriptRoot 'eui-snapshot.ps1')")
    record = '-SnapshotRoot $archiveRoot'
    if text.count(record) == 1:
        text = text.replace(record, record + ' -VerifiedRevision $snapshot.Revision -VerifiedDigest $snapshot.Digest')
    elif 'Write-AddonSourceRecord' in text:
        raise ValueError('Unexpected snapshot record boundary')
    explicit = """'-ArchivePath', ('"' + $ArchivePath + '"')"""
    quoted = "-ArchivePath '$quotedArchive'"
    if text.count(explicit) == 1:
        return text.replace(explicit, explicit + """,
                '-ExpectedRevision', $snapshot.Revision, '-ExpectedDigest', $snapshot.Digest""")
    if text.count(quoted) == 1:
        return text.replace(quoted, quoted + ' -ExpectedRevision $($snapshot.Revision) -ExpectedDigest $($snapshot.Digest)')
    raise ValueError('Unexpected archive elevation arguments')


def bind_export_snapshot(text):
    original = """    $commitSha = Resolve-AddonGitHubSnapshot -Repository $repository -Branch $branch
    if ($commitSha) { Write-Host "Commit selected: $commitSha" -ForegroundColor Cyan }
    Download-AddonGitHubArchive -Repository $repository -Branch $branch -CommitSha $commitSha -Destination $archive"""
    replacement = """    if ($repository -ceq 'EllesmereUI') {
        . (Join-Path $PSScriptRoot 'eui-package.ps1')
        . (Join-Path $PSScriptRoot 'eui-snapshot.ps1')
        $commitSha = Get-EuiSnapshotRevision $branch
        $null = Get-EuiPublishedPolicy $branch $commitSha
        Receive-EuiPinnedArchive $commitSha $archive
    } else {
        $commitSha = Resolve-AddonGitHubSnapshot -Repository $repository -Branch $branch
        Download-AddonGitHubArchive -Repository $repository -Branch $branch -CommitSha $commitSha -Destination $archive
    }"""
    if text.count(original) != 1:
        raise ValueError('Unexpected exporter snapshot boundaries')
    return text.replace(original, replacement)


def bind_export_name(text):
    old = "$targetSuffix = if ($Package -eq 'PTREUI') { '_PTR' } else { '' }"
    active = "$targetSuffix = if ($Package -eq 'PTREUI') { '_XPTR' } else { '' }"
    if text.count(old) + text.count(active) != 1:
        raise ValueError('Unexpected portable exporter filename boundary')
    candidate = "$candidate = Join-Path $outputDir ($zipStem + $suffix + '.zip')"
    named = """$candidateStem = if ($repository -ceq 'EllesmereUI') {
            [regex]::Replace($zipStem, '(_XPTR_installer|_installer)$', ($suffix + '$1'))
        } else { $zipStem + $suffix }
        $candidate = Join-Path $outputDir ($candidateStem + '.zip')"""
    if text.count(candidate) + text.count(named) != 1:
        raise ValueError('Unexpected portable exporter duplicate-name boundary')
    return text.replace(old, active).replace(candidate, named)


def bind_destination(text, target):
    client = '_xptr_' if target == PTR_TARGET else '_retail_'
    probe = 'Invoke-EuiWriteProbe $addons'
    guard = (f"if ($addons -inotmatch '\\\\{client}\\\\Interface\\\\AddOns$') "
             "{ throw 'Wrong client AddOns directory for this EUI installer.' }")
    if text.count(probe) != 1 or (guard in text and text.count(guard) != 1):
        raise ValueError('Unexpected portable destination validation boundary')
    if guard in text:
        return text
    line = re.compile(r'(?m)^([ ]*)' + re.escape(probe) + '$')
    text, count = line.subn(lambda match: match[1] + guard + '\n' + match[0], text)
    if count != 1:
        raise ValueError('Missing portable destination validation boundary')
    return text


def build(source, output, ptr, refresh=False):
    if output.resolve().is_relative_to(ROOT):
        raise ValueError('Portable ZIPs must be outside the checkout')
    if output.exists():
        raise ValueError('Output already exists')
    script = 'Install-EUI-PTR.ps1' if ptr else 'Install-EUI-Retail.ps1'
    target = PTR_TARGET if ptr else 'new-features'
    require_confirmed_interface(load_policy()[0], target)
    with zipfile.ZipFile(source) as archive:
        roots = {n.split('/')[0] for n in archive.namelist()}
        if len(roots) != 1:
            raise ValueError('Expected one portable root')
        prefix = roots.pop() + '/'
        entries = {}
        seen = set()
        for info in archive.infolist():
            p = PurePosixPath(info.filename)
            if p.is_absolute() or '..' in p.parts or '\\' in info.filename or ':' in info.filename:
                raise ValueError('Unsafe input ZIP path')
            if info.filename.casefold() in seen or (info.external_attr >> 16) & 0o170000 == 0o120000:
                raise ValueError('Duplicate or link in ZIP')
            seen.add(info.filename.casefold())
            if info.is_dir():
                continue
            # Historical exports are not installer dependencies; keep original archives untouched.
            if info.filename.startswith(prefix + 'Installable ZIP/'):
                continue
            entries[info.filename] = archive.read(info)
        for name in (script, 'Export-InstallableZIP.ps1'):
            key = prefix + name
            text = entries[key].decode('utf-8-sig').replace('\r\n', '\n')
            text = re.sub(r'12\.\d+(?:\.\d+)?-PTR-features', PTR_TARGET, text)
            if name == script and ptr:
                text = re.sub(r'\(12\.\d+(?:\.\d+)? PTR\)', '(12.2 PTR)', text)
            if refresh:
                if prefix + 'PACKAGING.txt' not in entries:
                    raise ValueError('Refresh requires a previously generated shared-helper bundle')
                if name == script and f"New-EuiPackage -Source $source -Staging $stage -Target '{target}'" not in text:
                    raise ValueError('Refresh bundle has an unexpected target/preparation adapter')
                if name != script and 'Export hash differs: $relative' not in text:
                    raise ValueError('Refresh bundle lacks validated exporter boundaries')
                if name == script:
                    preparation = f"New-EuiPackage -Source $source -Staging $stage -Target '{target}'"
                    if text.count(preparation) != 1:
                        raise ValueError('Refresh requires exactly one preparation call')
                    if f'{preparation} -ForInstall' not in text:
                        text = text.replace(preparation, f'{preparation} -ForInstall', 1)
            else:
                text = adapt(text, target) if name == script else exporter(text)
            if name == script:
                if 'Expand-EuiTrustedSnapshot -Branch ' not in text:
                    text = bind_portable_snapshot(correct_portable(text, target), target)
                elif (text.count(f"Expand-EuiTrustedSnapshot -Branch '{target}'") != 1
                      or 'Download-AddonGitHubArchive' in text
                      or '-ExpectedDigest' not in text):
                    raise ValueError('Unexpected existing snapshot binding')
            elif 'Receive-EuiPinnedArchive $commitSha $archive' not in text:
                text = bind_export_snapshot(text)
            if name == script and 'Convert-EuiPortableText $stage' not in text:
                normalization = re.compile(
                    r"(?m)^    foreach \([^\n]*\$stage[^\n]*\.lua[^\n]*\n"
                    r"(?:^        [^\n]*\n)+^    }"
                )
                text, count = normalization.subn('    Convert-EuiPortableText $stage', text)
                if count != 1:
                    raise ValueError('Unexpected portable text normalization boundary')
            if name == script:
                text = bind_destination(text, target)
            if name == 'Export-InstallableZIP.ps1':
                text = bind_export_name(text)
                marker = '    New-PortableAddonZip -Source $prepared -Destination $tempZip'
                if text.count(marker) != 1:
                    raise ValueError('Unexpected exporter ZIP creation boundary')
                if 'Set-EuiExportSnapshotComment $tempZip' not in text:
                    text = text.replace(marker, marker + "\n    if ($installer) { Set-EuiExportSnapshotComment $tempZip $branch $commitSha }")
            entries[key] = b'\xef\xbb\xbf' + text.replace('\n', '\r\n').encode('utf-8')
        snapshot_helper = prefix + 'github-snapshot.ps1'
        if snapshot_helper in entries:
            helper = re.sub(rb'12\.\d+(?:\.\d+)?-PTR-features',
                            PTR_TARGET.encode('ascii'), entries[snapshot_helper])
            if b'$VerifiedRevision' not in helper:
                parameter = b'[string]$AddOnsPath, [string]$SnapshotRoot)'
                record = b'Commit = $commit'
                if helper.count(parameter) != 1 or helper.count(record) != 1:
                    raise ValueError('Unexpected snapshot record template')
                helper = helper.replace(parameter, parameter[:-1] + b', [string]$VerifiedRevision, [string]$VerifiedDigest)')
                separator = b'\r\n' if b'\r\n' in helper else b'\n'
                helper = helper.replace(record, b'Commit = $(if ($VerifiedRevision) { $VerifiedRevision } else { $commit })'
                                        + separator + b'            ArchiveSha256 = $VerifiedDigest')
            entries[snapshot_helper] = helper
        ptr_readme = prefix + 'README-PTR.txt'
        if ptr and ptr_readme in entries:
            readme = re.sub(rb'12\.\d+(?:\.\d+)?-PTR-features', PTR_TARGET.encode('ascii'), entries[ptr_readme])
            entries[ptr_readme] = re.sub(rb'12\.\d+(?:\.\d+)? PTR / XPTR', b'12.2 PTR / XPTR', readme)
        retail_readme = prefix + 'README.txt'
        if not ptr and retail_readme in entries:
            entries[retail_readme] = re.sub(
                rb'12\.\d+(?:\.\d+)?-PTR-features', PTR_TARGET.encode('ascii'), entries[retail_readme]
            )
        for helper in ('eui-package.ps1', 'eui-install-safety.ps1', 'eui-snapshot.ps1'):
            entries[prefix + helper] = (ROOT / '.tools/install' / helper).read_bytes()
        entries[prefix + 'PACKAGING.txt'] = (
            'Packaging uses the downloaded snapshot .pkgmeta and .tools/toc_policy.json.\r\n'
            'Only literal relative paths are supported; unsupported YAML and directives fail closed.\r\n'
            'Libraries are taken from the snapshot, never downloaded from externals.\r\n'
            'Historical Installable ZIP exports are omitted; regenerate with the exporter.\r\n'
            'Portable record locations, formats and transaction routines remain unchanged.\r\n'
            'The repository transaction helper is bundled for path/archive/payload validation only.\r\n'
        ).encode('ascii')
        with zipfile.ZipFile(output, 'x', compression=zipfile.ZIP_DEFLATED) as result:
            for name, data in sorted(entries.items()):
                result.writestr(name, data)
    return output


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--ptr', action='store_true')
    parser.add_argument('--refresh', action='store_true', help='Refresh helpers in a previously generated bundle')
    args = parser.parse_args()
    print(build(args.input, args.output, args.ptr, args.refresh))
