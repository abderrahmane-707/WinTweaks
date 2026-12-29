# Command Prompt As Admin context menu tweak definition
$script:Tweaks['CmdAdminContext'] = @{
    Label = 'Command Prompt As Admin'
    ApplyLabel = "Add 'Open CMD Here (Admin)' to the context menu"
    RevertLabel = "Remove 'Open CMD Here (Admin)' from the context menu"
    ApplyFiles  = @('Files\Customization\OpenCmdHereAdmin\AddOpenCmdHereAdmin.reg')
    RevertFiles = @('Files\Customization\OpenCmdHereAdmin\RemoveOpenCmdHereAdmin.reg')
}
