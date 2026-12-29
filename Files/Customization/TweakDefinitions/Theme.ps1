# Theme tweak definition
$script:Tweaks['Theme'] = @{
    Label = 'Theme'; ApplyLabel = 'Enable dark mode'; RevertLabel = 'Enable light mode'
    ApplyFiles  = @('Files\Customization\Theme\EnableDarkMode.reg')
    RevertFiles = @('Files\Customization\Theme\EnableLightMode.reg')
}
