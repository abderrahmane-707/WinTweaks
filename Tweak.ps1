#Requires -Version 5.1
#Requires -RunAsAdministrator

# Load shared helpers, tweak definitions, and DNS provider definitions
. (Join-Path $PSScriptRoot 'Files\Common\Init.ps1')
. (Join-Path $PSScriptRoot 'Files\Customization\Tweaks.ps1')
. (Join-Path $PSScriptRoot 'Files\Network\DnsProviders.ps1')

$Host.UI.RawUI.WindowTitle = 'WinTweaks'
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
function Invoke-ServicesMenu {
    $items = @(
        New-MenuItem 'Services Tweaks' {
            Invoke-ScriptFile -RelativePath 'Performance\ServiceProfile.ps1' -Arguments @(
                '-FileName', 'ServicesTweaks.txt',
                '-Message', 'Tweaking Windows services',
                '-LogName', 'ServicesTweaks'
            )
        }
        New-MenuItem 'Services Tweaks (Safe)' {
            Invoke-ScriptFile -RelativePath 'Performance\ServiceProfile.ps1' -Arguments @(
                '-FileName', 'SafeServicesTweaks.txt',
                '-Message', 'Tweaking Windows services in safe mode',
                '-LogName', 'SafeServicesTweaks'
            )
        }
        New-MenuItem 'Default Services' {
            Invoke-ScriptFile -RelativePath 'Performance\ServiceProfile.ps1' -Arguments @(
                '-FileName', 'DefaultServices.txt',
                '-Message', 'Restoring Windows services to default startup',
                '-LogName', 'DefaultServices'
            )
        }
        New-MenuItem 'Export Services' {
            Invoke-ScriptFile -RelativePath 'Performance\ServiceProfile.ps1' -Arguments @('-Export')
        }
    )
    Invoke-Menu -Title 'Services' -Items $items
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
                -Option1Action {
                    Invoke-ScriptFile -RelativePath 'Performance\AddUltimatePerformance.ps1'
                    Complete-Operation
                } `
                -Option2Label 'Remove Ultimate Performance plan' `
                -Option2Action {
                    Invoke-ScriptFile -RelativePath 'Performance\RemoveUltimatePerformance.ps1' -AllowedExitCodes 0, 1
                    Complete-Operation
                }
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
            Invoke-ScriptFile -RelativePath 'Performance\ActivePlan.ps1'
            Complete-Operation
        }
    )
    Invoke-Menu -Title 'Power Plan' -Items $items
}
function Invoke-HardwareInfoMenu {
    $items = @(
        New-MenuItem 'CPU'         { Invoke-InfoScript -Category 'Performance' -Name 'CPUInfo' }
        New-MenuItem 'GPU'         { Invoke-InfoScript -Category 'Performance' -Name 'GPUInfo' }
        New-MenuItem 'Hard Disk'   { Invoke-InfoScript -Category 'Performance' -Name 'HardDiskInfo' }
        New-MenuItem 'RAM'         { Invoke-InfoScript -Category 'Performance' -Name 'MemoryInfo' }
        New-MenuItem 'Motherboard' { Invoke-InfoScript -Category 'Performance' -Name 'MotherboardInfo' }
        New-MenuItem 'Battery'     { Invoke-ScriptFile -RelativePath 'Performance\BatteryReport.ps1' }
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
                -Option1Action { Invoke-ScriptFile -RelativePath 'Performance\ScheduledTasks.ps1' -Arguments @('-Action', 'Disable') } `
                -Option2Label 'Enable previously disabled scheduled tasks' `
                -Option2Action { Invoke-ScriptFile -RelativePath 'Performance\ScheduledTasks.ps1' -Arguments @('-Action', 'Enable') }
        }
        New-MenuItem 'Boot Up' {
            Show-BinaryChoice `
                -Option1Label  'Apply boot-up tweaks' `
                -Option1Action {
                Invoke-RegProfile -Category 'Performance' -LogName 'BootTweaks' `
                    -RelativePath 'Files\Performance\BootUp\BootTweaks.reg' `
                    -Message 'Importing boot-up tweaks registry settings'
            } `
                -Option2Label 'Restore default boot-up settings' `
                -Option2Action {
                Invoke-RegProfile -Category 'Performance' -LogName 'DefaultBootSettings' `
                    -RelativePath 'Files\Performance\BootUp\DefaultBootSettings.reg' `
                    -Message 'Importing default boot-up registry settings'
            }
        }
        New-MenuItem 'Clean Up'      { Invoke-ScriptFile -RelativePath 'Performance\CleanUp.ps1' }
        New-MenuItem 'Power Plan'    { Invoke-PowerPlanMenu }
        New-MenuItem 'Hardware Info' { Invoke-HardwareInfoMenu }
    )
    Invoke-Menu -Title 'Performance' -Items $items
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
function Invoke-WindowsUpdatesMenu {
    $items = @(
        New-MenuItem 'Disable Updates' {
            Invoke-ScriptFile -RelativePath 'Security\WindowsUpdates.ps1' -Arguments @('-Action', 'Disable')
        }
        New-MenuItem 'Enable Updates' {
            Invoke-ScriptFile -RelativePath 'Security\WindowsUpdates.ps1' -Arguments @('-Action', 'Enable')
        }
        New-MenuItem 'Reset / Repair Updates' {
            Invoke-ScriptFile -RelativePath 'Security\WindowsUpdates.ps1' -Arguments @('-Action', 'Reset')
        }
    )
    Invoke-Menu -Title 'Windows Updates' -Items $items
}
# Privacy and Security menu
function Invoke-SecurityMenu {
    $items = @(
        New-MenuItem 'Windows Telemetry' {
            Show-BinaryChoice `
                -Option1Label  'Disable Windows telemetry' `
                -Option1Action { Invoke-ScriptFile -RelativePath 'Security\Telemetry.ps1' -Arguments @('-Action', 'Disable') } `
                -Option2Label 'Restore default Windows telemetry' `
                -Option2Action { Invoke-ScriptFile -RelativePath 'Security\Telemetry.ps1' -Arguments @('-Action', 'Restore') }
        }
        New-MenuItem 'Privacy Cleanup'   { Invoke-ScriptFile -RelativePath 'Security\PrivacyCleanup.ps1' }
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
                -Option1Action { Invoke-ScriptFile -RelativePath 'Security\GroupPolicy.ps1' -Arguments @('-Action', 'Remove') } `
                -Option2Label 'Restore all policy settings (from backup files)' `
                -Option2Action { Invoke-ScriptFile -RelativePath 'Security\GroupPolicy.ps1' -Arguments @('-Action', 'Restore') }
        }
        New-MenuItem 'Security Info' { Invoke-InfoScript -Category 'Security' -Name 'SecurityInfo' }
    )
    Invoke-Menu -Title 'Privacy and Security' -Items $items
}
function Set-DnsProvider {
    param([Parameter(Mandatory)][hashtable]$Provider)
    $log = New-LogSession -Category 'Network' -Name 'DNS'
    if (-not $log) { return }
    Write-Host
    Write-Host "Setting $($Provider.Name) on all connected interfaces"
    Invoke-ScriptFile -RelativePath 'Network\SetDNS.ps1' -Arguments @(
        '-DnsIPv4Primary',   $Provider.V4[0],
        '-DnsIPv4Secondary', $Provider.V4[1],
        '-DnsIPv6Primary',   $Provider.V6[0],
        '-DnsIPv6Secondary', $Provider.V6[1],
        '-LogPath',          $log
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
        New-MenuItem 'Reset Network' { Invoke-ScriptFile -RelativePath 'Network\ResetNetwork.ps1' }
        New-MenuItem 'Wi-Fi Passwords' { Export-WifiPasswords }
        New-MenuItem 'Change DNS' { Invoke-DnsMenu }
        New-MenuItem 'Network Info' { Invoke-InfoScript -Category 'Network' -Name 'NetworkInfo' }
    )
    Invoke-Menu -Title 'Network' -Items $items
}
function Remove-AllStoreApps {
    if (-not (Confirm-Action 'WARNING: This will remove ALL Microsoft Store apps')) { return }
    Invoke-ScriptFile -RelativePath 'Packages\Remove_All_MS.ps1'
    Complete-Operation
}

