# Shortcut Arrow tweak definition
$script:Tweaks['ShortcutArrow'] = @{
    Label = 'Shortcut Arrow'; ApplyLabel = 'Hide shortcut arrow'; RevertLabel = 'Show shortcut arrow'
    ApplyFiles  = @('Files\Customization\ShortcutArrow\HideShortcutArrow.reg')
    RevertFiles = @('Files\Customization\ShortcutArrow\ShowShortcutArrow.reg')
}
