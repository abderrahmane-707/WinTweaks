# Context Menu submenu
function Invoke-ContextMenuMenu {
    $t = $script:Tweaks
    $items = @(
        New-TweakMenuItem $t.CmdContext
        New-TweakMenuItem $t.CmdAdminContext
        New-TweakMenuItem $t.RestartExplorerContext
        New-TweakMenuItem $t.KillFrozenContext
    )
    Invoke-Menu -Title 'Context Menu' -Items $items
}
