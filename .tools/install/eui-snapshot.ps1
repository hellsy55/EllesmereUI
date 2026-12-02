# Resolve EUI production sources over HTTPS. Keep the archive handle open from
# digest verification through extraction to deny writers and deletion on Windows.
function Get-EuiSnapshotRevision([string]$Branch) {
    if ($Branch -cnotin @('new-features', '12.2-PTR-features')) {
        throw "Unapproved EllesmereUI branch: $Branch."
    }
    $headers = @{ 'User-Agent' = 'EllesmereUI-Installer'; Accept = 'application/vnd.github+json' }
    $ref = Invoke-RestMethod -Uri "https://api.github.com/repos/hellsy55/EllesmereUI/git/ref/heads/$Branch" `
        -Headers $headers -TimeoutSec 30 -ErrorAction Stop
    $sha = [string]$ref.object.sha
    if ($ref.ref -cne "refs/heads/$Branch" -or $ref.object.type -cne 'commit' -or
        $sha -cnotmatch '^[0-9a-f]{40}$') {
        throw "GitHub did not return a verifiable revision for $Branch."
    }
    return $sha
}

function Get-EuiPublishedPolicy([string]$Branch, [string]$Revision) {
    if ($Revision -cnotmatch '^[0-9a-f]{40}$' -or
        $Branch -cnotin @('new-features','12.2-PTR-features')) { throw 'Unapproved policy source.' }
    $response = Invoke-WebRequest -Uri "https://raw.githubusercontent.com/hellsy55/EllesmereUI/$Revision/.tools/toc_policy.json" `
        -UseBasicParsing -TimeoutSec 30 -ErrorAction Stop
    $source = [string]$response.Content
    try { $policy = ConvertFrom-Json -InputObject $source -ErrorAction Stop }
    catch { throw "Invalid published TOC policy JSON for $Branch at $Revision." }
    if ($policy -isnot [pscustomobject] -or
        $null -eq $policy.PSObject.Properties['schema'] -or
        $null -eq $policy.PSObject.Properties['targets'] -or
        $null -eq $policy.PSObject.Properties['camelot_interface'] -or
        $null -eq $policy.PSObject.Properties['classes'] -or
        $policy.schema -ne 1 -or $policy.targets -isnot [pscustomobject] -or
        $Branch -cnotin $policy.targets.PSObject.Properties.Name -or
        $policy.targets.$Branch -isnot [string] -or $policy.targets.$Branch -cnotmatch '^[1-9][0-9]*$' -or
        $policy.camelot_interface -isnot [string] -or $policy.camelot_interface -cnotmatch '^[1-9][0-9]*$' -or
        $policy.classes -isnot [pscustomobject] -or
        (@($policy.classes.PSObject.Properties.Name | Sort-Object) -join ',') -cne 'camelot,embedded,retail,shared') {
        throw "Invalid published TOC policy for $Branch at $Revision."
    }
    foreach ($class in $policy.classes.PSObject.Properties.Value) {
        if ($class -isnot [pscustomobject] -or $null -eq $class.PSObject.Properties['reason'] -or
            $null -eq $class.PSObject.Properties['paths'] -or
            $class.reason -isnot [string] -or [string]::IsNullOrWhiteSpace($class.reason) -or
            $class.paths -isnot [array]) { throw "Invalid published TOC classification for $Branch at $Revision." }
    }
    $pending = $policy.PSObject.Properties['pending_interface_targets']
    if (($Branch -ceq '12.2-PTR-features' -or $null -ne $pending) -and
        ($null -eq $pending -or $pending.Value -isnot [array])) {
        throw "Published policy does not declare a valid pending target list for $Branch."
    }
    $pendingTargets = if ($null -ne $pending) { $pending.Value }
    foreach ($target in $pendingTargets) {
        if ($target -isnot [string] -or $target -cnotin $policy.targets.PSObject.Properties.Name) {
            throw 'Published policy contains an invalid pending target.'
        }
    }
    if ($Branch -cin @($pendingTargets)) {
        throw "${Branch}: installation and production export are blocked until the client Interface ID is confirmed."
    }
    return $source
}

