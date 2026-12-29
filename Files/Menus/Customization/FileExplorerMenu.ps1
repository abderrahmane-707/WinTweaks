# File Explorer submenu
function Invoke-FileExplorerMenu {
    $t = $script:Tweaks
    $items = @(
        New-TweakMenuItem $t.Extensions
        New-TweakMenuItem $t.Hidden
        New-TweakMenuItem $t.Recent
        New-TweakMenuItem $t.LaunchLocation
        New-TweakMenuItem $t.Objects3D
        New-MenuItem 'Refresh Explorer' { Invoke-ExplorerRefresh }
    )
    Invoke-Menu -Title 'File Explorer' -Items $items
}
