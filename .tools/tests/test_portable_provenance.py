"""Exercise the production gate and portable template binding without network access."""
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import build_portable_installers as builder


def installer(target):
    return f"""param([string]$ReportPath)
. (Join-Path $PSScriptRoot 'eui-package.ps1')
    if (-not $PrepareOnly -and -not $ArchivePath) {{
        Download-AddonGitHubArchive
    }}
    $archiveRoot = Assert-EuiPortableArchive $ArchivePath '{target}'
    $source = Get-EuiPortableSource $extracted $archiveRoot
    $null = New-EuiPackage -Source $source -Staging $stage -Target '{target}'
    foreach ($file in Get-ChildItem -LiteralPath $stage -File -Recurse | Where-Object {{ $_.Extension -in '.lua' }}) {{
        $null = $file
    }}
    [void](Get-PreparedFolders $stage)
    Invoke-EuiWriteProbe $addons
    $args = @('-ArchivePath', ('"' + $ArchivePath + '"'))
"""


EXPORTER = """    $commitSha = Resolve-AddonGitHubSnapshot -Repository $repository -Branch $branch
    if ($commitSha) { Write-Host "Commit selected: $commitSha" -ForegroundColor Cyan }
    Download-AddonGitHubArchive -Repository $repository -Branch $branch -CommitSha $commitSha -Destination $archive
    $targetSuffix = if ($Package -eq 'PTREUI') { '_PTR' } else { '' }
    New-PortableAddonZip -Source $prepared -Destination $tempZip
    $candidate = Join-Path $outputDir ($zipStem + $suffix + '.zip')
    # Export hash differs: $relative
"""


class PortableProvenance(unittest.TestCase):
    def test_real_pending_policy_prevents_production_output(self):
        if builder.PTR_TARGET not in builder.load_policy()[0].get('pending_interface_targets', []):
            self.skipTest('The published PTR policy has already confirmed its Interface ID')
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            output = root / 'should-not-exist.zip'
            with self.assertRaisesRegex(ValueError, 'production delivery is blocked'):
                builder.build(root / 'unused.zip', output, ptr=True)
            self.assertFalse(output.exists())

    def test_simulated_confirmation_binds_both_templates(self):
        policy, classes = builder.load_policy()
        policy['pending_interface_targets'] = []
        with tempfile.TemporaryDirectory() as name, patch.object(builder, 'load_policy', return_value=(policy, classes)):
            root = Path(name)
            for ptr, target, script in (
                (False, 'new-features', 'Install-EUI-Retail.ps1'),
                (True, builder.PTR_TARGET, 'Install-EUI-PTR.ps1'),
            ):
                with self.subTest(target=target):
                    source, output = root / f'{target}.zip', root / f'{target}-test-only.zip'
                    with ZipFile(source, 'w') as package:
                        package.writestr('fixture/' + script, installer(target))
                        package.writestr('fixture/Export-InstallableZIP.ps1', EXPORTER)
                        package.writestr('fixture/PACKAGING.txt', 'fixture')
                    builder.build(source, output, ptr=ptr, refresh=True)
                    with ZipFile(output) as package:
                        self.assertIsNone(package.testzip())
                        install = package.read('fixture/' + script).decode('utf-8-sig')
                        self.assertIn(f"Expand-EuiTrustedSnapshot -Branch '{target}'", install)
                        self.assertIn("'-ExpectedDigest', $snapshot.Digest", install)
                        self.assertIn(r'\\_xptr_\\Interface\\AddOns$' if ptr else r'\\_retail_\\Interface\\AddOns$', install)
                        self.assertNotIn('Download-AddonGitHubArchive', install)
                        self.assertIn('Convert-EuiPortableText $stage', install)
                        export = package.read('fixture/Export-InstallableZIP.ps1').decode('utf-8-sig')
                        self.assertIn('Get-EuiPublishedPolicy $branch $commitSha', export)
                        self.assertIn('Receive-EuiPinnedArchive $commitSha $archive', export)
                        self.assertIn("if ($Package -eq 'PTREUI') { '_XPTR' } else { '' }", export)
                        self.assertIn('Set-EuiExportSnapshotComment $tempZip $branch $commitSha', export)
                        self.assertIn('fixture/eui-snapshot.ps1', package.namelist())
                    builder.build(output, root / f'{target}-refresh.zip', ptr=ptr, refresh=True)


if __name__ == '__main__':
    unittest.main()
