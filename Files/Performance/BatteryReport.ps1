# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

function Show-BatteryReport {
    Confirm-DataRoot
    $dir = Join-Path $script:DataRoot 'Performance'
    try { $null = New-Item -ItemType Directory -Path $dir -Force }
    catch {
        Write-ErrorLine "Failed to create: $dir"
        Wait-Key
        return
    }
    $report = Join-Path $dir 'BatteryReport.html'
    Clear-Host
    $battery = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
    if ($battery.Count -eq 0) {
        Write-Host 'No battery was detected on this device'
        Complete-Operation
        return
    }
    $design = $null
    $full   = $null
    try {
        $design = (Get-CimInstance -Namespace 'root\wmi' -ClassName BatteryStaticData -ErrorAction Stop |
            Select-Object -First 1).DesignedCapacity
        $full = (Get-CimInstance -Namespace 'root\wmi' -ClassName BatteryFullChargedCapacity -ErrorAction Stop |
            Select-Object -First 1).FullChargedCapacity
    }
    catch { Write-Verbose "Battery capacity data is not available: $($_.Exception.Message)" }
    $status = @{ 1 = 'Discharging'; 2 = 'On AC power'; 3 = 'Fully charged'; 4 = 'Low'; 5 = 'Critical'
        6 = 'Charging'; 7 = 'Charging (high)'; 8 = 'Charging (low)'; 9 = 'Charging (critical)' }
    $code = [int]$battery[0].BatteryStatus
    [pscustomobject][ordered]@{
        Name           = $battery[0].Name
        ChargePercent  = $battery[0].EstimatedChargeRemaining
        Status         = if ($status.ContainsKey($code)) { $status[$code] } else { "Unknown ($code)" }
        DesignCapacity = if ($design) { "$design mWh" } else { 'Unknown' }
        FullCapacity   = if ($full)   { "$full mWh" }   else { 'Unknown' }
        Health         = if ($design -and $full) { '{0}%' -f [math]::Round(100 * $full / $design, 1) } else { 'Unknown' }
    } | Format-List | Out-Host
    Write-Host 'Creating battery report'
    $r = Invoke-Native -FilePath 'powercfg.exe' -Arguments @('/batteryreport', '/output', $report)
    if ($r.Output) { Write-Host $r.Output }
    if ($r.ExitCode -eq 0) {
        Write-Host
        if (Read-YesNo 'Do you want to open the battery report in your default HTML viewer?') {
            Start-Process -FilePath $report
        }
    }
    Complete-Operation
}

try {
    Show-BatteryReport
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
