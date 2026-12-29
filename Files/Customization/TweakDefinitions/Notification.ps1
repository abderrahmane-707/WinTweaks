# Notification tweak definition
$script:Tweaks['Notification'] = @{
    Label = 'Notification'; ApplyLabel = 'Disable notification center'; RevertLabel = 'Enable notification center'
    ApplyServices = @(New-ServiceOp 'WpnService', 'WpnUserService' 'disabled')
    RevertServices = @(New-ServiceOp 'WpnService', 'WpnUserService' 'auto')
    ApplyFiles  = @('Files\Customization\NotificationCenter\DisableNotificationCenter.reg')
    RevertFiles = @('Files\Customization\NotificationCenter\EnableNotificationCenter.reg')
}
