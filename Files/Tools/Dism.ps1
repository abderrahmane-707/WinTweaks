param(
    [Parameter(Mandatory)]
    [ValidateSet('CheckHealth', 'ScanHealth', 'Restore', 'ComponentCleanup')]
    [string]$Action,

    [string]$Source
)

# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

function Invoke-DismHealth {
    param(
        [Parameter(Mandatory)][ValidateSet('CheckHealth', 'ScanHealth', 'RestoreHealth')][string]$Mode,
        [string]$Source
    )
    $params = @{ Online = $true; $Mode = $true; ErrorAction = 'Stop' }
    if ($Source) { $params.Source = $Source; $params.LimitAccess = $true }
    try {
        $result = Repair-WindowsImage @params
        $result | Format-List ImageHealthState, RestartNeeded | Out-Host
        switch ($result.ImageHealthState) {
            'Healthy'       { Write-Host 'The Windows image is healthy' -ForegroundColor Green }
            'Repairable'    { Write-Host 'The Windows image is repairable. Use "Fix Corruption"' -ForegroundColor Yellow }
            'NonRepairable' { Write-Host 'The Windows image is not repairable' -ForegroundColor Red }
        }
    }
    catch {
        Write-ErrorLine $_.Exception.Message
    }
}

function Show-WimIndexes {
    param([Parameter(Mandatory)][string]$Path)
    try {
        Get-WindowsImage -ImagePath $Path -ErrorAction Stop |
            Format-Table ImageIndex, ImageName -AutoSize | Out-Host
    }
    catch {
        $r = Invoke-Native -FilePath 'dism.exe' -Arguments @('/Get-WimInfo', "/WimFile:$Path")
        $r.Output -split "\r?\n" | Where-Object { $_ -match 'Index|Name' } | ForEach-Object { Write-Host $_ }
    }
}

function Invoke-DismRestoreMenu {
    Clear-Host
    Write-Host 'Use Windows Update servers to download clean repair files?'
    if (Read-YesNo "(Select 'N' to specify a local install.wim/esd path)") {
        Write-Host
        Invoke-DismHealth -Mode RestoreHealth
        Complete-Operation
        return
    }
    Write-Host
    $source = (Read-Host 'Enter path to install.wim/install.esd').Trim().Trim('"')
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        Write-Host
        Write-ErrorLine "File not found: $source"
        Complete-Operation
        return
    }
    $type = if ($source -like '*.esd') { 'ESD' } else { 'WIM' }
    Write-Host
    Show-WimIndexes -Path $source
    Write-Host
    $index = (Read-Host 'Enter the Index matching your Windows edition').Trim()
    if ($index -notmatch '^\d{1,3}$') {
        Write-Host
        Write-ErrorLine "Invalid index: $index"
        Complete-Operation
        return
    }
    Invoke-DismHealth -Mode RestoreHealth -Source "${type}:${source}:${index}"
    Complete-Operation
}

function Invoke-DismComponentCleanup {
    if (-not (Confirm-Action 'WARNING: This will permanently remove rollback capability for Windows Updates')) { return }
    Write-Host
    Write-Host 'Cleaning Windows components'
    $null = Invoke-ConsoleTool -FilePath 'dism.exe' -Arguments @('/Online', '/Cleanup-Image', '/StartComponentCleanup', '/ResetBase')
    Complete-Operation
}

try {
    switch ($Action) {
        'CheckHealth' {
            Clear-Host
            Write-Host 'Performing quick health check of the Windows image'
            Invoke-DismHealth -Mode CheckHealth
            Complete-Operation
        }
        'ScanHealth' {
            Clear-Host
            Write-Host 'Performing deep scan of the Windows image'
            Invoke-DismHealth -Mode ScanHealth
            Complete-Operation
        }
        'Restore' {
            if ($Source) {
                Clear-Host
                Write-Host 'Repairing the Windows image'
                Invoke-DismHealth -Mode RestoreHealth -Source $Source
                Complete-Operation
            }
            else {
                Invoke-DismRestoreMenu
            }
        }
        'ComponentCleanup' {
            Invoke-DismComponentCleanup
        }
    }
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
