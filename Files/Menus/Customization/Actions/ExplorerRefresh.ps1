# Refresh Explorer action
function Invoke-ExplorerRefresh {
    Write-Host
    Write-Host 'Restarting File Explorer'
    Stop-Explorer
    Start-Explorer
    Complete-Operation
}
