# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

function Get-LastRestorePointNumber {
    try {
        $max = 0
        foreach ($point in Get-ComputerRestorePoint -ErrorAction Stop) {
            if ([int]$point.SequenceNumber -gt $max) { $max = [int]$point.SequenceNumber }
        }
        return $max
    }
    catch { Write-Verbose "Restore point query failed: $($_.Exception.Message)" }
    return 0
}

function New-WinTweaksRestorePoint {
    param([string]$LogFile)
    $key  = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $name = 'SystemRestorePointCreationFrequency'
    $existing = $null
    $props = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
    if ($props -and $props.PSObject.Properties[$name]) { $existing = $props.PSObject.Properties[$name].Value }
    try {
        Set-ItemProperty -LiteralPath $key -Name $name -Value 0 -Type DWord -ErrorAction SilentlyContinue
        $before = Get-LastRestorePointNumber
        Checkpoint-Computer -Description 'WinTweaks Restore Point' -RestorePointType 'MODIFY_SETTINGS' `
            -ErrorAction Stop -WarningAction SilentlyContinue
        return ((Get-LastRestorePointNumber) -gt $before)
    }
    catch {
        if ($LogFile) { Write-Log $LogFile "[FAILED]: restore point : $($_.Exception.Message)" }
        else          { Write-ErrorLine $_.Exception.Message }
        return $false
    }
    finally {
        if ($null -ne $existing) { Set-ItemProperty -LiteralPath $key -Name $name -Value $existing -Type DWord -ErrorAction SilentlyContinue }
        else                     { Remove-ItemProperty -LiteralPath $key -Name $name -ErrorAction SilentlyContinue }
    }
}

function Invoke-RestorePoint {
    Clear-Host
    Write-Host 'Creating a system restore point'
    if (New-WinTweaksRestorePoint) {
        Complete-Operation
        return
    }
    $log = New-LogSession -Category 'System' -Name 'RestorePoint'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Creating a restore point failed. Attempting to fix system dependencies'
    Write-Host "Enabling System Restore on the $env:SystemDrive drive"
    try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop }
    catch { Write-Log $log "[FAILED]: Enable-ComputerRestore : $($_.Exception.Message)" }
    Write-Host 'Enabling System Restore via registry'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\System\EnableRestorePoint.reg') -LogFile $log
    Write-Host 'Stopping restore point services'
    Invoke-ServiceControl -Action Stop -Names 'VSS', 'swprv' -LogFile $log
    Write-Host 'Re-registering VSS-related system libraries'
    $system32 = Join-Path $env:windir 'System32'
    foreach ($dll in 'ole32.dll', 'oleaut32.dll', 'vss_ps.dll', 'stdprov.dll', 'vssui.dll', 'swprv.dll', 'eventcls.dll') {
        $path = Join-Path $system32 $dll
        if (Test-Path -LiteralPath $path) {
            $null = Invoke-NativeLogged -FilePath 'regsvr32.exe' -Arguments @('/s', $path) -LogFile $log
        }
    }
    $null = Invoke-NativeLogged -Message 'Registering VSS service' -FilePath 'vssvc.exe' -Arguments @('/register') -LogFile $log
    Write-Host 'Starting restore point services'
    Set-ServiceStartupLog -Names 'VSS', 'swprv' -StartMode 'demand' -LogFile $log
    Invoke-ServiceControl -Action Start -Names 'VSS', 'swprv' -LogFile $log
    $core = 'RpcSs', 'CryptSvc', 'EventLog', 'EventSystem', 'Schedule'
    Set-ServiceStartupLog -Names $core -StartMode 'auto' -LogFile $log
    Invoke-ServiceControl -Action Start -Names $core -LogFile $log
    $null = Invoke-NativeLogged -Message 'Checking VSS writers Status' -FilePath 'vssadmin.exe' -Arguments @('list', 'writers') -LogFile $log
    Write-Host 'Attempting to create the system restore point again'
    if (New-WinTweaksRestorePoint -LogFile $log) { Write-Host 'System restore point created successfully' }
    else { Write-Host 'Creating the system restore point failed after troubleshooting' }
    Complete-Operation -LogFile $log
}

try {
    Invoke-RestorePoint
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
