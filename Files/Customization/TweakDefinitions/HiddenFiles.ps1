# Hidden Files tweak definition
$script:Tweaks['Hidden'] = @{
    Label = 'Hidden Files'; ApplyLabel = 'Show hidden files'; RevertLabel = 'Hide hidden files'
    ApplyFiles  = @('Files\Customization\HiddenFiles\ShowHiddenFiles.reg')
    RevertFiles = @('Files\Customization\HiddenFiles\HideHiddenFiles.reg')
}
