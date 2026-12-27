# Customization tweak definitions and registry file helpers
function New-ServiceOp {
    param([Parameter(Mandatory)][string[]]$Names, [Parameter(Mandatory)][string]$Mode)
    @{ Names = $Names; Mode = $Mode }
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

$script:Tweaks = @{
    Extensions = @{
        Label = 'File Extensions'; ApplyLabel = 'Show file extensions'; RevertLabel = 'Hide file extensions'
        ApplyFiles  = @('Files\Customization\FileExtensions\ShowFileExtensions.reg')
        RevertFiles = @('Files\Customization\FileExtensions\HideFileExtensions.reg')
    }
    Hidden = @{
        Label = 'Hidden Files'; ApplyLabel = 'Show hidden files'; RevertLabel = 'Hide hidden files'
        ApplyFiles  = @('Files\Customization\HiddenFiles\ShowHiddenFiles.reg')
        RevertFiles = @('Files\Customization\HiddenFiles\HideHiddenFiles.reg')
    }
    Recent = @{
        Label = 'Recent Files'; ApplyLabel = 'Hide recent files'; RevertLabel = 'Show recent files'
        ApplyFiles  = @('Files\Customization\RecentFiles\HideRecentFiles.reg')
        RevertFiles = @('Files\Customization\RecentFiles\ShowRecentFiles.reg')
    }
    LaunchLocation = @{
        Label = 'Launch Location'; ApplyLabel = 'Open File Explorer on: This PC'; RevertLabel = 'Open File Explorer on: Quick Access'
        ApplyFiles  = @('Files\Customization\LaunchLocation\OpenExplorerThisPC.reg')
        RevertFiles = @('Files\Customization\LaunchLocation\OpenExplorerQuickAccess.reg')
    }
    Objects3D = @{
        Label = '3D Objects'; ApplyLabel = 'Hide 3D Objects folder'; RevertLabel = 'Show 3D Objects folder'
        ApplyFiles  = @('Files\Customization\3DObjects\Hide3DObjects.reg')
        RevertFiles = @('Files\Customization\3DObjects\Show3DObjects.reg')
    }
    Theme = @{
        Label = 'Theme'; ApplyLabel = 'Enable dark mode'; RevertLabel = 'Enable light mode'
        ApplyFiles  = @('Files\Customization\Theme\EnableDarkMode.reg')
        RevertFiles = @('Files\Customization\Theme\EnableLightMode.reg')
    }
    Notification = @{
        Label = 'Notification'; ApplyLabel = 'Disable notification center'; RevertLabel = 'Enable notification center'
        ApplyServices = @(New-ServiceOp 'WpnService', 'WpnUserService' 'disabled')
        RevertServices = @(New-ServiceOp 'WpnService', 'WpnUserService' 'auto')
        ApplyFiles  = @('Files\Customization\NotificationCenter\DisableNotificationCenter.reg')
        RevertFiles = @('Files\Customization\NotificationCenter\EnableNotificationCenter.reg')
    }
    ShortcutArrow = @{
        Label = 'Shortcut Arrow'; ApplyLabel = 'Hide shortcut arrow'; RevertLabel = 'Show shortcut arrow'
        ApplyFiles  = @('Files\Customization\ShortcutArrow\HideShortcutArrow.reg')
        RevertFiles = @('Files\Customization\ShortcutArrow\ShowShortcutArrow.reg')
    }
    NumLock = @{
        Label = 'Num Lock'; ApplyLabel = 'Disable Num Lock at sign-in'; RevertLabel = 'Enable Num Lock at sign-in'
        ApplyFiles  = @('Files\Customization\NumLock\DisableNumLock.reg')
        RevertFiles = @('Files\Customization\NumLock\EnableNumLock.reg')
    }
    UtcTime = @{
        Label = 'UTC Time'; ApplyLabel = 'Set hardware clock to UTC'; RevertLabel = 'Set hardware clock to local time'
        ApplyFiles  = @('Files\Customization\UtcTime\SetUtcTime.reg')
        RevertFiles = @('Files\Customization\UtcTime\SetLocalTime.reg')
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
                -RelativePaths 'Files\Customization\Trash\DisableTrash.reg', 'Files\Security\DisableTelemetry.reg'
        }
        RevertScript = {
            Invoke-RegFiles -LogName 'RestoreBloat' -Message 'Importing registry settings' `
                -RelativePaths 'Files\Customization\Trash\DefaultTrash.reg', 'Files\Security\DefaultTelemetry.reg'
        }
    }
    PhotoViewer = @{
        Label = 'Classic Photo Viewer'; ApplyLabel = 'Enable classic Windows Photo Viewer'; RevertLabel = 'Disable classic Windows Photo Viewer'
        ApplyScript = {
            Invoke-RegFiles -LogName 'EnableClassicPhotoViewer' -Message 'Importing registry settings' `
                -RelativePaths 'Files\Customization\ClassicPhotoViewer\RestoreClassicPhotoViewer.reg'
        }
        RevertScript = {
            Invoke-RegFiles -LogName 'DisableClassicPhotoViewer' -Message 'Importing registry settings' `
                -RelativePaths 'Files\Customization\ClassicPhotoViewer\RemoveClassicPhotoViewer.reg'
        }
    }
    CmdContext = @{
        Label = 'Command Prompt'; ApplyLabel = "Add 'Open CMD Here' to the context menu"; RevertLabel = "Remove 'Open CMD Here' from the context menu"
        ApplyFiles  = @('Files\Customization\OpenCmdHere\AddOpenCmdHere.reg')
        RevertFiles = @('Files\Customization\OpenCmdHere\RemoveOpenCmdHere.reg')
    }
    CmdAdminContext = @{
        Label = 'Command Prompt As Admin'
        ApplyLabel = "Add 'Open CMD Here (Admin)' to the context menu"
        RevertLabel = "Remove 'Open CMD Here (Admin)' from the context menu"
        ApplyFiles  = @('Files\Customization\OpenCmdHereAdmin\AddOpenCmdHereAdmin.reg')
        RevertFiles = @('Files\Customization\OpenCmdHereAdmin\RemoveOpenCmdHereAdmin.reg')
    }
    RestartExplorerContext = @{
        Label = 'Restart Explorer'; ApplyLabel = "Add 'Restart Explorer' to the context menu"; RevertLabel = "Remove 'Restart Explorer' from the context menu"
        ApplyFiles  = @('Files\Customization\RestartExplorer\AddRestartExplorer.reg')
        RevertFiles = @('Files\Customization\RestartExplorer\RemoveRestartExplorer.reg')
    }
    KillFrozenContext = @{
        Label = 'Kill Frozen'; ApplyLabel = "Add 'Kill frozen process' to the context menu"; RevertLabel = "Remove 'Kill frozen process' from the context menu"
        ApplyFiles  = @('Files\Customization\KillFrozen\AddKillFrozen.reg')
        RevertFiles = @('Files\Customization\KillFrozen\RemoveKillFrozen.reg')
    }
}
