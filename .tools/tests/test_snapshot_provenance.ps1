$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../install/eui-package.ps1')
. (Join-Path $PSScriptRoot '../install/eui-snapshot.ps1')
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$tokens = $null
$parseErrors = $null
$installer = [Management.Automation.Language.Parser]::ParseFile(
    (Join-Path $PSScriptRoot '../install/atualizar-eui.ps1'), [ref]$tokens, [ref]$parseErrors)
$copy = @($installer.EndBlock.Statements | Where-Object {
    $_ -is [Management.Automation.Language.FunctionDefinitionAst] -and $_.Name -ceq 'Invoke-Robocopy'
})
if ($parseErrors.Count -or $copy.Count -ne 1) { throw 'Cannot locate the installer copy function.' }
. ([scriptblock]::Create($copy[0].Extent.Text))

$root = Join-Path ([IO.Path]::GetTempPath()) ('eui-origin-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root
$script:retail = 'new-features'
$script:ptr = '12.2-PTR-features'
$script:retailSha = 'a' * 40
$script:ptrSha = 'b' * 40
$script:policy = '{"schema":1,"targets":{"new-features":"120107","12.2-PTR-features":"120107"},"pending_interface_targets":[],"camelot_interface":"16001","classes":{"retail":{"reason":"fixture","paths":[]},"camelot":{"reason":"fixture","paths":[]},"shared":{"reason":"fixture","paths":["EllesmereUI.toc"]},"embedded":{"reason":"fixture","paths":[]}}}'
$script:published = $script:policy
$script:requests = @()
$script:moving = $false
$script:refCalls = 0
$script:fallback = $false
$script:missing = $false
$script:downloadMissing = $false
$script:caseCount = 0

function Check($Condition, [string]$Message) { if (-not $Condition) { throw $Message } }
function Reject([string]$Message, [scriptblock]$Action) {
    try { & $Action | Out-Null }
    catch {
        Check ($_.Exception.Message -match $Message) "Expected '$Message', got '$($_.Exception.Message)'"
        $script:caseCount++
        return
    }
    throw "Expected rejection '$Message'"
}
function New-FixtureArchive([string]$Name, [string]$ArchiveRoot, [string]$Content) {
    $path = Join-Path $root "$Name.zip"
    $zip = [IO.Compression.ZipFile]::Open($path,[IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($item in @(
            @('.tools/toc_policy.json',$Content),
            @('.pkgmeta',"package-as: EllesmereUI`n"),
            @('EllesmereUI.toc',"## Interface: 120107, 16001`nmain.lua`n"),
            @('main.lua',"-- trusted fixture`n")
        )) {
            $entry = $zip.CreateEntry("$ArchiveRoot/$($item[0])")
            $writer = [IO.StreamWriter]::new($entry.Open())
            try { $writer.Write($item[1]) } finally { $writer.Dispose() }
        }
    } finally { $zip.Dispose() }
    return $path
}
function Invoke-RestMethod {
    param($Uri, $Headers, $TimeoutSec, $ErrorAction)
    $branch = $Uri.Substring($Uri.LastIndexOf('/') + 1)
    Check ($branch -cin @($script:retail,$script:ptr)) 'Unexpected ref lookup'
    $script:refCalls++
    $sha = if ($branch -ceq $script:retail) { $script:retailSha } else { $script:ptrSha }
    if ($script:moving -and $script:refCalls -gt 1) { $sha = 'c' * 40 }
    return @{ref="refs/heads/$branch";object=@{sha=$sha;type='commit'}}
}
function Invoke-WebRequest {
    param($Uri, $OutFile, [switch]$UseBasicParsing, $UserAgent, $TimeoutSec, $ErrorAction)
    if (-not $OutFile) {
        if ($script:missing) { throw 'Published policy unavailable' }
        return @{Content=$script:published}
    }
    $script:requests += $Uri
    if ($script:downloadMissing -or ($script:fallback -and $Uri -notlike '*api.github.com*')) { throw 'Injected transport failure' }
    $sha = if ($Uri -match $script:ptrSha) { $script:ptrSha } else { $script:retailSha }
    [IO.File]::Copy($script:downloads[$sha],$OutFile)
}
function Expand-Fixture([string]$Branch, [string]$Existing, [string]$Revision, [string]$Digest) {
    $work = Join-Path $root ([guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $work
    return Expand-EuiTrustedSnapshot $Branch $work (Join-Path $work 'extracted') $Existing $Revision $Digest
}
try {
    $retailZip = New-FixtureArchive retail "EllesmereUI-$script:retailSha" $script:policy
    $ptrZip = New-FixtureArchive ptr "EllesmereUI-$script:ptrSha" $script:policy
    $apiZip = New-FixtureArchive api 'hellsy55-EllesmereUI-bbbbbbb' $script:policy
    $oldZip = New-FixtureArchive old 'EllesmereUI-12.1.7-PTR-features' $script:policy
    $changed = New-FixtureArchive other "EllesmereUI-$script:ptrSha" ($script:policy + ' ')
    $script:downloads = @{}
    $script:downloads[$script:retailSha] = $retailZip
    $script:downloads[$script:ptrSha] = $ptrZip

    $retailSnapshot = Expand-Fixture $script:retail ''
    Check ($retailSnapshot.Revision -ceq $script:retailSha) 'Retail snapshot did not verify'
    $receipt = Expand-Fixture $script:ptr $ptrZip
    Check ($receipt.Digest -ceq (Get-FileHash -LiteralPath $ptrZip).Hash) 'Verified ArchivePath digest differs'
    $retailStage = Join-Path $root 'retail-stage'
    $ptrStage = Join-Path $root 'ptr-stage'
    $null = New-Item -ItemType Directory -Path $retailStage, $ptrStage
    $null = New-EuiPackage $retailSnapshot.Source $retailStage $script:retail -ForInstall
    $null = New-EuiPackage $receipt.Source $ptrStage $script:ptr -ForInstall
    $retailFiles = @(Get-ChildItem -LiteralPath $retailStage -Recurse -File)
    $ptrFiles = @(Get-ChildItem -LiteralPath $ptrStage -Recurse -File)
    Check ($retailFiles.Count -eq 2 -and $ptrFiles.Count -eq $retailFiles.Count) 'Unexpected packaged file inventory'
    foreach ($file in $retailFiles) {
        $other = Join-Path $ptrStage $file.FullName.Substring($retailStage.Length + 1)
        Check ((Get-FileHash -LiteralPath $file.FullName).Hash -ceq (Get-FileHash -LiteralPath $other).Hash) 'Retail and confirmed PTR fixture payloads differ'
    }
    $renamed = Join-Path $root 'renamed.zip'
    Copy-Item -LiteralPath $retailZip -Destination $renamed
    Reject 'does not match' { Expand-Fixture $script:ptr $renamed }
    Reject 'does not match' { Expand-Fixture $script:retail $ptrZip }
    Reject 'does not match' { Expand-Fixture $script:ptr $oldZip }
    Reject 'does not match' { Expand-Fixture $script:ptr $changed $receipt.Revision $receipt.Digest }
    Reject 'handoff' { Expand-Fixture $script:ptr $ptrZip $script:retailSha $receipt.Digest }
    Reject 'digest changed' { Expand-Fixture $script:ptr $ptrZip $receipt.Revision ('F' * 64) }

    $script:fallback = $true
    $script:downloads[$script:ptrSha] = $apiZip
    $script:requests = @()
    Check ((Expand-Fixture $script:ptr $apiZip).Root -ceq 'hellsy55-EllesmereUI-bbbbbbb') 'Verified API snapshot refused'
    Check ($script:requests.Count -eq 3 -and @($script:requests | Where-Object { $_ -notmatch $script:ptrSha }).Count -eq 0) 'Transport changed the pinned revision'
    Reject 'does not match' { Expand-Fixture $script:ptr $ptrZip }
    $script:fallback = $false
    $script:downloads[$script:ptrSha] = $retailZip
    Reject 'Unable to obtain' { Expand-Fixture $script:ptr '' }
    $script:downloads[$script:ptrSha] = $changed
    Reject 'policy differs' { Expand-Fixture $script:ptr '' }
    $script:downloads[$script:ptrSha] = $ptrZip
    $script:downloadMissing = $true
    Reject 'Unable to obtain' { Expand-Fixture $script:ptr '' }
    $script:downloadMissing = $false
    $script:refCalls = 0
    $script:moving = $true
    Reject 'moved during verification' { Expand-Fixture $script:ptr '' }
    $script:moving = $false
    $script:missing = $true
    Reject 'policy unavailable' { Expand-Fixture $script:ptr '' }
    $script:missing = $false
    $script:published = '{}'
    Reject 'Invalid published' { Expand-Fixture $script:ptr '' }
    $script:published = $script:policy.Replace('"pending_interface_targets":[]','"pending_interface_targets":"invalid"')
    Reject 'valid pending target list' { Expand-Fixture $script:ptr '' }
    $script:published = $script:policy.Replace('"pending_interface_targets":[]','"pending_interface_targets":["12.2-PTR-features"]')
    Reject 'blocked until' { Expand-Fixture $script:ptr $ptrZip }
    Write-Host "PASS: trusted Retail, PTR, pinned API fallback and $script:caseCount provenance rejections."
} finally {
    Assert-EuiTree $root
    Remove-Item -LiteralPath $root -Recurse -Force
}
