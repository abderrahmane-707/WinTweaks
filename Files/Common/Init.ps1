# Shared bootstrap for the main script and all child scripts
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Files\Common -> Files -> project root
$script:Root     = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$script:DataRoot = Join-Path $env:ProgramData 'WinTweaks'

. (Join-Path $PSScriptRoot 'UI.ps1')
. (Join-Path $PSScriptRoot 'Logging.ps1')
. (Join-Path $PSScriptRoot 'Native.ps1')
. (Join-Path $PSScriptRoot 'Services.ps1')
. (Join-Path $PSScriptRoot 'Formatting.ps1')
