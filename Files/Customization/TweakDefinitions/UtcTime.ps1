# UTC Time tweak definition
$script:Tweaks['UtcTime'] = @{
    Label = 'UTC Time'; ApplyLabel = 'Set hardware clock to UTC'; RevertLabel = 'Set hardware clock to local time'
    ApplyFiles  = @('Files\Customization\UtcTime\SetUtcTime.reg')
    RevertFiles = @('Files\Customization\UtcTime\SetLocalTime.reg')
}