function Receive-EuiPinnedArchive([string]$Revision, [string]$Destination) {
    if ($Revision -cnotmatch '^[0-9a-f]{40}$') { throw 'A full GitHub revision is required.' }
    if (Test-Path -LiteralPath $Destination) { throw 'Snapshot download destination already exists.' }
    $urls = @(
        "https://codeload.github.com/hellsy55/EllesmereUI/zip/$Revision",
        "https://github.com/hellsy55/EllesmereUI/archive/$Revision.zip",
        "https://api.github.com/repos/hellsy55/EllesmereUI/zipball/$Revision"
    )
    $failures = @()
    foreach ($url in $urls) {
        try {
            Invoke-WebRequest -Uri $url -OutFile $Destination -UseBasicParsing -UserAgent 'EllesmereUI-Installer' -TimeoutSec 120 -ErrorAction Stop
            $length = (Get-Item -LiteralPath $Destination -ErrorAction Stop).Length
            if ($length -le 0 -or $length -gt 536870912) { throw 'Unexpected snapshot archive size.' }
            $null = Get-EuiPinnedArchiveRoot $Destination $Revision
            return
        } catch {
            $failures += $_.Exception.Message
            if (Test-Path -LiteralPath $Destination) {
                Remove-Item -LiteralPath $Destination -Force -ErrorAction Stop
            }
        }
    }
    throw "Unable to obtain the verified EllesmereUI archive for ${Revision}: $($failures -join '; ')"
}

