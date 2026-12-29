# System menu
function Invoke-SystemMenu {
    $items = @(
        New-MenuItem 'Restore Point'     { Invoke-SystemRestorePoint }
        New-MenuItem 'Registry Backup'   { Invoke-SystemRegistryBackup }
        New-MenuItem 'Activation Status' { Invoke-ActivationStatus }
        New-MenuItem 'Run Activation (MAS)' { Invoke-MasActivation }
        New-MenuItem 'System Info'       { Invoke-SystemInfoReport }
    )
    Invoke-Menu -Title 'System' -Items $items
}
