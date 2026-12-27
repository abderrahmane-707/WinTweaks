# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')
. (Join-Path $PSScriptRoot '..\Common\Cleanup.ps1')

function Invoke-CleanUp {
    Clear-Host
    $cleanBrowsers = $true
    $running = @(Get-RunningBrowsers)
    if ($running.Count -gt 0) {
        foreach ($name in $running) { Write-Host "$name.exe is currently running" }
        $close = Read-YesNo 'Close browsers to clean them?'
        Write-Host
        if ($close) {
            Stop-Browsers
        }
        else {
            Write-Host 'Skipping browser cleanup'
            $cleanBrowsers = $false
        }
    }
    $freed = [long]0
    if ($cleanBrowsers) { $freed += Clear-BrowserCache }
    $freed += Clear-SystemTraces
    Write-Host
    Write-Host "Freed approximately $(Format-Size $freed)" -ForegroundColor Green
    Complete-Operation
}

try {
    Invoke-CleanUp
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
