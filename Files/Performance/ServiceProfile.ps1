[CmdletBinding(DefaultParameterSetName = 'Profile')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Profile')]
    [string]$FileName,

    [Parameter(Mandatory, ParameterSetName = 'Profile')]
    [string]$Message,

    [Parameter(Mandatory, ParameterSetName = 'Profile')]
    [string]$LogName,

    [Parameter(Mandatory, ParameterSetName = 'Export')]
    [switch]$Export
)

# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

function Invoke-ServiceProfile {
    param(
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$LogName
    )
    $log = New-LogSession -Category 'Performance' -Name $LogName
    if (-not $log) { return }
    $file = Join-Path $script:Root (Join-Path 'Files\Performance' $FileName)
    if (-not (Test-Path -LiteralPath $file)) {
        Write-ErrorLine "File not found: $file"
        Wait-Key
        return
    }
    Write-Host
    Write-Host $Message
    $entries = @(Get-Content -LiteralPath $file |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -and -not $_.StartsWith('#') })
    $counts   = @{ Success = 0; NotFound = 0; Failed = 0 }
    $logLines = [System.Collections.Generic.List[string]]::new()
    foreach ($entry in $entries) {
        $parts = $entry -split ',', 2
        $name  = $parts[0].Trim()
        $mode  = if ($parts.Count -gt 1) { $parts[1].Trim() } else { '' }
        if (-not $name -or -not $mode) {
            $counts.Failed++
            $logLines.Add("[FAILED]: invalid line '$entry' (expected: name,startup)")
            continue
        }
        $result = Set-ServiceStartup -Name $name -StartMode $mode
        $counts[$result.Status]++
        switch ($result.Status) {
            'Success'  { $logLines.Add("[SUCCESS]: $name _ $mode") }
            'NotFound' { $logLines.Add("[NOT FOUND]: $name") }
            default    { $logLines.Add("[FAILED]: $name _ $mode : $($result.Detail)") }
        }
    }
    $logLines.Add('')
    $logLines.Add(("Summary: {0} succeeded, {1} not found, {2} failed" -f
            $counts.Success, $counts.NotFound, $counts.Failed))
    Add-Content -LiteralPath $log -Value $logLines.ToArray() -Encoding UTF8
    Write-Host ("Succeeded: {0}   Not found: {1}   Failed: {2}" -f
            $counts.Success, $counts.NotFound, $counts.Failed)
    Complete-Operation -LogFile $log
}

function Export-ServiceStartup {
    $target = New-TargetFile -Category 'Performance' -Name 'ServiceStartupStatus.log'
    if (-not $target) {
        Write-Host
        Write-Host 'The operation was cancelled'
        Wait-Key
        return
    }
    Write-Host
    Write-Host 'Exporting service startup status'
    Get-Service | Sort-Object Name | ForEach-Object {
        $type = $_.StartType.ToString()
        if ($type -eq 'Automatic') {
            $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$($_.Name)"
            $delayed = Get-ItemProperty -LiteralPath $key -Name DelayedAutostart -ErrorAction SilentlyContinue
            if ($delayed -and $delayed.DelayedAutostart -eq 1) { $type = 'AutomaticDelayedStart' }
        }
        '{0},{1}' -f $_.Name, $type
    } | Set-Content -LiteralPath $target -Encoding UTF8
    Write-Host
    Write-Host "Service startup status file saved in: $target"
    Complete-Operation
}

try {
    if ($PSCmdlet.ParameterSetName -eq 'Export') {
        Export-ServiceStartup
    }
    else {
        Invoke-ServiceProfile -FileName $FileName -Message $Message -LogName $LogName
    }
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
