param(
    [Parameter(Mandatory)]
    [ValidateSet('Disable', 'Enable')]
    [string]$Action
)

# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

function Invoke-ScheduledTasks {
    param(
        [Parameter(Mandatory)][ValidateSet('Disable', 'Enable')][string]$Action
    )
    $log = New-LogSession -Category 'Performance' -Name "${Action}ScheduledTasks"
    if (-not $log) { return }
    $file = Join-Path $script:Root 'Files\Performance\TasksList.txt'
    if (-not (Test-Path -LiteralPath $file)) {
        Write-ErrorLine "File not found: $file"
        Wait-Key
        return
    }
    $stateFile = Join-Path $script:DataRoot 'Performance\DisabledTasks.json'
    $recorded  = @()
    if (Test-Path -LiteralPath $stateFile) {
        try {
            # Unroll arrays so a single recorded task still yields a collection
            $recorded = @((Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json) | ForEach-Object { $_ })
        }
        catch { $recorded = @() }
    }
    $all = @(Get-Content -LiteralPath $file |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -and -not $_.StartsWith('#') } |
        ForEach-Object { if ($_.StartsWith('\')) { $_ } else { "\$_" } })
    $targets = $all
    if ($Action -eq 'Enable' -and $recorded.Count -gt 0) { $targets = $recorded }
    Write-Host
    Write-Host ($(if ($Action -eq 'Disable') { 'Disabling unnecessary scheduled tasks' }
            else                        { 'Enabling previously disabled scheduled tasks' }))
    $verb     = $Action.ToLower()
    $counts   = @{ Success = 0; NotFound = 0; Failed = 0; Skipped = 0 }
    $logLines = [System.Collections.Generic.List[string]]::new()
    $state    = [System.Collections.Generic.List[string]]::new()
    foreach ($r in $recorded) { $state.Add([string]$r) }
    $scheduler = New-Object -ComObject 'Schedule.Service'
    $scheduler.Connect()
    $folders = @{}
    foreach ($full in $targets) {
        $cut        = $full.LastIndexOf('\')
        $folderPath = $full.Substring(0, $cut)
        if (-not $folderPath) { $folderPath = '\' }
        $tName      = $full.Substring($cut + 1)
        if (-not $folders.ContainsKey($folderPath)) {
            $map = $null
            try {
                $map = @{}
                foreach ($t in $scheduler.GetFolder($folderPath).GetTasks(1)) { $map[$t.Name] = $t }
            }
            catch { $map = $null }
            $folders[$folderPath] = $map
        }
        $folderMap = $folders[$folderPath]
        $task = $null
        if ($null -ne $folderMap) { $task = $folderMap[$tName] }
        if ($null -eq $task) {
            $counts.NotFound++
            $logLines.Add("[NOT FOUND]: $full")
            continue
        }
        $isDisabled = ($task.State -eq 1)
        if (($Action -eq 'Disable' -and $isDisabled) -or ($Action -eq 'Enable' -and -not $isDisabled)) {
            $counts.Skipped++
            $logLines.Add("[ALREADY $($Action.ToUpper())D]: $full")
            continue
        }
        try {
            $task.Enabled = ($Action -eq 'Enable')
            $counts.Success++
            $logLines.Add("[SUCCESS]: $full _ $verb")
            if ($Action -eq 'Disable' -and -not $state.Contains($full)) { $state.Add($full) }
            if ($Action -eq 'Enable') { $null = $state.Remove($full) }
        }
        catch {
            $counts.Failed++
            $logLines.Add("[FAILED]: $full _ $verb : $($_.Exception.Message)")
        }
    }
    if ($state.Count -gt 0) {
        Confirm-DataRoot
        $null = New-Item -ItemType Directory -Path (Split-Path $stateFile) -Force
        ConvertTo-Json -InputObject @($state) | Set-Content -LiteralPath $stateFile -Encoding UTF8
    }
    elseif (Test-Path -LiteralPath $stateFile) {
        Remove-Item -LiteralPath $stateFile -Force
    }
    $summary = "Summary: {0} succeeded, {1} not found, {2} failed, {3} skipped" -f
    $counts.Success, $counts.NotFound, $counts.Failed, $counts.Skipped
    $logLines.Add('')
    $logLines.Add($summary)
    Add-Content -LiteralPath $log -Value $logLines.ToArray() -Encoding UTF8
    Write-Host ("Succeeded: {0}   Not found: {1}   Failed: {2}   Skipped: {3}" -f
            $counts.Success, $counts.NotFound, $counts.Failed, $counts.Skipped)
    Complete-Operation -LogFile $log
}

try {
    Invoke-ScheduledTasks -Action $Action
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