function Invoke-PackagesMenu {
    $items = @(
        New-MenuItem 'Chocolatey'          { Invoke-ScriptFile -RelativePath 'Packages\Chocolatey.ps1' }
        New-MenuItem 'Remove ALL MS Apps'  { Remove-AllStoreApps }
        New-MenuItem 'Packages Info'       { Invoke-InfoScript -Category 'Packages' -Name 'ProgramsInfo' }
    )
    Invoke-Menu -Title 'Packages' -Items $items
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
    $services = $Tweak["${Direction}Services"]
    if ($services) {
        foreach ($op in $services) {
            Set-ServiceStartupLog -Names $op.Names -StartMode $op.Mode
        }
    }
    $files = $Tweak["${Direction}Files"]
    if ($files) {
        $fileName = Split-Path -Leaf $files[0]
        $logName  = [System.IO.Path]::GetFileNameWithoutExtension($fileName)
        Invoke-RegFiles -LogName $logName -RelativePaths $files -Message 'Importing registry settings'
    }
    else {
        Complete-Operation
    }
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
function Restart-ExplorerShell {
    Write-Host
    Write-Host 'Restarting File Explorer'
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath 'explorer.exe'
    }
    Complete-Operation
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
function Invoke-MasActivation {
    Clear-Host
    Write-Host 'Launching Microsoft Activation Script (MAS) to activate Windows and Office'
    Write-Host 'The script will open in a new window. Follow the on-screen instructions'
    & powershell -NoProfile -ExecutionPolicy Bypass -Command 'irm https://get.activated.win | iex'
    Wait-Key
}

function Invoke-SystemMenu {
    $items = @(
        New-MenuItem 'Restore Point'     { Invoke-ScriptFile -RelativePath 'System\RestorePoint.ps1' }
        New-MenuItem 'Registry Backup'   { Invoke-ScriptFile -RelativePath 'System\RegistryBackup.ps1' }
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
function Invoke-SfcScan {
    Clear-Host
    Write-Host 'Running SFC scan'
    $null = Invoke-ConsoleTool -FilePath 'sfc.exe' -Arguments @('/scannow')
    Complete-Operation
}
function Invoke-DismMenu {
    $items = @(
        New-MenuItem 'Fast Check' {
            Invoke-ScriptFile -RelativePath 'Tools\Dism.ps1' -Arguments @('-Action', 'CheckHealth')
        }
        New-MenuItem 'Deep Check' {
            Invoke-ScriptFile -RelativePath 'Tools\Dism.ps1' -Arguments @('-Action', 'ScanHealth')
        }
        New-MenuItem 'Fix Corruption' {
            Invoke-ScriptFile -RelativePath 'Tools\Dism.ps1' -Arguments @('-Action', 'Restore')
        }
        New-MenuItem 'Component Cleanup' {
            Invoke-ScriptFile -RelativePath 'Tools\Dism.ps1' -Arguments @('-Action', 'ComponentCleanup')
        }
    )
    Invoke-Menu -Title 'DISM Tools' -Items $items
}
function Invoke-DiskDiagnosticsMenu {
    $items = @(
        New-MenuItem 'Scan a drive letter'   { Invoke-ScriptFile -RelativePath 'Tools\CheckDisk.ps1' -Arguments @('-Source', 'Drive') }
        New-MenuItem 'Scan a hidden volume'  { Invoke-ScriptFile -RelativePath 'Tools\CheckDisk.ps1' -Arguments @('-Source', 'Pick') }
        New-MenuItem 'Full Disk Scan'        { Invoke-ScriptFile -RelativePath 'Tools\CheckDisk.ps1' -Arguments @('-Source', 'All') }
        New-MenuItem 'SMART Report' {
            Clear-Host
            Invoke-ScriptFile -RelativePath 'Tools\DiskSmart.ps1' -AllowedExitCodes 0, 1, 2, 3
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
