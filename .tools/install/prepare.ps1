param([Parameter(Mandatory=$true)][string]$Source,
      [Parameter(Mandatory=$true)][string]$Staging)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'eui-package.ps1')
$null = New-EuiPackage -Source $Source -Staging $Staging -Target '12.2-PTR-features' -ForInstall -PortableCopy
Convert-EuiPortableText $Staging
