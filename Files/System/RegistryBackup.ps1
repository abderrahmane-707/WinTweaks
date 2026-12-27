# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

function Backup-FullRegistry {
    Clear-Host
    $target = New-TargetFolder -Category 'System' -Name 'FullRegistryBackup'
    if (-not $target) { return }
    $log = New-LogSession -Category 'System' -Name 'FullRegistryBackup'
    if (-not $log) { return }
    $hives = @(
        @{ Key = 'HKLM\SYSTEM';            File = 'SYSTEM' }
        @{ Key = 'HKLM\SOFTWARE';          File = 'SOFTWARE' }
        @{ Key = 'HKLM\SAM';               File = 'SAM' }
        @{ Key = 'HKLM\SECURITY';          File = 'SECURITY' }
        @{ Key = 'HKU\.DEFAULT';           File = 'DEFAULT' }
        @{ Key = 'HKCU';                   File = 'NTUSER' }
        @{ Key = 'HKCU\Software\Classes';  File = 'UsrClass' }
    )
    Write-Host 'Creating full registry backup'
    $succeeded = 0
    foreach ($hive in $hives) {
        Write-Host " Exporting: $($hive.Key)"
        $r = Invoke-NativeLogged -FilePath 'reg.exe' -LogFile $log `
            -Arguments @('save', $hive.Key, (Join-Path $target "$($hive.File).hive"), '/y')
        if ($r.ExitCode -eq 0) { $succeeded++ }
    }
    if (Get-ChildItem -LiteralPath $target -Filter '*.hive' -ErrorAction SilentlyContinue) {
        Write-Host
        Write-Host "Backup process finished. Total success: $succeeded/$($hives.Count)"
        if (Read-YesNo 'Compress folder?') {
            Invoke-ScriptFile -RelativePath 'System\CompressHiveFiles.ps1' -Arguments @($target, $log)
        }
        else {
            Write-Host
            Write-Host "Backup saved in: $target"
        }
    }
    else {
        Write-Host 'No hive files were created. Backup failed'
    }
    Complete-Operation -LogFile $log
}

try {
    Backup-FullRegistry
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
