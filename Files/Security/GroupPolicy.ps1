param(
    [Parameter(Mandatory)]
    [ValidateSet('Remove', 'Restore')]
    [string]$Action
)

# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')
. (Join-Path $PSScriptRoot '..\Common\Security.ps1')

function Backup-PolicyKey {
    param(
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][string]$BackupFile,
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][string]$LogFile
    )
    if (-not (Test-Path -LiteralPath "Registry::$Key")) { return $false }
    Write-Host "Backing up $Label Policies registry key"
    $r = Invoke-NativeLogged -FilePath 'reg.exe' -Arguments @('export', $Key, $BackupFile, '/y') -LogFile $LogFile
    if ($r.ExitCode -ne 0) {
        Write-ErrorLine "Failed to back up: $Key"
        Write-Host 'Skipping deletion for this key'
        Write-Host
        return $false
    }
    return $true
}

function Remove-PolicyKey {
    param(
        [Parameter(Mandatory)][string]$Key,
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][string]$LogFile
    )
    Write-Host "Deleting $Label Policies registry key"
    try { Remove-Item -LiteralPath "Registry::$Key" -Recurse -Force -ErrorAction Stop }
    catch {
        Write-ErrorLine "Failed to delete: $Key"
        Write-Log $LogFile "[FAILED]: $Key : $($_.Exception.Message)"
    }
}

function Move-FolderWithAcl {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination,
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$Verb,
        [Parameter(Mandatory)][string]$LogFile
    )
    if (-not (Test-Path -LiteralPath $Source)) { return $true }
    Write-Host $Message
    $r = Invoke-NativeLogged -FilePath 'robocopy.exe' -LogFile $LogFile `
        -Arguments @($Source, $Destination, '/E', '/COPYALL', '/MOVE', '/R:0', '/W:0')
    if ($r.ExitCode -ge 8) {
        Write-ErrorLine "Failed to ${Verb}: $Source"
        return $false
    }
    return $true
}

function Remove-AllPolicies {
    if (-not (Confirm-Action 'WARNING: This will RESET all Group Policy settings to system defaults')) { return }
    $backupDir = New-TargetFolder -Category 'Security' -Name 'GroupPolicyBackup'
    if (-not $backupDir) { return }
    $log = New-LogSession -Category 'Security' -Name 'RemoveAllPolicies'
    if (-not $log) { return }
    $gpDir     = Join-Path $env:WinDir 'System32\GroupPolicy'
    $gpuDir    = Join-Path $env:WinDir 'System32\GroupPolicyUsers'
    $infFile   = Join-Path $env:SystemRoot 'inf\defltbase.inf'
    $secBackup = Join-Path $backupDir 'SecurityBackup.inf'
    Write-Host
    $deleteHklm = Backup-PolicyKey -Key 'HKLM\Software\Policies' -BackupFile (Join-Path $backupDir 'HKLM_Policies_Backup.reg') -Label 'HKLM' -LogFile $log
    $deleteHkcu = Backup-PolicyKey -Key 'HKCU\Software\Policies' -BackupFile (Join-Path $backupDir 'HKCU_Policies_Backup.reg') -Label 'HKCU' -LogFile $log
    $applyBaseline = $false
    if (Test-Path -LiteralPath $infFile) {
        Write-Host 'Backing up current security policies'
        $r = Invoke-NativeLogged -FilePath 'secedit.exe' -Arguments @('/export', '/cfg', $secBackup) -LogFile $log
        if ($r.ExitCode -eq 0) {
            $applyBaseline = $true
        }
        else {
            Write-ErrorLine "Failed to back up: $infFile"
            Write-Host 'Skipping baseline security reset'
            Write-Host
        }
    }
    $null = Move-FolderWithAcl -Source $gpDir  -Destination (Join-Path $backupDir 'GroupPolicy')      -Verb 'move' -LogFile $log -Message 'Moving and backing up GroupPolicy folder'
    $null = Move-FolderWithAcl -Source $gpuDir -Destination (Join-Path $backupDir 'GroupPolicyUsers') -Verb 'move' -LogFile $log -Message 'Moving and backing up GroupPolicyUsers folder'
    if ($deleteHklm) { Remove-PolicyKey -Key 'HKLM\Software\Policies' -Label 'HKLM' -LogFile $log }
    if ($deleteHkcu) { Remove-PolicyKey -Key 'HKCU\Software\Policies' -Label 'HKCU' -LogFile $log }
    if ($applyBaseline) {
        $null = Invoke-SecurityBaseline -InfFile $infFile -LogFile $log `
            -Message 'Applying default security policy baseline' `
            -FailMessage 'Failed to apply default security policy baseline'
    }
    Write-Host
    Write-Host 'Applying Group Policy update'
    $null = Invoke-Native -FilePath 'gpupdate.exe' -Arguments @('/force')
    Write-Host "Backup files saved in: $backupDir"
    Complete-Operation -LogFile $log
}

function Restore-AllPolicies {
    if (-not (Confirm-Action 'WARNING: Restoring previous Group Policy settings will overwrite current changes')) { return }
    $log = New-LogSession -Category 'Security' -Name 'RestoreAllPolicies'
    if (-not $log) { return }
    $backupDir  = Join-Path $script:DataRoot 'Security\GroupPolicyBackup'
    $backupGp   = Join-Path $backupDir 'GroupPolicy'
    $backupGpu  = Join-Path $backupDir 'GroupPolicyUsers'
    $hklmBackup = Join-Path $backupDir 'HKLM_Policies_Backup.reg'
    $hkcuBackup = Join-Path $backupDir 'HKCU_Policies_Backup.reg'
    $secBackup  = Join-Path $backupDir 'SecurityBackup.inf'
    $found = @($backupGp, $backupGpu, $hklmBackup, $hkcuBackup, $secBackup |
        Where-Object { Test-Path -LiteralPath $_ })
    if ($found.Count -eq 0) {
        Write-Host 'No backup files found to restore'
        Complete-Operation -LogFile $log
        return
    }
    $null = Move-FolderWithAcl -Source $backupGp  -Destination (Join-Path $env:WinDir 'System32\GroupPolicy')      -Verb 'restore' -LogFile $log -Message 'Restoring GroupPolicy folder'
    $null = Move-FolderWithAcl -Source $backupGpu -Destination (Join-Path $env:WinDir 'System32\GroupPolicyUsers') -Verb 'restore' -LogFile $log -Message 'Restoring GroupPolicyUsers folder'
    foreach ($item in @(@($hklmBackup, 'Restoring HKLM Policies registry keys'), @($hkcuBackup, 'Restoring HKCU Policies registry keys'))) {
        if (Test-Path -LiteralPath $item[0]) {
            Write-Host $item[1]
            $null = Import-RegFile -Path $item[0] -LogFile $log
        }
    }
    if (Test-Path -LiteralPath $secBackup) {
        $null = Invoke-SecurityBaseline -InfFile $secBackup -LogFile $log `
            -Message 'Restoring security policy baseline' `
            -FailMessage "Failed to restore: $secBackup"
    }
    $null = Invoke-Native -FilePath 'gpupdate.exe' -Arguments @('/force')
    Complete-Operation -LogFile $log
}

try {
    switch ($Action) {
        'Remove'  { Remove-AllPolicies }
        'Restore' { Restore-AllPolicies }
    }
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
