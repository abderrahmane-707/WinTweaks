# Shared power plan helpers
$script:BalancedGuid = '381b4222-f694-41f0-9685-ff5bb260df2e'

function Set-ActivePowerPlan {
    param(
        [Parameter(Mandatory)][guid]$Guid,
        [Parameter(Mandatory)][string]$Name
    )
    Write-Host
    Write-Host "Activating $Name power plan"
    $r = Invoke-Native -FilePath 'powercfg.exe' -Arguments @('/setactive', $Guid.ToString())
    if ($r.ExitCode -ne 0) { Write-ErrorLine "Could not activate '$Name': $($r.Output)" }
    Complete-Operation
}
