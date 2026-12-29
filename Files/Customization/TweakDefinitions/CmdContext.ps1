# Command Prompt context menu tweak definition
$script:Tweaks['CmdContext'] = @{
    Label = 'Command Prompt'; ApplyLabel = "Add 'Open CMD Here' to the context menu"; RevertLabel = "Remove 'Open CMD Here' from the context menu"
    ApplyFiles  = @('Files\Customization\OpenCmdHere\AddOpenCmdHere.reg')
    RevertFiles = @('Files\Customization\OpenCmdHere\RemoveOpenCmdHere.reg')
}
