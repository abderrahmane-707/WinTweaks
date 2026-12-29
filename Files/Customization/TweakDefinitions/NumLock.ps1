# Num Lock tweak definition
$script:Tweaks['NumLock'] = @{
    Label = 'Num Lock'; ApplyLabel = 'Disable Num Lock at sign-in'; RevertLabel = 'Enable Num Lock at sign-in'
    ApplyFiles  = @('Files\Customization\NumLock\DisableNumLock.reg')
    RevertFiles = @('Files\Customization\NumLock\EnableNumLock.reg')
}