function Get-EuiPinnedArchiveRoot([string]$Archive, [string]$Revision) {
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        if (-not $zip.Entries.Count) { throw 'Empty snapshot archive.' }
        $root = ($zip.Entries[0].FullName.Replace('\', '/') -split '/')[0]
    } finally { $zip.Dispose() }
    if ($root -cne "EllesmereUI-$Revision" -and
        -not ($root -cmatch '^hellsy55-EllesmereUI-([0-9a-f]{7,40})$' -and
            $Revision.StartsWith($Matches[1], [StringComparison]::Ordinal))) {
        throw 'Archive root does not identify the pinned snapshot revision.'
    }
    Assert-EuiArchive -ZipPath $Archive -ExpectedRoot $root
    return $root
}

function Assert-EuiSnapshotCompatibility([string]$Branch, [string]$BasePolicy, [string]$HeadPolicy) {
    $base = $BasePolicy | ConvertFrom-Json -ErrorAction Stop
    $head = $HeadPolicy | ConvertFrom-Json -ErrorAction Stop
    if ($base.targets.$Branch -cne $head.targets.$Branch -or $base.camelot_interface -cne $head.camelot_interface) {
        throw 'The snapshot base and published branch require different client Interface IDs.'
    }
}

function Get-EuiAuthorizedBasePolicy([string]$Branch, [string]$Revision, [string]$Head, [string]$HeadPolicy) {
    if ($Revision -cnotmatch '^[0-9a-f]{40}$' -or $Head -cnotmatch '^[0-9a-f]{40}$') { throw 'Invalid pinned snapshot revision.' }
    if ($Revision -ceq $Head) { return $HeadPolicy }
    $headers = @{ 'User-Agent' = 'EllesmereUI-Installer'; Accept = 'application/vnd.github+json' }
    $comparison = Invoke-RestMethod -Uri "https://api.github.com/repos/hellsy55/EllesmereUI/compare/$Revision...$Head" -Headers $headers -TimeoutSec 30 -ErrorAction Stop
    if ($comparison.merge_base_commit.sha -cne $Revision -or $comparison.status -cne 'ahead') {
        throw 'The pinned snapshot revision is outside the approved branch history.'
    }
    $policy = Get-EuiPublishedPolicy $Branch $Revision
    Assert-EuiSnapshotCompatibility $Branch $policy $HeadPolicy
    return $policy
}

function Set-EuiExportSnapshotComment([string]$Archive, [string]$Branch, [string]$Revision) {
    if ($Branch -cnotin @('new-features','12.2-PTR-features') -or $Revision -cnotmatch '^[0-9a-f]{40}$') {
        throw 'Invalid export snapshot locator.'
    }
    $bytes = [Text.Encoding]::UTF8.GetBytes((@{
        eui_snapshot_export = 1; repository = 'hellsy55/EllesmereUI'; branch = $Branch; revision = $Revision
    } | ConvertTo-Json -Compress))
    $file = [IO.File]::Open($Archive, 'Open', 'ReadWrite', 'None')
    try {
        if ($file.Length -lt 22) { throw 'Export archive is truncated.' }
        $null = $file.Seek(-22, 'End')
        $end = New-Object byte[] 22
        if ($file.Read($end, 0, 22) -ne 22 -or [BitConverter]::ToUInt32($end, 0) -ne 0x06054b50 -or
            [BitConverter]::ToUInt16($end, 20) -ne 0) { throw 'Expected a newly created ZIP without a comment.' }
        $null = $file.Seek(-2, 'End')
        $length = [BitConverter]::GetBytes([uint16]$bytes.Length)
        $file.Write($length, 0, $length.Length)
        $file.Write($bytes, 0, $bytes.Length)
    } finally { $file.Dispose() }
}

function Expand-EuiTrustedSnapshot([string]$Branch, [string]$Work, [string]$Extracted, [string]$ArchivePath,
    [string]$ExpectedRevision, [string]$ExpectedDigest, [string]$DeclaredRevision) {
    $head = Get-EuiSnapshotRevision $Branch
    if ($DeclaredRevision -and ($ArchivePath -or $ExpectedRevision -or $ExpectedDigest)) {
        throw 'A declared export revision cannot be combined with an archive handoff.'
    }
    $revision = if ($DeclaredRevision) { $DeclaredRevision } else { $head }
    if (($ExpectedRevision -or $ExpectedDigest) -and
        (-not $ArchivePath -or $ExpectedRevision -cne $revision -or $ExpectedDigest -cnotmatch '^[0-9A-F]{64}$')) {
        throw 'The original snapshot revision is no longer authorized or its handoff is incomplete. Retry the installation.'
    }
    $headPolicy = Get-EuiPublishedPolicy $Branch $head
    $policy = Get-EuiAuthorizedBasePolicy $Branch $revision $head $headPolicy
    $download = Join-Path $Work ('verified-' + [guid]::NewGuid().ToString('N') + '.zip')
    Receive-EuiPinnedArchive $revision $download
    $digest = (Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash
    if ($ExpectedDigest -and $ExpectedDigest -cne $digest) { throw 'Snapshot digest changed since the original verification.' }
    if ((Get-EuiSnapshotRevision $Branch) -cne $head) {
        throw "$Branch moved during verification. Retry to obtain its current snapshot."
    }
    $archive = if ($ArchivePath) { Assert-EuiPath $ArchivePath } else { $download }
    $stream = [IO.File]::Open($archive, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        $sha256 = [Security.Cryptography.SHA256]::Create()
        try { $actual = [BitConverter]::ToString($sha256.ComputeHash($stream)).Replace('-', '') }
        finally { $sha256.Dispose() }
        if ($actual -cne $digest) {
            throw "Archive SHA-256 does not match the verified $Branch snapshot at $revision. Download it directly from the fork."
        }
        $expectedRoot = Get-EuiPinnedArchiveRoot $archive $revision
        $stream.Position = 0
        $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Read, $true)
        try { [IO.Compression.ZipFileExtensions]::ExtractToDirectory($zip, $Extracted) }
        finally { $zip.Dispose() }
        $source = Get-EuiPortableSource $Extracted $expectedRoot
        Assert-EuiTree $source
        if ([IO.File]::ReadAllText((Join-Path $source '.tools/toc_policy.json')) -cne $policy) {
            throw 'Snapshot policy differs from the independently obtained policy at the pinned revision.'
        }
        return [pscustomobject]@{
            Repository = 'hellsy55/EllesmereUI'; Branch = $Branch; Revision = $revision
            Digest = $digest; Archive = $archive; Root = $expectedRoot; Source = $source; Head = $head; BasePolicy = $policy; HeadPolicy = $headPolicy
        }
    } finally { $stream.Dispose() }
}
