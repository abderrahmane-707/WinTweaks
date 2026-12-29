# Wi-Fi Passwords action
function Invoke-WifiPasswords {
    $target = New-TargetFile -Category 'Network' -Name 'Wi-Fi_Passwords.log'
    if (-not $target) {
        Write-Host
        Write-Host 'The operation was cancelled'
        Wait-Key
        return
    }
    Clear-Host
    Invoke-ScriptFile -RelativePath 'Network\WifiPassword.ps1' -Arguments @($target)
    Write-Host
    Write-Host "Wi-Fi passwords file saved in: $target"
    Complete-Operation
}
