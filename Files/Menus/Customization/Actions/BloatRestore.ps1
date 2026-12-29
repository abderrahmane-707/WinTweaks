# Restore default Windows features (bloat options)
function Invoke-BloatRestore {
    Invoke-RegFiles -LogName 'RestoreBloat' -Message 'Importing registry settings' `
        -RelativePaths 'Files\Customization\Trash\DefaultTrash.reg', 'Files\Security\DefaultTelemetry.reg'
}
