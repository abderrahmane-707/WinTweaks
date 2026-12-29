# Tools menu
function Invoke-ToolsMenu {
    $items = @(
        New-MenuItem 'SFC Scan'          { Invoke-SfcScan }
        New-MenuItem 'DISM Tools'        { Invoke-DismMenu }
        New-MenuItem 'Defragment Drive'  { Invoke-DefragmentDrive }
        New-MenuItem 'Check Disk'        { Invoke-DiskDiagnosticsMenu }
        New-MenuItem 'Memory Diagnostic' { Invoke-MemoryDiagnostic }
        New-MenuItem 'Disk Cleanup'      { Invoke-DiskCleanup }
    )
    Invoke-Menu -Title 'Tools' -Items $items
}
