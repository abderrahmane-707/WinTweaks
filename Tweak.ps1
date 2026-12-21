#Requires -Version 5.1
#Requires -RunAsAdministrator

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Script folder (falls back to the current directory when pasted into a console)
$script:Root     = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
# Logs and exported files live here
$script:DataRoot = Join-Path $env:ProgramData 'WinTweaks'
$Host.UI.RawUI.WindowTitle = 'WinTweaks'

# Generic helpers (UI, prompts, logging, files)
function Wait-Key {
    param([string]$Message = 'Press any key to continue...')
    Write-Host $Message
    try   { $null = [Console]::ReadKey($true) }
    catch { $null = Read-Host }
}

function Read-YesNo {
    param([Parameter(Mandatory)][string]$Prompt)
    Write-Host -NoNewline "$Prompt [Y/N]: "
    while ($true) {
        try   { $key = [Console]::ReadKey($true).KeyChar.ToString().ToUpper() }
        catch { $key = (((Read-Host).Trim() + ' ').ToUpper())[0].ToString() }
        if ($key -eq 'Y') { Write-Host 'Y'; return $true }
        if ($key -eq 'N') { Write-Host 'N'; return $false }
    }
}

function Confirm-Action {
    param([Parameter(Mandatory)][string]$Warning)
    Clear-Host
    Write-Host $Warning -ForegroundColor Yellow
    return (Read-YesNo 'Continue anyway?')
}

function Write-ErrorLine {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Complete-Operation {
    param([string]$LogFile)
    Write-Host
    if ($LogFile) { Write-Host "More details in: $LogFile" }
    Write-Host
    Write-Host 'The operation is done.'
    Wait-Key
}

function New-LogSession {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$Name
    )
    try {
        Confirm-DataRoot
        $dir = Join-Path $script:DataRoot $Category
        $null = New-Item -ItemType Directory -Path $dir -Force
        $path = Join-Path $dir "$Name.log"
        "Start at $(Get-Date -Format 'HH:mm:ss dd/MM/yyyy')`r`n" | Set-Content -LiteralPath $path -Encoding UTF8
        return $path
    }
    catch {
        Write-ErrorLine "Failed to create log file: $($_.Exception.Message)"
        Wait-Key
        return $null
    }
}

function Write-Log {
    param(
        [Parameter(Mandatory)][string]$LogFile,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Message
    )
    Add-Content -LiteralPath $LogFile -Value $Message -Encoding UTF8
}

function New-TargetFile {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$Name
    )
    try {
        Confirm-DataRoot
        $dir = Join-Path $script:DataRoot $Category
        $null = New-Item -ItemType Directory -Path $dir -Force
        $path = Join-Path $dir $Name
        if (Test-Path -LiteralPath $path) {
            Write-Host
            Write-Host "${path}: Already exists"
            if (-not (Read-YesNo 'Do you want to delete the existing file and start fresh?')) {
                return $null
            }
            Remove-Item -LiteralPath $path -Force
        }
        return $path
    }
    catch {
        Write-ErrorLine "Failed to prepare file: $($_.Exception.Message)"
        Wait-Key
        return $null
    }
}

# Menu engine
function New-MenuItem {
    param(
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][scriptblock]$Action,
        $Argument = $null
    )
    [pscustomobject]@{ Label = $Label; Action = $Action; Argument = $Argument }
}

function Invoke-MenuAction {
    param(
        [Parameter(Mandatory)][scriptblock]$Action,
        $Argument = $null
    )
    try { & $Action $Argument }
    catch {
        Write-Host
        Write-ErrorLine $_.Exception.Message
        Wait-Key
    }
}

function Show-MenuFrame {
    # Alignment: Left Margin 23, Frame Width 75, Col Gap 55
    param(
        [string]$Title,
        [object[]]$Items,
        [string]$BackLabel
    )
    
    $margin = 23
    $width  = 75
    $colGap = 55
    $indent = ' ' * $margin
    
    Write-Host
    if ($Title) {
        $text = " $Title "
        $left = [math]::Floor(($width - $text.Length) / 2)
        $line = ('-' * $left) + $text + ('-' * ($width - $left - $text.Length))
    }
    else {
        $line = '-' * $width
    }
    Write-Host "$indent$line"
    Write-Host

    for ($i = 0; $i -lt $Items.Count; $i += 2) {
        $leftItem  = '[{0}] {1}' -f ($i + 1), $Items[$i].Label
        
        $rightItem = ''
        if ($i + 1 -lt $Items.Count) { 
            $rightItem = '[{0}] {1}' -f ($i + 2), $Items[$i + 1].Label 
        }
        
        # Calculate padding for the first column to ensure the second starts exactly $colGap chars later
        $paddingLen = $colGap - $leftItem.Length
        if ($paddingLen -lt 1) { $paddingLen = 1 }
        
        $lineContent = "{0}{1}" -f $leftItem, (' ' * $paddingLen)
        
        if ($rightItem) {
            $lineContent += $rightItem
        }

        Write-Host "$indent$lineContent"
        Write-Host
    }

    $back = "[0] $BackLabel"
    $backIndent = $margin + [math]::Floor(($width - $back.Length) / 2)
    Write-Host "$(' ' * $backIndent)$back"
    Write-Host
    Write-Host "$indent$('-' * $width)"
}

function Invoke-Menu {
    param(
        [string]$Title,
        [Parameter(Mandatory)][object[]]$Items,
        [string]$BackLabel = 'Back',
        [scriptblock]$Header
    )
    while ($true) {
        Clear-Host
        if ($Header) { & $Header }
        Show-MenuFrame -Title $Title -Items $Items -BackLabel $BackLabel
        Write-Host
        $choice = (Read-Host 'Select an option').Trim()
        if ($choice -eq '0') { return }
        $index = 0
        if ([int]::TryParse($choice, [ref]$index) -and $index -ge 1 -and $index -le $Items.Count) {
            $chosen = $Items[$index - 1]
            Invoke-MenuAction -Action $chosen.Action -Argument $chosen.Argument
            continue
        }
        Write-Host
        Write-ErrorLine "Invalid selection. Please choose a valid option between (0-$($Items.Count))"
        Wait-Key
    }
}

function Show-BinaryChoice {
    # Simple binary choice menu (replaces Invoke-ApplyRevertMenu)
    # Uses fixed indentation to match the requested style
    param(
        [Parameter(Mandatory)][string]$Option1Label,
        [Parameter(Mandatory)][scriptblock]$Option1Action,
        [Parameter(Mandatory)][string]$Option2Label,
        [Parameter(Mandatory)][scriptblock]$Option2Action
    )
    while ($true) {
        Clear-Host
        Write-Host
        Write-Host "     [1] $Option1Label"
        Write-Host
        Write-Host "     [2] $Option2Label"
        Write-Host
        Write-Host '     [0] Back'
        Write-Host
        $choice = (Read-Host 'Select an option').Trim()
        switch ($choice) {
            '1' { 
                Invoke-MenuAction -Action $Option1Action
                return 
            }
            '2' { 
                Invoke-MenuAction -Action $Option2Action
                return 
            }
            '0' { return }
            default {
                Write-Host
                Write-ErrorLine 'Invalid selection. Please choose a valid option between (0-2)'
                Wait-Key
            }
        }
    }
}

# Services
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

