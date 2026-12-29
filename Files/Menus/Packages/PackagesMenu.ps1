# Packages menu
function Invoke-PackagesMenu {
    $items = @(
        New-MenuItem 'Chocolatey'          { Invoke-PackagesChocolatey }
        New-MenuItem 'Remove ALL MS Apps'  { Invoke-RemoveAllStoreApps }
        New-MenuItem 'Packages Info'       { Invoke-PackagesInfo }
    )
    Invoke-Menu -Title 'Packages' -Items $items
}
