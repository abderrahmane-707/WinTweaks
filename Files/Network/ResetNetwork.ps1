# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

function Reset-Network {
    if (-not (Confirm-Action 'WARNING: This will RESET ALL network configurations')) { return }
    $log = New-LogSession -Category 'Network' -Name 'NetworkReset'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Flushing DNS and caches'
    try { Clear-DnsClientCache -ErrorAction Stop }
    catch { $null = Invoke-NativeLogged -FilePath 'ipconfig.exe' -Arguments @('/flushdns') -LogFile $log }
    $null = Invoke-NativeLogged -FilePath 'nbtstat.exe' -Arguments @('-RR') -LogFile $log
    try {
        Get-NetNeighbor -ErrorAction Stop |
            Where-Object { $_.State -ne 'Permanent' } |
            Remove-NetNeighbor -Confirm:$false -ErrorAction SilentlyContinue
    }
    catch { Write-Log $log "[FAILED]: neighbor cache : $($_.Exception.Message)" }
    $services = 'dot3svc', 'netman', 'WlanSvc', 'WwanSvc'
    Write-Host 'Stopping network services'
    Invoke-ServiceControl -Action Stop -Names $services -LogFile $log
    Write-Host 'Resetting TCP/IP stack, Winsock, and proxies'
    $resets = @(
        @('int', 'ip', 'reset'),
        @('winsock', 'reset'),
        @('winhttp', 'reset', 'proxy'),
        @('interface', 'ipv6', 'reset'),
        @('interface', 'portproxy', 'reset'),
        @('advfirewall', 'reset'),
        @('branchcache', 'reset')
    )
    foreach ($netshArgs in $resets) {
        $null = Invoke-NativeLogged -FilePath 'netsh.exe' -Arguments $netshArgs -LogFile $log
    }
    Write-Host 'Cleaning IPv6 destination cache'
    $null = Invoke-NativeLogged -FilePath 'netsh.exe' -Arguments @('interface', 'ipv6', 'delete', 'destinationcache') -LogFile $log
    Write-Host 'Restoring network services to default startup'
    Set-ServiceStartupLog -Names 'Dhcp', 'dnscache', 'nlasvc', 'WlanSvc' -StartMode 'auto' -LogFile $log
    Set-ServiceStartupLog -Names 'dot3svc', 'netman', 'netprofm', 'WwanSvc' -StartMode 'demand' -LogFile $log
    Write-Host 'Starting network services'
    Invoke-ServiceControl -Action Start -Names $services -LogFile $log
    Start-Sleep -Seconds 3
    Write-Host 'Restarting active network adapters'
    Invoke-ScriptFile -RelativePath 'Network\RestartInterfaces.ps1' -Arguments @($log)
    Complete-Operation -LogFile $log
}

try {
    Reset-Network
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
