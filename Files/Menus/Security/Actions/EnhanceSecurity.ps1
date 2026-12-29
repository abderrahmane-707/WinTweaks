# Enhance Security action (apply hardening or restore defaults)
function Enable-SecurityHardening {
    $log = New-LogSession -Category 'Security' -Name 'EnhanceSecurity'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Applying security hardening registry settings'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\EnhanceSecurity.reg') -LogFile $log
    Write-Host 'Disabling unsafe Windows features'
    Invoke-ScriptFile -RelativePath 'Security\DisableUnsafeFeature.ps1' -Arguments @($log)
    Write-Host 'Disabling unsafe Windows services'
    $unsafe = 'mrxsmb10', 'RemoteRegistry', 'SNMP', 'SNMPTRAP'
    Invoke-ServiceControl -Action Stop -Names $unsafe -LogFile $log
    Set-ServiceStartupLog -Names $unsafe -StartMode 'disabled' -LogFile $log
    Write-Host 'Removing temporary default user account'
    $user = Get-LocalUser -Name 'defaultuser0' -ErrorAction SilentlyContinue
    if (-not $user) {
        Write-Log $log '[NOT FOUND]: defaultuser0'
    }
    else {
        try   { Remove-LocalUser -InputObject $user -ErrorAction Stop; Write-Log $log '[SUCCESS]: defaultuser0 _ removed' }
        catch { Write-Log $log "[FAILED]: defaultuser0 : $($_.Exception.Message)" }
    }
    Complete-Operation -LogFile $log
}

function Restore-SecurityDefaults {
    $log = New-LogSession -Category 'Security' -Name 'DefaultSecurity'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Restoring default Windows security registry settings'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\DefaultSecurity.reg') -LogFile $log
    Complete-Operation -LogFile $log
}

function Invoke-EnhanceSecurityAction {
    Show-BinaryChoice `
        -Option1Label  'Enhance system security' `
        -Option1Action { Enable-SecurityHardening } `
        -Option2Label 'Restore default system security' `
        -Option2Action { Restore-SecurityDefaults }
}
