# Add the Powerful Settings folder to the Desktop
function Invoke-PowerSettingsAdd {
    $folder = Get-PowerSettingsFolder
    if (-not (Test-Path -LiteralPath $folder)) {
        try { $null = New-Item -ItemType Directory -Path $folder -ErrorAction Stop }
        catch {
            Write-Host
            Write-ErrorLine "Failed to create: $folder"
            Wait-Key
            return
        }
    }
    Complete-Operation
}
