# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')
. (Join-Path $PSScriptRoot '..\Common\Cleanup.ps1')

function Clear-AllEventLogs {
    $session = [System.Diagnostics.Eventing.Reader.EventLogSession]::GlobalSession
    foreach ($name in $session.GetLogNames()) {
        try { $session.ClearLog($name) }
        catch { Write-Verbose "Could not clear event log '$name': $($_.Exception.Message)" }
    }
}

function Invoke-PrivacyCleanup {
    if (-not (Confirm-Action 'WARNING: This will PERMANENTLY DELETE browser data, logs, and privacy-related information')) { return }
    $log = New-LogSession -Category 'Security' -Name 'PrivacyCleanup'
    if (-not $log) { return }
    Write-Host
    if (@(Get-RunningBrowsers).Count -gt 0) { Stop-Browsers }
    foreach ($browser in $script:ChromiumBrowsers) {
        Remove-FolderLogged -Message "Cleaning $($browser.Name) data" `
            -Path (Join-Path $env:LOCALAPPDATA $browser.Path) -LogFile $log
    }
    Remove-FolderLogged -Message 'Cleaning Firefox roaming user data' -Path (Join-Path $env:APPDATA 'Mozilla\Firefox') -LogFile $log
    Remove-FolderLogged -Message 'Cleaning Firefox local user data' -Path (Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox') -LogFile $log
    Write-Host 'Cleaning registry entries'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\PrivacyCleanup.reg') -LogFile $log
    Write-Host 'Stopping services'
    Invoke-ServiceControl -Action Stop -Names 'BITS', 'wuauserv', 'DiagTrack'
    Write-Host 'Cleaning system log files'
    $freed = [long]0
    foreach ($dir in (Join-Path $env:SystemRoot 'Logs'), (Join-Path $env:SystemRoot 'System32\LogFiles')) {
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        $null = Invoke-Native -FilePath 'takeown.exe' -Arguments @('/f', $dir, '/a', '/r', '/d', 'y')
        $null = Invoke-Native -FilePath 'icacls.exe'  -Arguments @($dir, '/grant', '*S-1-5-32-544:F', '/t', '/c', '/q')
        $freed += Clear-FolderContent -Path $dir
    }
    Write-Host 'Starting services'
    Invoke-ServiceControl -Action Start -Names 'BITS', 'wuauserv', 'DiagTrack'
    Write-Host 'Cleaning all Windows Event Logs'
    Clear-AllEventLogs
    Write-Host 'Deleting NTFS Change Journal (USN Journal)'
    $null = Invoke-NativeLogged -FilePath 'fsutil.exe' -Arguments @('usn', 'deletejournal', '/D', $env:SystemDrive) -LogFile $log
    Write-Host 'Clearing clipboard content'
    try { Set-Clipboard -Value $null } catch { '' | & clip.exe }
    Clear-DnsResolverCache -LogFile $log
    Write-Host 'Running Disk Cleanup'
    Start-Process -FilePath 'cleanmgr.exe' -ArgumentList '/d', $env:SystemDrive, '/VERYLOWDISK'
    $freed += Clear-SystemTraces
    Write-Host
    Write-Host "Freed approximately $(Format-Size $freed) from logs and temp folders" -ForegroundColor Green
    Complete-Operation -LogFile $log
}

try {
    Invoke-PrivacyCleanup
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
