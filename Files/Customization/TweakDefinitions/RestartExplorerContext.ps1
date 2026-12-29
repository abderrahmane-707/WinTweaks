# Restart Explorer context menu tweak definition
$script:Tweaks['RestartExplorerContext'] = @{
    Label = 'Restart Explorer'; ApplyLabel = "Add 'Restart Explorer' to the context menu"; RevertLabel = "Remove 'Restart Explorer' from the context menu"
    ApplyFiles  = @('Files\Customization\RestartExplorer\AddRestartExplorer.reg')
    RevertFiles = @('Files\Customization\RestartExplorer\RemoveRestartExplorer.reg')
}
