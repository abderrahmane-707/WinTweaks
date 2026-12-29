# Windows Updates submenu
function Invoke-WindowsUpdatesMenu {
    $items = @(
        New-MenuItem 'Disable Updates' { Invoke-UpdatesDisable }
        New-MenuItem 'Enable Updates' { Invoke-UpdatesEnable }
        New-MenuItem 'Reset / Repair Updates' { Invoke-UpdatesReset }
    )
    Invoke-Menu -Title 'Windows Updates' -Items $items
}
