# Disable unnecessary Windows features (bloat options)
function Invoke-BloatDisable {
    Invoke-RegFiles -LogName 'DisableBloat' -Message 'Importing registry settings' `
        -RelativePaths 'Files\Customization\Trash\DisableTrash.reg', 'Files\Security\DisableTelemetry.reg'
}
