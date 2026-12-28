param(
    [Parameter(Mandatory=$true)][string]$Source,
    [Parameter(Mandatory=$true)][string]$Staging,
    [Parameter(Mandatory=$true)][string]$Target
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'install/eui-package.ps1')
$null = New-EuiPackage $Source $Staging $Target -ForInstall -PortableCopy
