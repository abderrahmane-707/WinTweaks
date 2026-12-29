# Run Microsoft Activation Script (MAS) action
function Invoke-MasActivation {
    Clear-Host
    Write-Host 'Launching Microsoft Activation Script (MAS) to activate Windows and Office'
    Write-Host 'The script will open in a new window. Follow the on-screen instructions'
    & powershell -NoProfile -ExecutionPolicy Bypass -Command 'irm https://get.activated.win | iex'
    Wait-Key
}
