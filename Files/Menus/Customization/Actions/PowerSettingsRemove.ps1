# Remove the Powerful Settings folder from the Desktop
function Invoke-PowerSettingsRemove {
    $folder = Get-PowerSettingsFolder
    if (Test-Path -LiteralPath $folder) {
        Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue
    }
    Complete-Operation
}
