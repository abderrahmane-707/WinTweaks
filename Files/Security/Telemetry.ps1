param(
    [Parameter(Mandatory)]
    [ValidateSet('Disable', 'Restore')]
    [string]$Action
)

# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

# Hosts file support
$script:HostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$script:Latin1 = [System.Text.Encoding]::GetEncoding(28591)
$script:TelemetryServices = 'DiagTrack', 'dmwappushsvc', 'WerSvc'

function Read-DomainList {
    param([Parameter(Mandatory)][string]$File)
    if (-not (Test-Path -LiteralPath $File)) {
        Write-ErrorLine "File not found: $File"
        return @()
    }
    @(Get-Content -LiteralPath $File | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function Add-HostsEntries {
    param(
        [Parameter(Mandatory)][string[]]$Entries,
        [Parameter(Mandatory)][string]$LogFile
    )
    try {
        $text    = [System.IO.File]::ReadAllText($script:HostsPath, $script:Latin1)
        $present = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        foreach ($line in ($text -split "\r?\n")) { $null = $present.Add($line.Trim()) }
        $missing = @($Entries | Where-Object { $present.Add($_) })
        if ($missing.Count -eq 0) { Write-Log $LogFile 'Hosts file: no new entries to add'; return }
        $prefix = if ($text.Length -gt 0 -and -not $text.EndsWith("`n")) { "`r`n" } else { '' }
        [System.IO.File]::AppendAllText($script:HostsPath, $prefix + ($missing -join "`r`n") + "`r`n", $script:Latin1)
        Write-Log $LogFile "Hosts file: added $($missing.Count) entries"
    }
    catch {
        Write-ErrorLine "Failed to update the Hosts file: $($_.Exception.Message)"
        Write-Log $LogFile "[FAILED]: hosts update : $($_.Exception.Message)"
    }
}

function Remove-HostsEntries {
    param(
        [Parameter(Mandatory)][string[]]$Entries,
        [Parameter(Mandatory)][string]$LogFile
    )
    try {
        $remove = [System.Collections.Generic.HashSet[string]]::new([string[]]$Entries, [System.StringComparer]::OrdinalIgnoreCase)
        $lines  = [System.IO.File]::ReadAllLines($script:HostsPath, $script:Latin1)
        $kept   = [string[]]@($lines | Where-Object { -not $remove.Contains($_.Trim()) })
        [System.IO.File]::WriteAllLines($script:HostsPath, $kept, $script:Latin1)
        Write-Log $LogFile "Hosts file: removed $($lines.Count - $kept.Count) entries"
    }
    catch {
        Write-ErrorLine "Failed to update the Hosts file: $($_.Exception.Message)"
        Write-Log $LogFile "[FAILED]: hosts update : $($_.Exception.Message)"
    }
}

function Disable-Telemetry {
    $log = New-LogSession -Category 'Security' -Name 'DisableTelemetry'
    if (-not $log) { return }
    $hostsBackup = New-TargetFile -Category 'Security' -Name 'HostsOriginal'
    if (-not $hostsBackup) {
        Write-Host
        Write-Host 'The operation was cancelled'
        Wait-Key
        return
    }
    Write-Host
    Write-Host 'Disabling Windows telemetry via registry'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\DisableTelemetry.reg') -LogFile $log
    Write-Host 'Disabling Windows telemetry services'
    Set-ServiceStartupLog -Names $script:TelemetryServices -StartMode 'disabled' -LogFile $log
    Write-Host 'Backing up original Hosts file'
    try { Copy-Item -LiteralPath $script:HostsPath -Destination $hostsBackup -Force -ErrorAction Stop }
    catch { Write-Log $log "[FAILED]: hosts backup : $($_.Exception.Message)" }
    Write-Host 'Blocking Windows telemetry and trash domains'
    $domains = Read-DomainList -File (Join-Path $script:Root 'Files\Security\TrackingDomains.txt')
    if ($domains.Count -gt 0) { Add-HostsEntries -Entries $domains -LogFile $log }
    Clear-DnsResolverCache -LogFile $log
    Complete-Operation -LogFile $log
}

function Restore-Telemetry {
    $log = New-LogSession -Category 'Security' -Name 'DefaultTelemetry'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Restoring default telemetry registry settings'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\DefaultTelemetry.reg') -LogFile $log
    Write-Host 'Setting telemetry services to manual startup'
    Set-ServiceStartupLog -Names $script:TelemetryServices -StartMode 'demand' -LogFile $log
    Write-Host 'Removing telemetry and trash domain entries from the Hosts file'
    $domains = Read-DomainList -File (Join-Path $script:Root 'Files\Security\TrackingDomains.txt')
    if ($domains.Count -gt 0) { Remove-HostsEntries -Entries $domains -LogFile $log }
    Clear-DnsResolverCache -LogFile $log
    Complete-Operation -LogFile $log
}

try {
    switch ($Action) {
        'Disable' { Disable-Telemetry }
        'Restore' { Restore-Telemetry }
    }
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
