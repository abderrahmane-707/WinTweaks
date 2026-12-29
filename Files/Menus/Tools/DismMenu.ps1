# DISM Tools submenu
function Invoke-DismMenu {
    $items = @(
        New-MenuItem 'Fast Check'        { Invoke-DismCheckHealth }
        New-MenuItem 'Deep Check'        { Invoke-DismScanHealth }
        New-MenuItem 'Fix Corruption'    { Invoke-DismRestore }
        New-MenuItem 'Component Cleanup' { Invoke-DismComponentCleanup }
    )
    Invoke-Menu -Title 'DISM Tools' -Items $items
}
