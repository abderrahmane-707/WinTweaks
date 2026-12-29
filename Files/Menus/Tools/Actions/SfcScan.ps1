# SFC Scan action
function Invoke-SfcScan {
    Clear-Host
    Write-Host 'Running SFC scan'
    $null = Invoke-ConsoleTool -FilePath 'sfc.exe' -Arguments @('/scannow')
    Complete-Operation
}