function Invoke-ServiceProfile {
    param(
        [Parameter(Mandatory)][string]$FileName,
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$LogName
    )
    $log = New-LogSession -Category 'Performance' -Name $LogName
    if (-not $log) { return }
    $file = Join-Path $script:Root "Files\Performance\$FileName"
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

function Invoke-ServicesMenu {
    $items = @(
        New-MenuItem 'Services Tweaks' {
            Invoke-ServiceProfile -FileName 'ServicesTweaks.txt' `
                -Message 'Tweaking Windows services' -LogName 'ServicesTweaks'
        }
        New-MenuItem 'Services Tweaks (Safe)' {
            Invoke-ServiceProfile -FileName 'SafeServicesTweaks.txt' `
                -Message 'Tweaking Windows services in safe mode' -LogName 'SafeServicesTweaks'
        }
        New-MenuItem 'Default Services' {
            Invoke-ServiceProfile -FileName 'DefaultServices.txt' `
                -Message 'Restoring Windows services to default startup' -LogName 'DefaultServices'
        }
        New-MenuItem 'Export Services' { Export-ServiceStartup }
    )
    Invoke-Menu -Title 'Services' -Items $items
}

# Native command and registry helpers
function Invoke-Native {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$Arguments = @()
    )
    $ErrorActionPreference = 'Continue'
    $out = & $FilePath @Arguments 2>&1 | ForEach-Object { $_.ToString() }
    [pscustomobject]@{
        ExitCode = $LASTEXITCODE
        Output   = ($out -join "`r`n").Trim()
    }
}

function Invoke-ScriptFile {
    param(
        [Parameter(Mandatory)][string]$RelativePath,
        [string[]]$Arguments = @()
    )
    $script:LastScriptExitCode = 1
    $path = Join-Path $script:Root "Files\$RelativePath"
    if (-not (Test-Path -LiteralPath $path)) {
        Write-ErrorLine "File not found: $path"
        return
    }
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$path`"") +
    @($Arguments | ForEach-Object { "`"$_`"" })
    $exe  = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $proc = Start-Process -FilePath $exe -ArgumentList $argList -NoNewWindow -Wait -PassThru
    $script:LastScriptExitCode = $proc.ExitCode
}

function Invoke-InfoScript {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$Name
    )
    $log = New-LogSession -Category $Category -Name $Name
    if (-not $log) { return }
    Clear-Host
    Invoke-ScriptFile -RelativePath "$Category\$Name.ps1" -Arguments @($log)
    Complete-Operation -LogFile $log
}

function Import-RegFile {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$LogFile
    )
    if (-not (Test-Path -LiteralPath $Path)) {
        Write-ErrorLine "File not found: $Path"
        Write-Log $LogFile "[FAILED]: file not found: $Path"
        return $false
    }
    $r = Invoke-Native -FilePath 'reg.exe' -Arguments @('import', $Path)
    Write-Log $LogFile $r.Output
    if ($r.ExitCode -ne 0) {
        Write-ErrorLine "Registry import failed: $Path"
        return $false
    }
    return $true
}

function Invoke-RegProfile {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$LogName,
        [Parameter(Mandatory)][string]$RelativePath,
        [Parameter(Mandatory)][string]$Message
    )
    $log = New-LogSession -Category $Category -Name $LogName
    if (-not $log) { return }
    Write-Host
    Write-Host $Message
    $null = Import-RegFile -Path (Join-Path $script:Root $RelativePath) -LogFile $log
    Complete-Operation -LogFile $log
}

# Scheduled tasks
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
        try { $recorded = @(Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json) }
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

# Clean up
$script:BrowserProcesses = 'chrome', 'brave', 'msedge', 'firefox'
$script:ChromiumBrowsers = @(
    @{ Name = 'Google Chrome';  Path = 'Google\Chrome\User Data' }
    @{ Name = 'Microsoft Edge'; Path = 'Microsoft\Edge\User Data' }
    @{ Name = 'Brave';          Path = 'BraveSoftware\Brave-Browser\User Data' }
)
$script:ChromiumCacheDirs = 'Cache', 'Code Cache', 'GPUCache', 'ShaderCache', 'Media Cache', 'Download Service'

function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return '{0:N2} GB' -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return '{0:N1} MB' -f ($Bytes / 1MB) }
    return '{0:N0} KB' -f ($Bytes / 1KB)
}

function Get-RunningBrowsers {
    @(Get-Process -Name $script:BrowserProcesses -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty Name -Unique)
}

function Stop-Browsers {
    Write-Host 'Closing browsers'
    Get-Process -Name $script:BrowserProcesses -ErrorAction SilentlyContinue |
        Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

function Get-FolderSize {
    param([Parameter(Mandatory)][string]$Path)
    $total = [long]0
    foreach ($file in Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue) {
        $total += $file.Length
    }
    return $total
}

function Clear-FolderContent {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return [long]0 }
    $before = Get-FolderSize -Path $Path
    Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    return [long]($before - (Get-FolderSize -Path $Path))
}

function Stop-Explorer {
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

function Start-Explorer {
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath 'explorer.exe'
    }
}

function Clear-BrowserCache {
    $freed = [long]0
    foreach ($browser in $script:ChromiumBrowsers) {
        $root = Join-Path $env:LOCALAPPDATA $browser.Path
        if (-not (Test-Path -LiteralPath $root)) { continue }
        Write-Host "Cleaning $($browser.Name)"
        foreach ($profileDir in Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue) {
            foreach ($cacheDir in $script:ChromiumCacheDirs) {
                $freed += Clear-FolderContent -Path (Join-Path $profileDir.FullName $cacheDir)
            }
        }
    }
    if (Test-Path -LiteralPath (Join-Path $env:APPDATA 'Mozilla\Firefox')) {
        Write-Host 'Cleaning Mozilla Firefox'
        $profiles = Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles'
        if (Test-Path -LiteralPath $profiles) {
            foreach ($profileDir in Get-ChildItem -LiteralPath $profiles -Directory -Force -ErrorAction SilentlyContinue) {
                foreach ($cacheDir in 'cache2', 'thumbnails', 'jumpListCache', 'startupCache') {
                    $freed += Clear-FolderContent -Path (Join-Path $profileDir.FullName $cacheDir)
                }
            }
        }
        $freed += Clear-FolderContent -Path (Join-Path $env:APPDATA 'Mozilla\Firefox\Crash Reports')
    }
    return $freed
}

function Clear-SystemTraces {
    $freed = [long]0
    Write-Host 'Cleaning Temp and Prefetch folders'
    foreach ($path in $env:TEMP, (Join-Path $env:SystemRoot 'Temp'), (Join-Path $env:SystemRoot 'Prefetch')) {
        $freed += Clear-FolderContent -Path $path
    }
    $recent = Join-Path $env:APPDATA 'Microsoft\Windows\Recent'
    if (Get-ChildItem -Path (Join-Path $recent '*.lnk') -Force -ErrorAction SilentlyContinue) {
        Write-Host 'Clearing recent files'
        Remove-Item -Path (Join-Path $recent '*.lnk') -Force -ErrorAction SilentlyContinue
    }
    Write-Host 'Rebuilding thumbnail and icon cache'
    Stop-Explorer
    $explorerCache = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer'
    Get-ChildItem -LiteralPath $explorerCache -Force -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(thumbcache|iconcache).*\.db$' } |
        Remove-Item -Force -ErrorAction SilentlyContinue
    Start-Explorer
    $history = Join-Path $env:APPDATA 'Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt'
    try { $history = (Get-PSReadLineOption).HistorySavePath }
    catch { Write-Verbose "PSReadLine history path is not available: $($_.Exception.Message)" }
    if ($history -and (Test-Path -LiteralPath $history)) {
        Write-Host 'Clearing PowerShell command history'
        Remove-Item -LiteralPath $history -Force -ErrorAction SilentlyContinue
    }
    Write-Host 'Emptying Recycle Bin'
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    return $freed
}

function Invoke-CleanUp {
    Clear-Host
    $cleanBrowsers = $true
    $running = @(Get-RunningBrowsers)
    if ($running.Count -gt 0) {
        foreach ($name in $running) { Write-Host "$name.exe is currently running" }
        $close = Read-YesNo 'Close browsers to clean them?'
        Write-Host
        if ($close) {
            Stop-Browsers
        }
        else {
            Write-Host 'Skipping browser cleanup'
            $cleanBrowsers = $false
        }
    }
    $freed = [long]0
    if ($cleanBrowsers) { $freed += Clear-BrowserCache }
    $freed += Clear-SystemTraces
    Write-Host
    Write-Host "Freed approximately $(Format-Size $freed)" -ForegroundColor Green
    Complete-Operation
}

# Power plans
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

function Invoke-PowerPlanMenu {
    $items = @(
        New-MenuItem 'Ultimate Performance' {
            Show-BinaryChoice `
                -Option1Label  'Add Ultimate Performance plan' `
                -Option1Action { Invoke-ScriptFile 'Performance\AddUltimatePerformance.ps1'; Complete-Operation } `
                -Option2Label 'Remove Ultimate Performance plan' `
                -Option2Action { Invoke-ScriptFile 'Performance\RemoveUltimatePerformance.ps1'; Complete-Operation }
        }
        New-MenuItem 'High Performance' {
            Set-ActivePowerPlan -Guid '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' -Name 'High Performance'
        }
        New-MenuItem 'Balanced' {
            Set-ActivePowerPlan -Guid $script:BalancedGuid -Name 'Balanced'
        }
        New-MenuItem 'Power Saver' {
            Set-ActivePowerPlan -Guid 'a1841308-3541-4fab-bc81-f71556f20b4a' -Name 'Power Saver'
        }
        New-MenuItem 'Active Plan' {
            Clear-Host
            Invoke-ScriptFile 'Performance\ActivePlan.ps1'
            Complete-Operation
        }
    )
    Invoke-Menu -Title 'Power Plan' -Items $items
}

# Hardware info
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

function Invoke-HardwareInfoMenu {
    $items = @(
        New-MenuItem 'CPU'         { Invoke-InfoScript -Category 'Performance' -Name 'CPUInfo' }
        New-MenuItem 'GPU'         { Invoke-InfoScript -Category 'Performance' -Name 'GPUInfo' }
        New-MenuItem 'Hard Disk'   { Invoke-InfoScript -Category 'Performance' -Name 'HardDiskInfo' }
        New-MenuItem 'RAM'         { Invoke-InfoScript -Category 'Performance' -Name 'MemoryInfo' }
        New-MenuItem 'Motherboard' { Invoke-InfoScript -Category 'Performance' -Name 'MotherboardInfo' }
        New-MenuItem 'Battery'     { Show-BatteryReport }
    )
    Invoke-Menu -Title 'HW Info' -Items $items
}

# Performance menu
function Invoke-PerformanceMenu {
    $items = @(
        New-MenuItem 'Services' { Invoke-ServicesMenu }
        New-MenuItem 'Scheduled Tasks' {
            Show-BinaryChoice `
                -Option1Label  'Disable unnecessary scheduled tasks' `
                -Option1Action { Invoke-ScheduledTasks -Action Disable } `
                -Option2Label 'Enable previously disabled scheduled tasks' `
                -Option2Action { Invoke-ScheduledTasks -Action Enable }
        }
        New-MenuItem 'Boot Up' {
            Show-BinaryChoice `
                -Option1Label  'Apply boot-up tweaks' `
                -Option1Action {
                Invoke-RegProfile -Category 'Performance' -LogName 'BootTweaks' `
                    -RelativePath 'Files\Performance\BootTweaks.reg' `
                    -Message 'Importing boot-up tweaks registry settings'
            } `
                -Option2Label 'Restore default boot-up settings' `
                -Option2Action {
                Invoke-RegProfile -Category 'Performance' -LogName 'DefaultBootSettings' `
                    -RelativePath 'Files\Performance\DefaultBootSettings.reg' `
                    -Message 'Importing default boot-up registry settings'
            }
        }
        New-MenuItem 'Clean Up'      { Invoke-CleanUp }
        New-MenuItem 'Power Plan'    { Invoke-PowerPlanMenu }
        New-MenuItem 'Hardware Info' { Invoke-HardwareInfoMenu }
    )
    Invoke-Menu -Title 'Performance' -Items $items
}

# Shared helpers for the Security section
function Write-Report {
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text,
        [string]$LogFile
    )
    if ($LogFile) { Write-Log $LogFile $Text } else { Write-Host $Text }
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

function Remove-FolderLogged {
    param(
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$Path,
        [string]$LogFile
    )
    if (-not (Test-Path -LiteralPath $Path)) { return }
    Write-Host $Message
    Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue -ErrorVariable failures
    foreach ($f in $failures) { Write-Report "[FAILED]: $($f.Exception.Message)" $LogFile }
}

function Remove-FileLogged {
    param(
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$Path,
        [string]$LogFile
    )
    if (-not (Get-ChildItem -Path $Path -Force -ErrorAction SilentlyContinue)) { return }
    Write-Host $Message
    Remove-Item -Path $Path -Force -ErrorAction SilentlyContinue -ErrorVariable failures
    foreach ($f in $failures) { Write-Report "[FAILED]: $($f.Exception.Message)" $LogFile }
}

function Invoke-NativeLogged {
    param(
        [string]$Message,
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$Arguments = @(),
        [Parameter(Mandatory)][string]$LogFile
    )
    if ($Message) { Write-Host $Message }
    $r = Invoke-Native -FilePath $FilePath -Arguments $Arguments
    if ($r.Output) { Write-Log $LogFile $r.Output }
    return $r
}

function Clear-DnsResolverCache {
    param([string]$LogFile)
    Write-Host 'Flushing DNS cache'
    try { Clear-DnsClientCache -ErrorAction Stop }
    catch {
        $r = Invoke-Native -FilePath 'ipconfig.exe' -Arguments @('/flushdns')
        if ($LogFile) { Write-Log $LogFile $r.Output }
    }
}

function Request-Restart {
    Write-Host
    if (Read-YesNo 'Do you want to restart your computer?') {
        Write-Host 'Your computer will restart in 5 seconds'
        $null = Invoke-Native -FilePath 'shutdown.exe' -Arguments @('/r', '/t', '5')
        Start-Sleep -Seconds 3
    }
}

function New-TargetFolder {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$Name
    )
    $path = Join-Path (Join-Path $script:DataRoot $Category) $Name
    Confirm-DataRoot
    if (Test-Path -LiteralPath $path) {
        Write-Host
        Write-Host "${path}: Already exists"
        if (-not (Read-YesNo 'Do you want to delete the existing backup folder and start fresh?')) { return $null }
        Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $path) {
            Write-Host
            Write-ErrorLine "Failed to delete existing folder: $path"
            Wait-Key
            return $null
        }
    }
    try { $null = New-Item -ItemType Directory -Path $path -Force -ErrorAction Stop }
    catch {
        Write-Host
        Write-ErrorLine "Failed to create: $path"
        Wait-Key
        return $null
    }
    return $path
}

function Move-FolderWithAcl {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination,
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$Verb,
        [Parameter(Mandatory)][string]$LogFile
    )
    if (-not (Test-Path -LiteralPath $Source)) { return $true }
    Write-Host $Message
    $r = Invoke-NativeLogged -FilePath 'robocopy.exe' -LogFile $LogFile `
        -Arguments @($Source, $Destination, '/E', '/COPYALL', '/MOVE', '/R:0', '/W:0')
    if ($r.ExitCode -ge 8) {
        Write-ErrorLine "Failed to ${Verb}: $Source"
        return $false
    }
    return $true
}

function Invoke-SecurityBaseline {
    param(
        [Parameter(Mandatory)][string]$InfFile,
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$FailMessage,
        [Parameter(Mandatory)][string]$LogFile
    )
    $db = Join-Path $env:TEMP 'defltbase.sdb'
    $r = Invoke-NativeLogged -Message $Message -FilePath 'secedit.exe' -LogFile $LogFile `
        -Arguments @('/configure', '/cfg', $InfFile, '/db', $db, '/verbose')
    if ($r.ExitCode -ne 0) { Write-ErrorLine $FailMessage; return $false }
    return $true
}

# Hosts file
$script:HostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$script:Latin1 = [System.Text.Encoding]::GetEncoding(28591)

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

# Windows telemetry
$script:TelemetryServices = 'DiagTrack', 'dmwappushsvc', 'WerSvc'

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

# Privacy cleanup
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

# Windows Updates
function Disable-WindowsUpdates {
    $log = New-LogSession -Category 'Security' -Name 'DisableUpdates'
    if (-not $log) { return }
    $names = 'BITS', 'UsoSvc', 'wuauserv'
    Write-Host
    Write-Host 'Disabling Windows Updates via registry'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\DisableUpdates.reg') -LogFile $log
    Write-Host 'Disabling Windows Update services'
    Set-ServiceStartupLog -Names $names -StartMode 'disabled' -LogFile $log
    Write-Host 'Stopping Windows Update services'
    Invoke-ServiceControl -Action Stop -Names $names -LogFile $log
    Remove-FolderLogged -Message 'Deleting SoftwareDistribution folder' -Path (Join-Path $env:SystemRoot 'SoftwareDistribution') -LogFile $log
    Remove-FileLogged   -Message 'Deleting Windows Update log file'     -Path (Join-Path $env:SystemRoot 'WindowsUpdate.log')    -LogFile $log
    Complete-Operation -LogFile $log
}

function Enable-WindowsUpdates {
    $log = New-LogSession -Category 'Security' -Name 'DefaultUpdates'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Restoring default Windows Update registry settings'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\DefaultUpdates.reg') -LogFile $log
    Write-Host 'Restoring Windows Update services to default startup'
    Set-ServiceStartupLog -Names 'UsoSvc' -StartMode 'delayed-auto' -LogFile $log
    Set-ServiceStartupLog -Names 'BITS', 'wuauserv' -StartMode 'demand' -LogFile $log
    Complete-Operation -LogFile $log
}

function Reset-WindowsUpdates {
    if (-not (Confirm-Action 'WARNING: This will purge all Windows Update data and reset security policies')) { return }
    $log = New-LogSession -Category 'Security' -Name 'ResetUpdates'
    if (-not $log) { return }
    $system32 = Join-Path $env:SystemRoot 'System32'
    Write-Host
    Write-Host 'Resetting Windows Update registry keys to default'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\ResetUpdates.reg') -LogFile $log
    Write-Host 'Stopping Windows Update services'
    Invoke-ServiceControl -Action Stop -LogFile $log `
        -Names 'BITS', 'CryptSvc', 'DoSvc', 'UsoSvc', 'WaaSMedicSvc', 'wuauserv', 'WinHttpAutoProxySvc'
    Remove-FolderLogged -Message 'Deleting SoftwareDistribution folder' -Path (Join-Path $env:SystemRoot 'SoftwareDistribution') -LogFile $log
    Remove-FolderLogged -Message 'Deleting Catroot2 folder' -Path (Join-Path $system32 'catroot2') -LogFile $log
    Remove-FileLogged   -Message 'Clearing BITS queue manager data files' `
        -Path (Join-Path $env:ALLUSERSPROFILE 'Microsoft\Network\Downloader\qmgr*.dat') -LogFile $log
    Remove-FileLogged   -Message 'Deleting Windows Update log file' -Path (Join-Path $env:SystemRoot 'WindowsUpdate.log') -LogFile $log
    Write-Host 'Resetting security descriptors for BITS and wuauserv services'
    $sddl = 'D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWLOCRRC;;;AU)(A;;CCLCSWRPWPDTLOCRRC;;;PU)'
    foreach ($svc in 'bits', 'wuauserv') {
        $null = Invoke-NativeLogged -FilePath 'sc.exe' -Arguments @('sdset', $svc, $sddl) -LogFile $log
    }
    Write-Host 'Re-registering critical system libraries'
    $dlls = 'atl.dll', 'urlmon.dll', 'mshtml.dll', 'shdocvw.dll', 'browseui.dll', 'jscript.dll', 'vbscript.dll',
    'scrrun.dll', 'msxml.dll', 'msxml3.dll', 'msxml6.dll', 'actxprxy.dll', 'softpub.dll', 'wintrust.dll',
    'dssenh.dll', 'rsaenh.dll', 'gpkcsp.dll', 'sccbase.dll', 'slbcsp.dll', 'cryptdlg.dll', 'oleaut32.dll',
    'ole32.dll', 'shell32.dll', 'initpki.dll', 'wuapi.dll', 'wuaueng.dll', 'wups.dll', 'wups2.dll',
    'qmgr.dll', 'qmgrprxy.dll', 'wucltux.dll', 'muweb.dll'
    foreach ($dll in $dlls) {
        $path = Join-Path $system32 $dll
        if (Test-Path -LiteralPath $path) {
            $null = Invoke-NativeLogged -FilePath 'regsvr32.exe' -Arguments @('/s', $path) -LogFile $log
        }
    }
    $null = Invoke-SecurityBaseline -InfFile (Join-Path $env:SystemRoot 'inf\defltbase.inf') `
        -Message 'Applying default security policy baseline' `
        -FailMessage 'Failed to apply default security policy baseline' -LogFile $log
    Write-Host 'Clearing all BITS download jobs'
    try { Get-BitsTransfer -AllUsers -ErrorAction Stop | Remove-BitsTransfer -ErrorAction Stop }
    catch { Write-Log $log "[FAILED]: BITS jobs : $($_.Exception.Message)" }
    Write-Host 'Restoring Windows Update services to default startup'
    Set-ServiceStartupLog -Names 'CryptSvc' -StartMode 'auto' -LogFile $log
    Set-ServiceStartupLog -Names 'UsoSvc', 'DoSvc' -StartMode 'delayed-auto' -LogFile $log
    Set-ServiceStartupLog -Names 'BITS', 'WaaSMedicSvc', 'wuauserv', 'WinHttpAutoProxySvc' -StartMode 'demand' -LogFile $log
    Write-Host 'Resetting TCP/IP stack, Winsock, and proxies'
    $null = Invoke-NativeLogged -FilePath 'netsh.exe' -Arguments @('int', 'ip', 'reset')            -LogFile $log
    $null = Invoke-NativeLogged -FilePath 'netsh.exe' -Arguments @('winsock', 'reset')              -LogFile $log
    $null = Invoke-NativeLogged -FilePath 'netsh.exe' -Arguments @('winhttp', 'reset', 'proxy')     -LogFile $log
    Clear-DnsResolverCache -LogFile $log
    $null = Invoke-NativeLogged -Message 'Releasing IP addresses' -FilePath 'ipconfig.exe' -Arguments @('/release') -LogFile $log
    $null = Invoke-NativeLogged -Message 'Renewing IP addresses'  -FilePath 'ipconfig.exe' -Arguments @('/renew')   -LogFile $log
    Write-Host 'Registering DNS name'
    try { Register-DnsClient -ErrorAction Stop }
    catch { Write-Log $log "[FAILED]: DNS registration : $($_.Exception.Message)" }
    Request-Restart
    Complete-Operation -LogFile $log
}

function Invoke-WindowsUpdatesMenu {
    $items = @(
        New-MenuItem 'Disable Updates'         { Disable-WindowsUpdates }
        New-MenuItem 'Enable Updates'          { Enable-WindowsUpdates }
        New-MenuItem 'Reset / Repair Updates'  { Reset-WindowsUpdates }
    )
    Invoke-Menu -Title 'Windows Updates' -Items $items
}

# Security hardening
function Enable-SecurityHardening {
    $log = New-LogSession -Category 'Security' -Name 'EnhanceSecurity'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Applying security hardening registry settings'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\EnhanceSecurity.reg') -LogFile $log
    Write-Host 'Disabling unsafe Windows features'
    Invoke-ScriptFile -RelativePath 'Security\DisableUnsafeFeature.ps1' -Arguments @($log)
    Write-Host 'Disabling unsafe Windows services'
    $unsafe = 'mrxsmb10', 'RemoteRegistry', 'SNMP', 'SNMPTRAP'
    Invoke-ServiceControl -Action Stop -Names $unsafe -LogFile $log
    Set-ServiceStartupLog -Names $unsafe -StartMode 'disabled' -LogFile $log
    Write-Host 'Removing temporary default user account'
    $user = Get-LocalUser -Name 'defaultuser0' -ErrorAction SilentlyContinue
    if (-not $user) {
        Write-Log $log '[NOT FOUND]: defaultuser0'
    }
    else {
        try   { Remove-LocalUser -InputObject $user -ErrorAction Stop; Write-Log $log '[SUCCESS]: defaultuser0 _ removed' }
        catch { Write-Log $log "[FAILED]: defaultuser0 : $($_.Exception.Message)" }
    }
    Complete-Operation -LogFile $log
}

function Restore-SecurityDefaults {
    $log = New-LogSession -Category 'Security' -Name 'DefaultSecurity'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Restoring default Windows security registry settings'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\DefaultSecurity.reg') -LogFile $log
    Complete-Operation -LogFile $log
}

# Group policies
function Backup-PolicyKey {
    param(
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][string]$BackupFile,
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][string]$LogFile
    )
    if (-not (Test-Path -LiteralPath "Registry::$Key")) { return $false }
    Write-Host "Backing up $Label Policies registry key"
    $r = Invoke-NativeLogged -FilePath 'reg.exe' -Arguments @('export', $Key, $BackupFile, '/y') -LogFile $LogFile
    if ($r.ExitCode -ne 0) {
        Write-ErrorLine "Failed to back up: $Key"
        Write-Host 'Skipping deletion for this key'
        Write-Host
        return $false
    }
    return $true
}

function Remove-PolicyKey {
    param(
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][string]$LogFile
    )
    Write-Host "Deleting $Label Policies registry key"
    try { Remove-Item -LiteralPath "Registry::$Key" -Recurse -Force -ErrorAction Stop }
    catch {
        Write-ErrorLine "Failed to delete: $Key"
        Write-Log $LogFile "[FAILED]: $Key : $($_.Exception.Message)"
    }
}

function Remove-AllPolicies {
    if (-not (Confirm-Action 'WARNING: This will RESET all Group Policy settings to system defaults')) { return }
    $backupDir = New-TargetFolder -Category 'Security' -Name 'GroupPolicyBackup'
    if (-not $backupDir) { return }
    $log = New-LogSession -Category 'Security' -Name 'RemoveAllPolicies'
    if (-not $log) { return }
    $gpDir     = Join-Path $env:WinDir 'System32\GroupPolicy'
    $gpuDir    = Join-Path $env:WinDir 'System32\GroupPolicyUsers'
    $infFile   = Join-Path $env:SystemRoot 'inf\defltbase.inf'
    $secBackup = Join-Path $backupDir 'SecurityBackup.inf'
    Write-Host
    $deleteHklm = Backup-PolicyKey -Key 'HKLM\Software\Policies' -BackupFile (Join-Path $backupDir 'HKLM_Policies_Backup.reg') -Label 'HKLM' -LogFile $log
    $deleteHkcu = Backup-PolicyKey -Key 'HKCU\Software\Policies' -BackupFile (Join-Path $backupDir 'HKCU_Policies_Backup.reg') -Label 'HKCU' -LogFile $log
    $applyBaseline = $false
    if (Test-Path -LiteralPath $infFile) {
        Write-Host 'Backing up current security policies'
        $r = Invoke-NativeLogged -FilePath 'secedit.exe' -Arguments @('/export', '/cfg', $secBackup) -LogFile $log
        if ($r.ExitCode -eq 0) {
            $applyBaseline = $true
        }
        else {
            Write-ErrorLine "Failed to back up: $infFile"
            Write-Host 'Skipping baseline security reset'
            Write-Host
        }
    }
    $null = Move-FolderWithAcl -Source $gpDir  -Destination (Join-Path $backupDir 'GroupPolicy')      -Verb 'move' -LogFile $log -Message 'Moving and backing up GroupPolicy folder'
    $null = Move-FolderWithAcl -Source $gpuDir -Destination (Join-Path $backupDir 'GroupPolicyUsers') -Verb 'move' -LogFile $log -Message 'Moving and backing up GroupPolicyUsers folder'
    if ($deleteHklm) { Remove-PolicyKey -Key 'HKLM\Software\Policies' -Label 'HKLM' -LogFile $log }
    if ($deleteHkcu) { Remove-PolicyKey -Key 'HKCU\Software\Policies' -Label 'HKCU' -LogFile $log }
    if ($applyBaseline) {
        $null = Invoke-SecurityBaseline -InfFile $infFile -LogFile $log `
            -Message 'Applying default security policy baseline' `
            -FailMessage 'Failed to apply default security policy baseline'
    }
    Write-Host
    Write-Host 'Applying Group Policy update'
    $null = Invoke-Native -FilePath 'gpupdate.exe' -Arguments @('/force')
    Write-Host "Backup files saved in: $backupDir"
    Complete-Operation -LogFile $log
}

function Restore-AllPolicies {
    if (-not (Confirm-Action 'WARNING: Restoring previous Group Policy settings will overwrite current changes')) { return }
    $log = New-LogSession -Category 'Security' -Name 'RestoreAllPolicies'
    if (-not $log) { return }
    $backupDir  = Join-Path $script:DataRoot 'Security\GroupPolicyBackup'
    $backupGp   = Join-Path $backupDir 'GroupPolicy'
    $backupGpu  = Join-Path $backupDir 'GroupPolicyUsers'
    $hklmBackup = Join-Path $backupDir 'HKLM_Policies_Backup.reg'
    $hkcuBackup = Join-Path $backupDir 'HKCU_Policies_Backup.reg'
    $secBackup  = Join-Path $backupDir 'SecurityBackup.inf'
    $found = @($backupGp, $backupGpu, $hklmBackup, $hkcuBackup, $secBackup |
        Where-Object { Test-Path -LiteralPath $_ })
    if ($found.Count -eq 0) {
        Write-Host 'No backup files found to restore'
        Complete-Operation -LogFile $log
        return
    }
    $null = Move-FolderWithAcl -Source $backupGp  -Destination (Join-Path $env:WinDir 'System32\GroupPolicy')      -Verb 'restore' -LogFile $log -Message 'Restoring GroupPolicy folder'
    $null = Move-FolderWithAcl -Source $backupGpu -Destination (Join-Path $env:WinDir 'System32\GroupPolicyUsers') -Verb 'restore' -LogFile $log -Message 'Restoring GroupPolicyUsers folder'
    foreach ($item in @(@($hklmBackup, 'Restoring HKLM Policies registry keys'), @($hkcuBackup, 'Restoring HKCU Policies registry keys'))) {
        if (Test-Path -LiteralPath $item[0]) {
            Write-Host $item[1]
            $null = Import-RegFile -Path $item[0] -LogFile $log
        }
    }
    if (Test-Path -LiteralPath $secBackup) {
        $null = Invoke-SecurityBaseline -InfFile $secBackup -LogFile $log `
            -Message 'Restoring security policy baseline' `
            -FailMessage "Failed to restore: $secBackup"
    }
    $null = Invoke-Native -FilePath 'gpupdate.exe' -Arguments @('/force')
    Complete-Operation -LogFile $log
}

# Privacy and Security menu
function Invoke-SecurityMenu {
    $items = @(
        New-MenuItem 'Windows Telemetry' {
            Show-BinaryChoice `
                -Option1Label  'Disable Windows telemetry' `
                -Option1Action { Disable-Telemetry } `
                -Option2Label 'Restore default Windows telemetry' `
                -Option2Action { Restore-Telemetry }
        }
        New-MenuItem 'Privacy Cleanup'   { Invoke-PrivacyCleanup }
        New-MenuItem 'Windows Updates'   { Invoke-WindowsUpdatesMenu }
        New-MenuItem 'Enhance Security' {
            Show-BinaryChoice `
                -Option1Label  'Enhance system security' `
                -Option1Action { Enable-SecurityHardening } `
                -Option2Label 'Restore default system security' `
                -Option2Action { Restore-SecurityDefaults }
        }
        New-MenuItem 'Group Policies' {
            Show-BinaryChoice `
                -Option1Label  'Remove all policy settings' `
                -Option1Action { Remove-AllPolicies } `
                -Option2Label 'Restore all policy settings (from backup files)' `
                -Option2Action { Restore-AllPolicies }
        }
        New-MenuItem 'Security Info' { Invoke-InfoScript -Category 'Security' -Name 'SecurityInfo' }
    )
    Invoke-Menu -Title 'Privacy and Security' -Items $items
}

# Network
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

$script:DnsProviders = @(
    @{ Label = 'Google Public';     Name = 'Google Public DNS';     V4 = '8.8.8.8',        '8.8.4.4';         V6 = '2001:4860:4860::8888', '2001:4860:4860::8844' }
    @{ Label = 'Cloudflare';        Name = 'Cloudflare DNS';        V4 = '1.1.1.1',        '1.0.0.1';         V6 = '2606:4700:4700::1111', '2606:4700:4700::1001' }
    @{ Label = 'Cloudflare Family'; Name = 'Cloudflare Family DNS'; V4 = '1.1.1.3',        '1.0.0.3';         V6 = '2606:4700:4700::1113', '2606:4700:4700::1003' }
    @{ Label = 'AdGuard';           Name = 'AdGuard DNS';           V4 = '94.140.14.14',   '94.140.15.15';    V6 = '2a10:50c0::ad1:ff',    '2a10:50c0::ad2:ff' }
    @{ Label = 'Clean Browsing';    Name = 'Clean Browsing DNS';    V4 = '185.228.168.168', '185.228.169.168'; V6 = '2a0d:2a00:1::',        '2a0d:2a00:2::' }
    @{ Label = 'Quad9';             Name = 'Quad9 DNS';             V4 = '9.9.9.9',        '149.112.112.112'; V6 = '2620:fe::fe',          '2620:fe::9' }
    @{ Label = 'OpenDNS';           Name = 'OpenDNS';               V4 = '208.67.222.222', '208.67.220.220';  V6 = '2620:119:35::35',     '2620:119:53::53' }
)

function Set-DnsProvider {
    param([Parameter(Mandatory)][hashtable]$Provider)
    $log = New-LogSession -Category 'Network' -Name 'DNS'
    if (-not $log) { return }
    Write-Host
    Write-Host "Setting $($Provider.Name) on all connected interfaces"
    Invoke-ScriptFile -RelativePath 'Network\SetDNS.ps1' -Arguments @(
        '-DnsIPv4Primary',   $Provider.V4[0]
        '-DnsIPv4Secondary', $Provider.V4[1]
        '-DnsIPv6Primary',   $Provider.V6[0]
        '-DnsIPv6Secondary', $Provider.V6[1]
    )
    Complete-Operation -LogFile $log
}

function Invoke-DnsMenu {
    $items = @()
    foreach ($provider in $script:DnsProviders) {
        $items += New-MenuItem -Label $provider.Label -Action { param($p) Set-DnsProvider -Provider $p } -Argument $provider
    }
    $items += New-MenuItem 'Default' {
        Clear-Host
        Invoke-ScriptFile -RelativePath 'Network\SetDHCP.ps1'
        Complete-Operation
    }
    $items += New-MenuItem 'DNS Server Test' {
        Clear-Host
        Invoke-ScriptFile -RelativePath 'Network\DNSTest.ps1'
        Complete-Operation
    }
    $items += New-MenuItem 'DNS Status' {
        Clear-Host
        Invoke-ScriptFile -RelativePath 'Network\DNSStatus.ps1'
        Complete-Operation
    }
    Invoke-Menu -Title 'DNS Server' -Items $items
}

function Export-WifiPasswords {
    $target = New-TargetFile -Category 'Network' -Name 'Wi-Fi_Passwords.log'
    if (-not $target) {
        Write-Host
        Write-Host 'The operation was cancelled'
        Wait-Key
        return
    }
    Clear-Host
    Invoke-ScriptFile -RelativePath 'Network\WifiPassword.ps1' -Arguments @($target)
    Write-Host
    Write-Host "Wi-Fi passwords file saved in: $target"
    Complete-Operation
}

function Invoke-NetworkMenu {
    $items = @(
        New-MenuItem 'Reset Network' { Reset-Network }
        New-MenuItem 'Wi-Fi Passwords' { Export-WifiPasswords }
        New-MenuItem 'Change DNS' { Invoke-DnsMenu }
        New-MenuItem 'Network Info' { Invoke-InfoScript -Category 'Network' -Name 'NetworkInfo' }
    )
    Invoke-Menu -Title 'Network' -Items $items
}

# Packages (Chocolatey)
function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
    $choco = [Environment]::GetEnvironmentVariable('ChocolateyInstall', 'Machine')
    if ($choco) { $env:ChocolateyInstall = $choco }
}

function Confirm-Chocolatey {
    if (Get-Command -Name 'choco.exe' -ErrorAction SilentlyContinue) { return $true }
    Clear-Host
    if (-not (Read-YesNo 'choco not found in PATH. Do you want to install the Chocolatey package manager?')) {
        return $false
    }
    Write-Host
    Write-Host 'Installing Chocolatey'
    Invoke-ScriptFile -RelativePath 'Packages\InstallChoco.ps1'
    Update-SessionPath
    if (-not (Get-Command -Name 'choco.exe' -ErrorAction SilentlyContinue)) {
        Write-Host
        Write-Host 'Chocolatey installation failed or choco was not found in PATH' -ForegroundColor Red
        Wait-Key
        return $false
    }
    return $true
}

function Invoke-Choco {
    param([Parameter(Mandatory)][string[]]$Arguments)
    $exe  = (Get-Command -Name 'choco.exe' -ErrorAction Stop).Source
    $proc = Start-Process -FilePath $exe -ArgumentList $Arguments -NoNewWindow -Wait -PassThru
    return $proc.ExitCode
}

function Read-PackageList {
    param([Parameter(Mandatory)][string]$File)
    if (-not (Test-Path -LiteralPath $File)) {
        Write-ErrorLine "File not found: $File"
        return @()
    }
    $packages = foreach ($line in Get-Content -LiteralPath $File) {
        $line = $line.Trim()
        if (-not $line -or $line.StartsWith('#')) { continue }
        $parts = $line -split '\|', 2
        $id    = $parts[0].Trim()
        if (-not $id) { continue }
        [pscustomobject]@{
            Id       = $id
            Label    = if ($parts.Count -gt 1 -and $parts[1].Trim()) { $parts[1].Trim() } else { $id }
            Selected = $false
        }
    }
    @($packages)
}

function Show-PackageMenu {
    param([Parameter(Mandatory)][object[]]$Packages)
    Clear-Host
    Write-Host
    Write-Host (' ' * 58 + '\\!//')
    Write-Host (' ' * 58 + '(o o)')
    Write-Host (' ' * 14 + '-------------------------------oOOo-(_)-oOOo-------------------------------')
    Write-Host (' ' * 39 + 'Chocolatey Package Manager')
    Write-Host (' ' * 14 + ('-' * 75))
    Write-Host
    $count = $Packages.Count
    $rows  = [int][math]::Ceiling($count / 3)
    $longest = ($Packages | ForEach-Object { $_.Label.Length } | Measure-Object -Maximum).Maximum
    $width   = [math]::Max(25, $longest + 8)
    for ($r = 0; $r -lt $rows; $r++) {
        Write-Host -NoNewline (' ' * 18)
        for ($c = 0; $c -lt 3; $c++) {
            $i = $r + $rows * $c
            if ($i -ge $count) { continue }
            $p     = $Packages[$i]
            $mark  = if ($p.Selected) { '*' } else { ' ' }
            $cell  = ('{0} [{1}] {2}' -f $mark, ($i + 1), $p.Label).PadRight($width)
            $color = @{}
            if ($p.Selected) { $color.ForegroundColor = 'Green' }
            Write-Host -NoNewline $cell @color
        }
        Write-Host
    }
    Write-Host
    Write-Host '   [U] Update Packages'
    Write-Host '   [R] Remove Packages'
    Write-Host
    Write-Host (' ' * 14 + ('-' * 75))
    Write-Host
    Write-Host (' ' * 20 + '[A] Select All            [D] Deselect All            [0] Back')
    Write-Host
    Write-Host 'Tip: You can select multiple items, e.g. 1,3,5 or 1-5 or 1-3,7,10-12'
}

function Switch-PackageSelection {
    param(
        [Parameter(Mandatory)][object[]]$Packages,
        [Parameter(Mandatory)][string]$InputText
    )
    $invalid = [System.Collections.Generic.List[string]]::new()
    $max     = $Packages.Count
    foreach ($token in @($InputText -split '[,\s]+' | Where-Object { $_ })) {
        $numbers = $null
        if ($token -match '^(\d{1,9})-(\d{1,9})$') {
            $from = [int]$Matches[1]
            $to   = [int]$Matches[2]
            if ($from -ge 1 -and $to -le $max -and $from -le $to) { $numbers = $from..$to }
        }
        elseif ($token -match '^\d{1,9}$') {
            $n = [int]$token
            if ($n -ge 1 -and $n -le $max) { $numbers = @($n) }
        }
        if ($null -eq $numbers) { $invalid.Add($token); continue }
        foreach ($n in $numbers) { $Packages[$n - 1].Selected = -not $Packages[$n - 1].Selected }
    }
    if ($invalid.Count -gt 0) {
        Write-Host
        Write-Host "Invalid or out-of-range input: $($invalid -join ' ')"
        Wait-Key
    }
}

function Install-SelectedPackages {
    param([Parameter(Mandatory)][object[]]$Packages)
    $ids = @($Packages | Where-Object { $_.Selected } | ForEach-Object { $_.Id })
    if ($ids.Count -eq 0) {
        Write-Host
        Write-Host 'No packages selected'
        Wait-Key
        return $false
    }
    Clear-Host
    Write-Host 'Selected packages:'
    foreach ($id in $ids) { Write-Host "    - $id" }
    Write-Host
    if (-not (Read-YesNo 'Do you want to continue?')) {
        Write-Host
        Write-Host 'The operation was cancelled'
        Wait-Key
        return $false
    }
    Write-Host
    $null = Invoke-Choco -Arguments (@('install') + $ids + @('--ignorechecksum', '-y'))
    return $true
}

function Invoke-PackageAction {
    param([Parameter(Mandatory)][ValidateSet('Update', 'Remove')][string]$Mode)
    Clear-Host
    if ($Mode -eq 'Update') {
        Write-Host 'Checking for available updates:'
        $listArgs = @('outdated', '-r')
        $progress = 'Updating'
    }
    else {
        Write-Host 'Installed packages:'
        $listArgs = @('list', '-r')
        $progress = 'Removing'
    }
    Write-Host
    $r = Invoke-Native -FilePath 'choco.exe' -Arguments $listArgs
    $entries = @($r.Output -split "\r?\n" | Where-Object { $_ -match '\|' } | ForEach-Object {
            $f = $_ -split '\|'
            [pscustomobject]@{ Name = $f[0].Trim(); Current = $f[1]; Available = if ($f.Count -gt 2) { $f[2] } else { '' } }
        })
    if ($entries.Count -eq 0) {
        Write-Host 'Nothing found'
        Wait-Key
        return $false
    }
    foreach ($e in $entries) {
        if ($Mode -eq 'Update') { Write-Host ('{0}  {1} -> {2}' -f $e.Name, $e.Current, $e.Available) }
        else                    { Write-Host ('{0} {1}' -f $e.Name, $e.Current) }
    }
    Write-Host
    Write-Host ('-' * 80)
    Write-Host "Type ALL to $progress everything"
    Write-Host 'Or type the exact name(s) as shown above, separated by spaces'
    Write-Host 'Type 0 to go back'
    Write-Host ('-' * 80)
    $choice = (Read-Host '-->').Trim()
    if (-not $choice -or $choice -eq '0') { return $false }
    if ($choice -eq 'ALL') {
        $targets = @($entries | ForEach-Object { $_.Name })
        if ($Mode -eq 'Remove') { $targets = @($targets | Where-Object { $_ -notmatch 'chocolatey' }) }
    }
    else {
        $targets = [System.Collections.Generic.List[string]]::new()
        foreach ($typed in @($choice -split '[,\s]+' | Where-Object { $_ })) {
            $known = $entries | Where-Object { $_.Name -eq $typed } | Select-Object -First 1
            if (-not $known) { Write-Host "Unknown package: $typed" -ForegroundColor Yellow; continue }
            if (-not $targets.Contains($known.Name)) { $targets.Add($known.Name) }
        }
        $targets = @($targets)
    }
    if ($targets.Count -eq 0) {
        Write-Host
        Write-Host 'No valid packages selected'
        Wait-Key
        return $false
    }
    Write-Host
    Write-Host "$progress the following packages:"
    foreach ($t in $targets) { Write-Host "    - $t" }
    Write-Host
    if (-not (Read-YesNo 'Do you want to continue?')) { return $false }
    Write-Host
    if ($Mode -eq 'Update') { $chocoArgs = @('upgrade') + $targets + @('--ignorechecksum', '-y') }
    else                    { $chocoArgs = @('uninstall') + $targets + @('-y') }
    $null = Invoke-Choco -Arguments $chocoArgs
    return $true
}

function Invoke-ChocolateyMenu {
    if (-not (Confirm-Chocolatey)) { return }
    $packages = @(Read-PackageList -File (Join-Path $script:Root 'Files\Packages\PackageList.txt'))
    if ($packages.Count -eq 0) {
        Write-ErrorLine 'The package list is empty or could not be read'
        Wait-Key
        return
    }
    while ($true) {
        Show-PackageMenu -Packages $packages
        $choice = (Read-Host '--> Select option(s) and press [S] to Start').Trim()
        if (-not $choice) { continue }
        switch ($choice.ToUpper()) {
            '0' { return }
            'S' {
                if (Install-SelectedPackages -Packages $packages) {
                    Complete-Operation
                    foreach ($p in $packages) { $p.Selected = $false }
                }
            }
            'A' { foreach ($p in $packages) { $p.Selected = $true } }
            'D' { foreach ($p in $packages) { $p.Selected = $false } }
            'U' { if (Invoke-PackageAction -Mode Update) { Complete-Operation } }
            'R' { if (Invoke-PackageAction -Mode Remove) { Complete-Operation } }
            default { Switch-PackageSelection -Packages $packages -InputText $choice }
        }
    }
}

function Remove-AllStoreApps {
    if (-not (Confirm-Action 'WARNING: This will remove ALL Microsoft Store apps')) { return }
    Invoke-ScriptFile -RelativePath 'Packages\Remove_All_MS.ps1'
    Complete-Operation
}

function Invoke-PackagesMenu {
    $items = @(
        New-MenuItem 'Chocolatey'          { Invoke-ChocolateyMenu }
        New-MenuItem 'Remove ALL MS Apps'  { Remove-AllStoreApps }
        New-MenuItem 'Packages Info'       { Invoke-InfoScript -Category 'Packages' -Name 'ProgramsInfo' }
    )
    Invoke-Menu -Title 'Packages' -Items $items
}

# Customization
function New-RegSetOp {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][AllowEmptyString()]$Value,
        [ValidateSet('String', 'ExpandString', 'DWord', 'Binary')][string]$Type = 'String'
    )
    @{ Kind = 'Set'; Path = $Path; Name = $Name; Value = $Value; Type = $Type }
}

function New-RegRemoveValueOp {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name)
    @{ Kind = 'RemoveValue'; Path = $Path; Name = $Name }
}

function New-RegRemoveKeyOp {
    param([Parameter(Mandatory)][string]$Path)
    @{ Kind = 'RemoveKey'; Path = $Path; Name = '' }
}

function New-ServiceOp {
    param([Parameter(Mandatory)][string[]]$Names, [Parameter(Mandatory)][string]$Mode)
    @{ Kind = 'Service'; Names = $Names; Mode = $Mode; Path = ($Names -join ', '); Name = $Mode }
}

function Invoke-RegOps {
    param(
        [Parameter(Mandatory)][object[]]$Ops
    )
    $failed = 0
    foreach ($op in $Ops) {
        try {
            switch ($op.Kind) {
                'Set' {
                    if (-not (Test-Path -LiteralPath $op.Path)) {
                        $null = New-Item -Path $op.Path -Force -ErrorAction Stop
                    }
                    Set-ItemProperty -LiteralPath $op.Path -Name $op.Name -Value $op.Value -Type $op.Type -ErrorAction Stop
                }
                'RemoveValue' {
                    if (Test-Path -LiteralPath $op.Path) {
                        Remove-ItemProperty -LiteralPath $op.Path -Name $op.Name -Force -ErrorAction SilentlyContinue
                    }
                }
                'RemoveKey' {
                    if (Test-Path -LiteralPath $op.Path) {
                        Remove-Item -LiteralPath $op.Path -Recurse -Force -ErrorAction Stop
                    }
                }
                'Service' {
                    Set-ServiceStartupLog -Names $op.Names -StartMode $op.Mode
                }
            }
        }
        catch {
            $failed++
            Write-ErrorLine "$($op.Path) $($op.Name): $($_.Exception.Message)"
        }
    }
    return ($failed -eq 0)
}

function Invoke-Tweak {
    param(
        [Parameter(Mandatory)][hashtable]$Tweak,
        [Parameter(Mandatory)][ValidateSet('Apply', 'Revert')][string]$Direction
    )
    $custom = $Tweak["${Direction}Script"]
    if ($custom) {
        & $custom
        return
    }
    $null = Invoke-RegOps -Ops $Tweak["${Direction}Ops"]
    Complete-Operation
}

function Invoke-TweakMenu {
    param([Parameter(Mandatory)][hashtable]$Tweak)
    Show-BinaryChoice `
        -Option1Label  $Tweak.ApplyLabel  -Option1Action { Invoke-Tweak -Tweak $Tweak -Direction Apply } `
        -Option2Label $Tweak.RevertLabel -Option2Action { Invoke-Tweak -Tweak $Tweak -Direction Revert }
}

function New-TweakMenuItem {
    param([Parameter(Mandatory)][hashtable]$Tweak)
    New-MenuItem -Label $Tweak.Label -Action { param($t) Invoke-TweakMenu -Tweak $t } -Argument $Tweak
}

function Invoke-RegFiles {
    param(
        [Parameter(Mandatory)][string]$LogName,
        [Parameter(Mandatory)][string[]]$RelativePaths,
        [Parameter(Mandatory)][string]$Message
    )
    $log = New-LogSession -Category 'Customization' -Name $LogName
    if (-not $log) { return }
    Write-Host
    Write-Host $Message
    foreach ($relative in $RelativePaths) {
        $null = Import-RegFile -Path (Join-Path $script:Root $relative) -LogFile $log
    }
    Complete-Operation -LogFile $log
}

function Get-PowerSettingsFolder {
    Join-Path ([Environment]::GetFolderPath('Desktop')) 'Powerful Settings.{ED7BA470-8E54-465E-825C-99712043E01C}'
}

function Add-PowerSettingsFolder {
    $folder = Get-PowerSettingsFolder
    if (-not (Test-Path -LiteralPath $folder)) {
        try { $null = New-Item -ItemType Directory -Path $folder -ErrorAction Stop }
        catch {
            Write-Host
            Write-ErrorLine "Failed to create: $folder"
            Wait-Key
            return
        }
    }
    Complete-Operation
}

function Remove-PowerSettingsFolder {
    $folder = Get-PowerSettingsFolder
    if (Test-Path -LiteralPath $folder) {
        Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue
    }
    Complete-Operation
}

function Restart-ExplorerShell {
    Write-Host
    Write-Host 'Restarting File Explorer'
    Stop-Explorer
    Start-Explorer
    Complete-Operation
}

$script:RegExplorer  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer'
$script:RegAdvanced  = "$script:RegExplorer\Advanced"
$script:RegPersonalize = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$script:RegFolder3D  = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag'
$script:RegFolder3D32 = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag'
$script:RegDefaultKeyboard = 'Registry::HKEY_USERS\.DEFAULT\Control Panel\Keyboard'
$script:RegShellIcons = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
$script:RegPolicyExplorer = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer'
$script:RegPushNotifications = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications'
$script:RegTimeZone = 'HKLM:\SYSTEM\CurrentControlSet\Control\TimeZoneInformation'
$script:RegClasses  = 'HKCU:\Software\Classes'

$script:Tweaks = @{
    Extensions = @{
        Label = 'File Extensions'; ApplyLabel = 'Show file extensions'; RevertLabel = 'Hide file extensions'
        ApplyOps  = @(New-RegSetOp $script:RegAdvanced 'HideFileExt' 0 'DWord')
        RevertOps = @(New-RegSetOp $script:RegAdvanced 'HideFileExt' 1 'DWord')
    }
    Hidden = @{
        Label = 'Hidden Files'; ApplyLabel = 'Show hidden files'; RevertLabel = 'Hide hidden files'
        ApplyOps  = @(
            New-RegSetOp $script:RegAdvanced 'Hidden' 1 'DWord'
            New-RegSetOp $script:RegAdvanced 'ShowSuperHidden' 1 'DWord'
        )
        RevertOps = @(
            New-RegSetOp $script:RegAdvanced 'Hidden' 2 'DWord'
            New-RegSetOp $script:RegAdvanced 'ShowSuperHidden' 0 'DWord'
        )
    }
    Recent = @{
        Label = 'Recent Files'; ApplyLabel = 'Hide recent files'; RevertLabel = 'Show recent files'
        ApplyOps  = @(
            New-RegSetOp $script:RegExplorer 'ShowRecent' 0 'DWord'
            New-RegSetOp $script:RegExplorer 'ShowFrequent' 0 'DWord'
            New-RegSetOp $script:RegAdvanced 'LaunchTo' 1 'DWord'
        )
        RevertOps = @(
            New-RegSetOp $script:RegExplorer 'ShowRecent' 1 'DWord'
            New-RegSetOp $script:RegExplorer 'ShowFrequent' 1 'DWord'
            New-RegSetOp $script:RegAdvanced 'LaunchTo' 2 'DWord'
        )
    }
    LaunchLocation = @{
        Label = 'Launch Location'; ApplyLabel = 'Open File Explorer on: This PC'; RevertLabel = 'Open File Explorer on: Quick Access'
        ApplyOps  = @(New-RegSetOp $script:RegAdvanced 'LaunchTo' 1 'DWord')
        RevertOps = @(New-RegSetOp $script:RegAdvanced 'LaunchTo' 2 'DWord')
    }
    Objects3D = @{
        Label = '3D Objects'; ApplyLabel = 'Hide 3D Objects folder'; RevertLabel = 'Show 3D Objects folder'
        ApplyOps  = @(
            New-RegSetOp $script:RegFolder3D   'ThisPCPolicy' 'Hide'
            New-RegSetOp $script:RegFolder3D32 'ThisPCPolicy' 'Hide'
        )
        RevertOps = @(
            New-RegSetOp $script:RegFolder3D   'ThisPCPolicy' 'Show'
            New-RegSetOp $script:RegFolder3D32 'ThisPCPolicy' 'Show'
        )
    }
    Theme = @{
        Label = 'Theme'; ApplyLabel = 'Enable dark mode'; RevertLabel = 'Enable light mode'
        ApplyOps  = @(
            New-RegSetOp $script:RegPersonalize 'AppsUseLightTheme' 0 'DWord'
            New-RegSetOp $script:RegPersonalize 'SystemUsesLightTheme' 0 'DWord'
        )
        RevertOps = @(
            New-RegSetOp $script:RegPersonalize 'AppsUseLightTheme' 1 'DWord'
            New-RegSetOp $script:RegPersonalize 'SystemUsesLightTheme' 1 'DWord'
        )
    }
    Notification = @{
        Label = 'Notification'; ApplyLabel = 'Disable notification center'; RevertLabel = 'Enable notification center'
        ApplyOps  = @(
            New-ServiceOp 'WpnService', 'WpnUserService' 'disabled'
            New-RegSetOp $script:RegPolicyExplorer 'DisableNotificationCenter' 1 'DWord'
            New-RegSetOp $script:RegPushNotifications 'ToastEnabled' 0 'DWord'
        )
        RevertOps = @(
            New-ServiceOp 'WpnService', 'WpnUserService' 'auto'
            New-RegRemoveValueOp $script:RegPolicyExplorer 'DisableNotificationCenter'
            New-RegSetOp $script:RegPushNotifications 'ToastEnabled' 1 'DWord'
        )
    }
    ShortcutArrow = @{
        Label = 'Shortcut Arrow'; ApplyLabel = 'Hide shortcut arrow'; RevertLabel = 'Show shortcut arrow'
        ApplyOps  = @(
            New-RegSetOp $script:RegShellIcons '29' '%SystemRoot%\System32\imageres.dll,197' 'ExpandString'
            New-RegSetOp $script:RegExplorer 'link' ([byte[]](0, 0, 0, 0)) 'Binary'
        )
        RevertOps = @(
            New-RegRemoveValueOp $script:RegShellIcons '29'
            New-RegRemoveValueOp $script:RegExplorer 'link'
        )
    }
    NumLock = @{
        Label = 'Num Lock'; ApplyLabel = 'Disable Num Lock at sign-in'; RevertLabel = 'Enable Num Lock at sign-in'
        ApplyOps  = @(
            New-RegSetOp 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators' '0'
            New-RegSetOp $script:RegDefaultKeyboard 'InitialKeyboardIndicators' '2147483648'
        )
        RevertOps = @(
            New-RegSetOp 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators' '2'
            New-RegSetOp $script:RegDefaultKeyboard 'InitialKeyboardIndicators' '2147483650'
        )
    }
    UtcTime = @{
        Label = 'UTC Time'; ApplyLabel = 'Set hardware clock to UTC'; RevertLabel = 'Set hardware clock to local time'
        ApplyOps  = @(New-RegSetOp $script:RegTimeZone 'RealTimeIsUniversal' 1 'DWord')
        RevertOps = @(New-RegRemoveValueOp $script:RegTimeZone 'RealTimeIsUniversal')
    }
    PowerSettings = @{
        Label = 'Power Settings'
        ApplyLabel = "Add 'Powerful Settings' folder to the Desktop"
        RevertLabel = "Remove 'Powerful Settings' folder from the Desktop"
        ApplyScript  = { Add-PowerSettingsFolder }
        RevertScript = { Remove-PowerSettingsFolder }
    }
    Bloat = @{
        Label = 'Bloat Options'; ApplyLabel = 'Disable unnecessary Windows features'; RevertLabel = 'Restore default Windows features'
        ApplyScript = {
            Invoke-RegFiles -LogName 'DisableBloat' -Message 'Importing registry settings' `
                -RelativePaths 'Files\Customization\DisableTrash.reg', 'Files\Security\DisableTelemetry.reg'
        }
        RevertScript = {
            Invoke-RegFiles -LogName 'RestoreBloat' -Message 'Importing registry settings' `
                -RelativePaths 'Files\Customization\DefaultTrash.reg', 'Files\Security\DefaultTelemetry.reg'
        }
    }
    PhotoViewer = @{
        Label = 'Classic Photo Viewer'; ApplyLabel = 'Enable classic Windows Photo Viewer'; RevertLabel = 'Disable classic Windows Photo Viewer'
        ApplyScript = {
            Invoke-RegFiles -LogName 'EnableClassicPhotoViewer' -Message 'Importing registry settings' `
                -RelativePaths 'Files\Customization\RestoreClassicPhotoViewer.reg'
        }
        RevertScript = {
            Invoke-RegFiles -LogName 'DisableClassicPhotoViewer' -Message 'Importing registry settings' `
                -RelativePaths 'Files\Customization\RemoveClassicPhotoViewer.reg'
        }
    }
    CmdContext = @{
        Label = 'Command Prompt'; ApplyLabel = "Add 'Open CMD Here' to the context menu"; RevertLabel = "Remove 'Open CMD Here' from the context menu"
        ApplyOps = @(
            foreach ($base in 'Directory\shell', 'Directory\Background\shell') {
                New-RegSetOp "$script:RegClasses\$base\OpenCmdHere" '(default)' 'Open CMD Here'
                New-RegSetOp "$script:RegClasses\$base\OpenCmdHere" 'Icon' 'cmd.exe'
                New-RegSetOp "$script:RegClasses\$base\OpenCmdHere\command" '(default)' 'cmd.exe /k pushd "%V"'
            }
        )
        RevertOps = @(
            New-RegRemoveKeyOp "$script:RegClasses\Directory\shell\OpenCmdHere"
            New-RegRemoveKeyOp "$script:RegClasses\Directory\Background\shell\OpenCmdHere"
        )
    }
    CmdAdminContext = @{
        Label = 'Command Prompt As Admin'
        ApplyLabel = "Add 'Open CMD Here (Admin)' to the context menu"
        RevertLabel = "Remove 'Open CMD Here (Admin)' from the context menu"
        ApplyOps = @(
            foreach ($base in 'Directory\shell', 'Directory\Background\shell') {
                New-RegSetOp "$script:RegClasses\$base\runas" '(default)' 'Open CMD Here (Admin)'
                New-RegSetOp "$script:RegClasses\$base\runas" 'Icon' 'cmd.exe,0'
                New-RegSetOp "$script:RegClasses\$base\runas" 'HasLUAShield' ''
                New-RegSetOp "$script:RegClasses\$base\runas\command" '(default)' 'cmd.exe /s /k pushd "%V"'
            }
        )
        RevertOps = @(
            New-RegRemoveKeyOp "$script:RegClasses\Directory\shell\runas"
            New-RegRemoveKeyOp "$script:RegClasses\Directory\Background\shell\runas"
            New-RegRemoveKeyOp "$script:RegClasses\Directory\shell\OpenCmdHereAdmin"
            New-RegRemoveKeyOp "$script:RegClasses\Directory\Background\shell\OpenCmdHereAdmin"
        )
    }
    RestartExplorerContext = @{
        Label = 'Restart Explorer'; ApplyLabel = "Add 'Restart Explorer' to the context menu"; RevertLabel = "Remove 'Restart Explorer' from the context menu"
        ApplyOps = @(
            New-RegSetOp "$script:RegClasses\DesktopBackground\Shell\RestartExplorer" '(default)' 'Restart Explorer'
            New-RegSetOp "$script:RegClasses\DesktopBackground\Shell\RestartExplorer" 'Icon' 'explorer.exe,0'
            New-RegSetOp "$script:RegClasses\DesktopBackground\Shell\RestartExplorer\command" '(default)' 'cmd.exe /c taskkill /F /IM explorer.exe >nul 2>&1 & start explorer.exe'
        )
        RevertOps = @(New-RegRemoveKeyOp "$script:RegClasses\DesktopBackground\Shell\RestartExplorer")
    }
    KillFrozenContext = @{
        Label = 'Kill Frozen'; ApplyLabel = "Add 'Kill frozen process' to the context menu"; RevertLabel = "Remove 'Kill frozen process' from the context menu"
        ApplyOps = @(
            New-RegSetOp "$script:RegClasses\DesktopBackground\Shell\KillNotResponding" 'MUIVerb' 'Kill frozen process'
            New-RegSetOp "$script:RegClasses\DesktopBackground\Shell\KillNotResponding" 'Icon' 'taskmgr.exe,0'
            New-RegSetOp "$script:RegClasses\DesktopBackground\Shell\KillNotResponding\Command" '(default)' 'cmd.exe /C taskkill.exe /F /FI "status eq NOT RESPONDING"'
        )
        RevertOps = @(New-RegRemoveKeyOp "$script:RegClasses\DesktopBackground\Shell\KillNotResponding")
    }
}

function Invoke-FileExplorerMenu {
    $t = $script:Tweaks
    $items = @(
        New-TweakMenuItem $t.Extensions
        New-TweakMenuItem $t.Hidden
        New-TweakMenuItem $t.Recent
        New-TweakMenuItem $t.LaunchLocation
        New-TweakMenuItem $t.Objects3D
        New-MenuItem 'Refresh Explorer' { Restart-ExplorerShell }
    )
    Invoke-Menu -Title 'File Explorer' -Items $items
}

function Invoke-ContextMenuMenu {
    $t = $script:Tweaks
    $items = @(
        New-TweakMenuItem $t.CmdContext
        New-TweakMenuItem $t.CmdAdminContext
        New-TweakMenuItem $t.RestartExplorerContext
        New-TweakMenuItem $t.KillFrozenContext
    )
    Invoke-Menu -Title 'Context Menu' -Items $items
}

function Invoke-CustomizationMenu {
    $t = $script:Tweaks
    $items = @(
        New-MenuItem 'File Explorer' { Invoke-FileExplorerMenu }
        New-TweakMenuItem $t.Theme
        New-TweakMenuItem $t.Notification
        New-TweakMenuItem $t.ShortcutArrow
        New-TweakMenuItem $t.NumLock
        New-TweakMenuItem $t.UtcTime
        New-TweakMenuItem $t.PowerSettings
        New-TweakMenuItem $t.Bloat
        New-TweakMenuItem $t.PhotoViewer
        New-MenuItem 'Context Menu' { Invoke-ContextMenuMenu }
    )
    Invoke-Menu -Title 'Customization' -Items $items
}

# System
function Initialize-DataRoot {
    try {
        $null = New-Item -ItemType Directory -Path $script:DataRoot -Force -ErrorAction Stop
        $acl = Get-Acl -LiteralPath $script:DataRoot
        $acl.SetAccessRuleProtection($true, $false)
        foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') {
            $identity = New-Object System.Security.Principal.SecurityIdentifier($sid)
            $rule = New-Object System.Security.AccessControl.FileSystemAccessRule(
                $identity, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')
            $acl.AddAccessRule($rule)
        }
        Set-Acl -LiteralPath $script:DataRoot -AclObject $acl -ErrorAction Stop
    }
    catch {
        Write-Host "[WARNING] Could not restrict access to $($script:DataRoot): $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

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

function Backup-FullRegistry {
    Clear-Host
    $target = New-TargetFolder -Category 'System' -Name 'FullRegistryBackup'
    if (-not $target) { return }
    $log = New-LogSession -Category 'System' -Name 'FullRegistryBackup'
    if (-not $log) { return }
    $hives = @(
        @{ Key = 'HKLM\SYSTEM';            File = 'SYSTEM' }
        @{ Key = 'HKLM\SOFTWARE';          File = 'SOFTWARE' }
        @{ Key = 'HKLM\SAM';               File = 'SAM' }
        @{ Key = 'HKLM\SECURITY';          File = 'SECURITY' }
        @{ Key = 'HKU\.DEFAULT';           File = 'DEFAULT' }
        @{ Key = 'HKCU';                   File = 'NTUSER' }
        @{ Key = 'HKCU\Software\Classes';  File = 'UsrClass' }
    )
    Write-Host 'Creating full registry backup'
    $succeeded = 0
    foreach ($hive in $hives) {
        Write-Host " Exporting: $($hive.Key)"
        $r = Invoke-NativeLogged -FilePath 'reg.exe' -LogFile $log `
            -Arguments @('save', $hive.Key, (Join-Path $target "$($hive.File).hive"), '/y')
        if ($r.ExitCode -eq 0) { $succeeded++ }
    }
    if (Get-ChildItem -LiteralPath $target -Filter '*.hive' -ErrorAction SilentlyContinue) {
        Write-Host
        Write-Host "Backup process finished. Total success: $succeeded/$($hives.Count)"
        if (Read-YesNo 'Compress folder?') {
            Invoke-ScriptFile -RelativePath 'System\CompressHiveFiles.ps1' -Arguments @($target, $log)
        }
        else {
            Write-Host
            Write-Host "Backup saved in: $target"
        }
    }
    else {
        Write-Host 'No hive files were created. Backup failed'
    }
    Complete-Operation -LogFile $log
}

function Invoke-MasActivation {
    Clear-Host
    Write-Host 'Launching Microsoft Activation Script (MAS) to activate Windows and Office'
    Write-Host 'The script will open in a new window. Follow the on-screen instructions'
    & powershell -NoProfile -ExecutionPolicy Bypass -Command 'irm https://get.activated.win | iex'
    Wait-Key
}

function Invoke-SystemMenu {
    $items = @(
        New-MenuItem 'Restore Point'     { Invoke-RestorePoint }
        New-MenuItem 'Registry Backup'   { Backup-FullRegistry }
        New-MenuItem 'Activation Status' {
            Clear-Host
            Invoke-ScriptFile -RelativePath 'System\ActivationStatus.ps1'
            Complete-Operation
        }
        New-MenuItem 'Run Activation (MAS)' { Invoke-MasActivation }
        New-MenuItem 'System Info'       { Invoke-InfoScript -Category 'System' -Name 'SystemInfo' }
    )
    Invoke-Menu -Title 'System' -Items $items
}

# Tools
function Confirm-DataRoot {
    if (-not (Test-Path -LiteralPath $script:DataRoot)) { Initialize-DataRoot }
}

function Invoke-ConsoleTool {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$ArgumentString
    )
    $line = $ArgumentString
    if (-not $line) {
        $line = (@($Arguments) | ForEach-Object {
                if ($_ -eq '' -or $_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
            }) -join ' '
    }
    $startArgs = @{ FilePath = $FilePath; NoNewWindow = $true; Wait = $true; PassThru = $true }
    if ($line) { $startArgs.ArgumentList = $line }
    $proc = Start-Process @startArgs
    return $proc.ExitCode
}

function Invoke-SfcScan {
    Clear-Host
    Write-Host 'Running SFC scan'
    $null = Invoke-ConsoleTool -FilePath 'sfc.exe' -Arguments @('/scannow')
    Complete-Operation
}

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

function Invoke-DismMenu {
    $items = @(
        New-MenuItem 'Fast Check' {
            Clear-Host
            Write-Host 'Performing quick health check of the Windows image'
            Invoke-DismHealth -Mode CheckHealth
            Complete-Operation
        }
        New-MenuItem 'Deep Check' {
            Clear-Host
            Write-Host 'Performing deep scan of the Windows image'
            Invoke-DismHealth -Mode ScanHealth
            Complete-Operation
        }
        New-MenuItem 'Fix Corruption'      { Invoke-DismRestoreMenu }
        New-MenuItem 'Component Cleanup'   { Invoke-DismComponentCleanup }
    )
    Invoke-Menu -Title 'DISM Tools' -Items $items
}

$script:ChkdskModes = @(
    @{ Label = 'Read-only check (no changes, may show false errors on a mounted volume)'; Args = @();                            NtfsOnly = $false }
    @{ Label = 'Online scan  /scan   (NTFS only, accurate, no dismount)  RECOMMENDED';     Args = @('/scan');                    NtfsOnly = $true }
    @{ Label = 'Check and repair errors  /f';                                              Args = @('/f');                       NtfsOnly = $false }
    @{ Label = 'Deep scan  /r   (repair + surface scan for bad sectors, slow)';            Args = @('/r');                       NtfsOnly = $false }
    @{ Label = 'Online scan + spot fix  /scan /spotfix   (NTFS only, quick targeted repair)'; Args = @('/scan', '/spotfix');       NtfsOnly = $true }
    @{ Label = 'Fast online scan  /scan /perf   (NTFS only, uses more resources)';         Args = @('/scan', '/perf');           NtfsOnly = $true }
    @{ Label = 'Force dismount and repair  /x   (use when volume is busy)';                Args = @('/x');                       NtfsOnly = $false }
    @{ Label = 'Scan + queue offline fixes  /scan /forceofflinefix   (NTFS only)';         Args = @('/scan', '/forceofflinefix'); NtfsOnly = $true }
)

function Get-DiskVolumeLines {
    param([Parameter(Mandatory)][ValidateSet('-Drive', '-Pick', '-All')][string]$Mode)
    $path = Join-Path $script:Root 'Files\Tools\DiskVolumes.ps1'
    if (-not (Test-Path -LiteralPath $path)) {
        Write-ErrorLine "File not found: $path"
        return @()
    }
    $exe  = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $flags = @('-NoProfile', '-ExecutionPolicy', 'Bypass')
    if ($Mode -eq '-All') { $flags = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass') }
    $lines = & $exe @flags -File $path $Mode
    @($lines | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
}

function Split-VolumeLine {
    param([Parameter(Mandatory)][string]$Line)
    $parts = $Line -split '\|', 2
    @{ Target = $parts[0].Trim(); FileSystem = $(if ($parts.Count -gt 1) { $parts[1].Trim() } else { '' }) }
}

function Select-DiskVolume {
    param([Parameter(Mandatory)][ValidateSet('Drive', 'Pick')][string]$Mode)
    while ($true) {
        Clear-Host
        if ($Mode -eq 'Pick') { Write-Host 'Listing all detected volumes, including hidden / unlettered partitions' }
        $selection = $null
        foreach ($line in Get-DiskVolumeLines -Mode "-$Mode") { $selection = Split-VolumeLine -Line $line }
        if ($selection -and $selection.Target -eq '0') { return $null }
        if ($selection -and $selection.Target) { return $selection }
        Write-Host
        Write-Host $(if ($Mode -eq 'Drive') { 'Invalid drive letter' } else { 'No valid selection' })
        Wait-Key
    }
}

function Select-ChkdskMode {
    param([Parameter(Mandatory)][hashtable]$Selection)
    while ($true) {
        Clear-Host
        if ($Selection.Target -eq 'ALL') { Write-Host 'Target: ALL volumes' }
        else { Write-Host "Target: $($Selection.Target)     File system: $($Selection.FileSystem)" }
        Write-Host
        for ($i = 0; $i -lt $script:ChkdskModes.Count; $i++) {
            Write-Host (' [{0}] {1}' -f ($i + 1), $script:ChkdskModes[$i].Label)
        }
        Write-Host ' [0] Back'
        Write-Host
        $choice = (Read-Host 'Select an option').Trim()
        if ($choice -eq '0') { return $null }
        if ($choice -match '^\d{1,2}$' -and [int]$choice -ge 1 -and [int]$choice -le $script:ChkdskModes.Count) {
            return $script:ChkdskModes[[int]$choice - 1]
        }
        Write-Host
        Write-ErrorLine "Invalid selection. Please choose a valid option between (0-$($script:ChkdskModes.Count))"
        Wait-Key
    }
}

function Invoke-ChkdskVolume {
    param(
        [Parameter(Mandatory)][string]$Target,
        [string]$FileSystem,
        [Parameter(Mandatory)][hashtable]$Mode,
        [switch]$Quiet
    )
    $chkArgs = @($Mode.Args)
    if ($Mode.NtfsOnly -and $FileSystem -ne 'NTFS') {
        if (-not $Quiet) { Write-Host "$($chkArgs -join ' ') supports NTFS only - falling back to read-only check" }
        $chkArgs = @()
    }
    Write-Host
    Write-Host ("chkdsk $Target $($chkArgs -join ' ')").TrimEnd()
    $code = Invoke-ConsoleTool -FilePath 'chkdsk.exe' -Arguments (@($Target) + $chkArgs)
    switch ($code) {
        0 { Write-Host 'Result: no errors found' }
        1 { Write-Host 'Result: errors were found and fixed' }
        2 { Write-Host 'Result: cleanup performed, or errors exist and /f was not used' }
        3 { Write-Host 'Result: could not check the disk, or errors could not be fixed' }
    }
    return $code
}

function Invoke-ChkdskFlow {
    param([Parameter(Mandatory)][ValidateSet('Drive', 'Pick', 'All')][string]$Source)
    if ($Source -eq 'All') {
        $selection = @{ Target = 'ALL'; FileSystem = '' }
    }
    else {
        $selection = Select-DiskVolume -Mode $Source
        if (-not $selection) { return }
    }
    $mode = Select-ChkdskMode -Selection $selection
    if (-not $mode) { return }
    if ($selection.Target -eq 'ALL') {
        foreach ($line in Get-DiskVolumeLines -Mode '-All') {
            $volume = Split-VolumeLine -Line $line
            if ($volume.FileSystem -eq 'RAW') {
                Write-Host
                Write-Host "Skipping $($volume.Target) - no recognizable file system"
                continue
            }
            $null = Invoke-ChkdskVolume -Target $volume.Target -FileSystem $volume.FileSystem -Mode $mode -Quiet
        }
    }
    else {
        $null = Invoke-ChkdskVolume -Target $selection.Target -FileSystem $selection.FileSystem -Mode $mode
    }
    Complete-Operation
}

function Invoke-DiskDiagnosticsMenu {
    $items = @(
        New-MenuItem 'Scan a drive letter'   { Invoke-ChkdskFlow -Source Drive }
        New-MenuItem 'Scan a hidden volume'  { Invoke-ChkdskFlow -Source Pick }
        New-MenuItem 'Full Disk Scan'        { Invoke-ChkdskFlow -Source All }
        New-MenuItem 'SMART Report' {
            Clear-Host
            Invoke-ScriptFile -RelativePath 'Tools\DiskSmart.ps1'
            Complete-Operation
        }
    )
    Invoke-Menu -Title 'Disk Diagnostics' -Items $items
}

function Invoke-ToolsMenu {
    $items = @(
        New-MenuItem 'SFC Scan'          { Invoke-SfcScan }
        New-MenuItem 'DISM Tools'        { Invoke-DismMenu }
        New-MenuItem 'Defragment Drive'  { Start-Process -FilePath 'dfrgui.exe' }
        New-MenuItem 'Check Disk'        { Invoke-DiskDiagnosticsMenu }
        New-MenuItem 'Memory Diagnostic' { Start-Process -FilePath 'mdsched.exe' }
        New-MenuItem 'Disk Cleanup' {
            Start-Process -FilePath 'cleanmgr.exe' -ArgumentList '/d', $env:SystemDrive, '/VERYLOWDISK'
        }
    )
    Invoke-Menu -Title 'Tools' -Items $items
}

# Other
function Invoke-ChrisTitusTool {
    Clear-Host
    Write-Host 'Running Chris Titus tool'
    $exe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $null = Invoke-ConsoleTool -FilePath $exe -Arguments @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', 'iwr -useb https://christitus.com/win | iex')
    Complete-Operation
}

function Invoke-OtherMenu {
    $items = @(
        New-MenuItem 'Run Chris Titus Tool' { Invoke-ChrisTitusTool }
        New-MenuItem 'Delete Script Data' {
            Clear-Host
            Invoke-ScriptFile -RelativePath 'Other\DeleteScriptData.ps1' -Arguments @($script:DataRoot)
            Complete-Operation
        }
    )
    Invoke-Menu -Title 'Other' -Items $items
}

# Main menu
function Show-Banner {
    param([int]$Margin = 23)
    Write-Host
    Write-Host (' ' * ($Margin + 35) + '\\!//')
    Write-Host (' ' * ($Margin + 35) + '(o o)')
}

function Show-MainMenu {
    param(
        [string[]]$Labels,
        [string]$BackLabel = 'Exit',
        [int]$Margin = 23
    )

    $frameWidth  = 75
    $columnWidth = 55
    $wings       = 'oOOo-(_)-oOOo'
    $side        = '-' * (($frameWidth - $wings.Length) / 2)
    $framePad    = ' ' * $Margin
    $itemPad     = ' ' * ($Margin + 4)

    Show-Banner -Margin $Margin
    Write-Host ($framePad + $side + $wings + $side)
    Write-Host

    for ($i = 0; $i -lt $Labels.Count; $i += 2) {
        $left  = '[{0}] {1}' -f ($i + 1), $Labels[$i]
        $right = ''
        if ($i + 1 -lt $Labels.Count) {
            $right = '[{0}] {1}' -f ($i + 2), $Labels[$i + 1]
        }
        Write-Host ($itemPad + $left.PadRight($columnWidth) + $right)
        Write-Host
    }

    Write-Host "$(' ' * ($Margin + 34))[0] $BackLabel"
    Write-Host
    Write-Host ($framePad + '-' * $frameWidth)
    Write-Host
}

function Start-WinTweaks {
    $items = [ordered]@{
        'Performance'   = { Invoke-PerformanceMenu }
        'Security'      = { Invoke-SecurityMenu }
        'Network'       = { Invoke-NetworkMenu }
        'Packages'      = { Invoke-PackagesMenu }
        'Customization' = { Invoke-CustomizationMenu }
        'System'        = { Invoke-SystemMenu }
        'Tools'         = { Invoke-ToolsMenu }
        'Other'         = { Invoke-OtherMenu }
    }
    $labels = @($items.Keys)

    Initialize-DataRoot
    Push-Location -LiteralPath $script:Root
    try {
        while ($true) {
            Clear-Host
            Show-MainMenu -Labels $labels -BackLabel 'Exit'

            $choice = "$(Read-Host 'Select an option')".Trim()
            $number = 0

            if (-not [int]::TryParse($choice, [ref]$number) -or
                $number -lt 0 -or $number -gt $labels.Count) {
                Write-Host 'Invalid option.' -ForegroundColor Yellow
                Start-Sleep -Seconds 1
                continue
            }

            if ($number -eq 0) { break }

            try {
                & $items[$labels[$number - 1]]
            }
            catch {
                Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
                Read-Host 'Press Enter to continue' | Out-Null
            }
        }
    }
    finally {
        Pop-Location
    }
}

if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    Write-Host '[ERROR] Run this script from a 64-bit PowerShell window' -ForegroundColor Red
    exit 1
}

Start-WinTweaks
