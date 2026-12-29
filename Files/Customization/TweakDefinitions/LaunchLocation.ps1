# Launch Location tweak definition
$script:Tweaks['LaunchLocation'] = @{
    Label = 'Launch Location'; ApplyLabel = 'Open File Explorer on: This PC'; RevertLabel = 'Open File Explorer on: Quick Access'
    ApplyFiles  = @('Files\Customization\LaunchLocation\OpenExplorerThisPC.reg')
    RevertFiles = @('Files\Customization\LaunchLocation\OpenExplorerQuickAccess.reg')
}
