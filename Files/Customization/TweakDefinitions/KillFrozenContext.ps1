# Kill Frozen context menu tweak definition
$script:Tweaks['KillFrozenContext'] = @{
    Label = 'Kill Frozen'; ApplyLabel = "Add 'Kill frozen process' to the context menu"; RevertLabel = "Remove 'Kill frozen process' from the context menu"
    ApplyFiles  = @('Files\Customization\KillFrozen\AddKillFrozen.reg')
    RevertFiles = @('Files\Customization\KillFrozen\RemoveKillFrozen.reg')
}
