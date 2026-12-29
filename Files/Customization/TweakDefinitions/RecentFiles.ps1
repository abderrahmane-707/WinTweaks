# Recent Files tweak definition
$script:Tweaks['Recent'] = @{
    Label = 'Recent Files'; ApplyLabel = 'Hide recent files'; RevertLabel = 'Show recent files'
    ApplyFiles  = @('Files\Customization\RecentFiles\HideRecentFiles.reg')
    RevertFiles = @('Files\Customization\RecentFiles\ShowRecentFiles.reg')
}
