# Customization menu
function Invoke-CustomizationMenu {
    $t = $script:Tweaks
    $items = @(
        New-MenuItem 'File Explorer' { Invoke-FileExplorerMenu }
        New-TweakMenuItem $t.Theme
        New-TweakMenuItem $t.Notification
        New-TweakMenuItem $t.ShortcutArrow
        New-TweakMenuItem $t.NumLock
        New-TweakMenuItem $t.UtcTime
        New-TweakMenuItem $t.PowerSettings
        New-TweakMenuItem $t.Bloat
        New-TweakMenuItem $t.PhotoViewer
        New-MenuItem 'Context Menu' { Invoke-ContextMenuMenu }
    )
    Invoke-Menu -Title 'Customization' -Items $items
}
