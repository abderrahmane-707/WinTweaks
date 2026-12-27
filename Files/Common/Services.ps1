# Windows service startup and control helpers
$script:StartModeMap = @{
    'auto'                  = 'Automatic'
    'automatic'             = 'Automatic'
    'demand'                = 'Manual'
    'manual'                = 'Manual'
    'disabled'              = 'Disabled'
    'delayed-auto'          = 'AutomaticDelayedStart'
    'automaticdelayedstart' = 'AutomaticDelayedStart'
    'boot'                  = 'Boot'
    'system'                = 'System'
}

function Set-ServiceStartup {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$StartMode
    )
    $mode = $script:StartModeMap[$StartMode.ToLower()]
    if (-not $mode) {
        return [pscustomobject]@{ Status = 'Failed'; Detail = "Unknown startup type '$StartMode'" }
    }
    $svcKey = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    if (-not (Test-Path -LiteralPath $svcKey)) {
        return [pscustomobject]@{ Status = 'NotFound'; Detail = '' }
    }
    try {
        if ($mode -in 'Automatic', 'Manual', 'Disabled') {
            Set-Service -Name $Name -StartupType $mode -ErrorAction Stop
            if ($mode -eq 'Automatic' -and
                $null -ne (Get-ItemProperty -LiteralPath $svcKey -Name DelayedAutostart -ErrorAction SilentlyContinue)) {
                Set-ItemProperty -LiteralPath $svcKey -Name DelayedAutostart -Value 0 -ErrorAction Stop
            }
        }
        else {
            $scMode = @{ AutomaticDelayedStart = 'delayed-auto'; Boot = 'boot'; System = 'system' }[$mode]
            $out = & sc.exe config $Name start= $scMode 2>&1
            if ($LASTEXITCODE -ne 0) { throw ($out | Out-String).Trim() }
        }
        return [pscustomobject]@{ Status = 'Success'; Detail = '' }
    }
    catch {
        $scMode = @{ Automatic = 'auto'; Manual = 'demand'; Disabled = 'disabled' }[$mode]
        if ($scMode) {
            $null = & sc.exe config $Name start= $scMode 2>&1
            if ($LASTEXITCODE -eq 0) {
                return [pscustomobject]@{ Status = 'Success'; Detail = '' }
            }
        }
        return [pscustomobject]@{ Status = 'Failed'; Detail = $_.Exception.Message }
    }
}

function Set-ServiceStartupLog {
    param(
        [Parameter(Mandatory)][string[]]$Names,
        [Parameter(Mandatory)][string]$StartMode,
        [string]$LogFile
    )
    foreach ($name in $Names) {
        $r = Set-ServiceStartup -Name $name -StartMode $StartMode
        switch ($r.Status) {
            'Success'  { Write-Report "[SUCCESS]: $name _ $StartMode" $LogFile }
            'NotFound' { Write-Report "[NOT FOUND]: $name" $LogFile }
            default    { Write-Report "[FAILED]: $name _ $StartMode : $($r.Detail)" $LogFile }
        }
    }
}

function Get-ServiceRunState {
    param([Parameter(Mandatory)][string]$Name)
    $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if ($svc) { return $svc.Status.ToString() }
    $r = Invoke-Native -FilePath 'sc.exe' -Arguments @('query', $Name)
    if ($r.ExitCode -eq 0 -and $r.Output -match 'STATE\s*:\s*\d+\s+(\w+)') { return $Matches[1] }
    return $null
}

function Invoke-ServiceControl {
    param(
        [Parameter(Mandatory)][ValidateSet('Start', 'Stop')][string]$Action,
        [Parameter(Mandatory)][string[]]$Names,
        [string]$LogFile
    )
    $verb = $Action.ToLower()
    foreach ($name in $Names) {
        $state = Get-ServiceRunState -Name $name
        if (-not $state) { Write-Report "[NOT FOUND]: $name" $LogFile; continue }
        if ($Action -eq 'Stop'  -and $state -eq 'Stopped') { Write-Report "[ALREADY STOPPED]: $name" $LogFile; continue }
        if ($Action -eq 'Start' -and $state -eq 'Running') { Write-Report "[ALREADY RUNNING]: $name" $LogFile; continue }
        try {
            if ($Action -eq 'Stop') { Stop-Service  -Name $name -Force -ErrorAction Stop }
            else                    { Start-Service -Name $name -ErrorAction Stop }
            Write-Report "[SUCCESS]: $name _ $verb" $LogFile
        }
        catch {
            $netArgs = if ($Action -eq 'Stop') { @('stop', $name, '/y') } else { @('start', $name) }
            $r = Invoke-Native -FilePath 'net.exe' -Arguments $netArgs
            if ($r.ExitCode -eq 0) { Write-Report "[SUCCESS]: $name _ $verb" $LogFile }
            else                   { Write-Report "[FAILED]: $name _ $verb : $($_.Exception.Message)" $LogFile }
        }
    }
}
