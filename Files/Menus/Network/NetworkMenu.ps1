# Network menu
function Invoke-NetworkMenu {
    $items = @(
        New-MenuItem 'Reset Network' { Invoke-NetworkReset }
        New-MenuItem 'Wi-Fi Passwords' { Invoke-WifiPasswords }
        New-MenuItem 'Change DNS' { Invoke-DnsMenu }
        New-MenuItem 'Network Info' { Invoke-NetworkInfo }
    )
    Invoke-Menu -Title 'Network' -Items $items
}
