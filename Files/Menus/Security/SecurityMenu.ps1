# Privacy and Security menu
function Invoke-SecurityMenu {
    $items = @(
        New-MenuItem 'Windows Telemetry' { Invoke-TelemetryAction }
        New-MenuItem 'Privacy Cleanup'   { Invoke-SecurityPrivacyCleanup }
        New-MenuItem 'Windows Updates'   { Invoke-WindowsUpdatesMenu }
        New-MenuItem 'Enhance Security' { Invoke-EnhanceSecurityAction }
        New-MenuItem 'Group Policies' { Invoke-GroupPolicyAction }
        New-MenuItem 'Security Info' { Invoke-SecurityInfo }
    )
    Invoke-Menu -Title 'Privacy and Security' -Items $items
}
