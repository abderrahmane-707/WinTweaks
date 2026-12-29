# Services submenu
function Invoke-ServicesMenu {
    $items = @(
        New-MenuItem 'Services Tweaks' { Invoke-ServicesTweaks }
        New-MenuItem 'Services Tweaks (Safe)' { Invoke-ServicesTweaksSafe }
        New-MenuItem 'Default Services' { Invoke-ServicesDefault }
        New-MenuItem 'Export Services' { Invoke-ServicesExport }
    )
    Invoke-Menu -Title 'Services' -Items $items
}
