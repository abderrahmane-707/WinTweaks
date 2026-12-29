# Disk Diagnostics submenu
function Invoke-DiskDiagnosticsMenu {
    $items = @(
        New-MenuItem 'Scan a drive letter'  { Invoke-CheckDiskDrive }
        New-MenuItem 'Scan a hidden volume' { Invoke-CheckDiskHiddenVolume }
        New-MenuItem 'Full Disk Scan'       { Invoke-CheckDiskFull }
        New-MenuItem 'SMART Report'         { Invoke-DiskSmartReport }
    )
    Invoke-Menu -Title 'Disk Diagnostics' -Items $items
}
