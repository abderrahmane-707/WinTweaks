# Security baseline helper
function Invoke-SecurityBaseline {
    param(
        [Parameter(Mandatory)][string]$InfFile,
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$FailMessage,
        [Parameter(Mandatory)][string]$LogFile
    )
    $db = Join-Path $env:TEMP 'defltbase.sdb'
    $r = Invoke-NativeLogged -Message $Message -FilePath 'secedit.exe' -LogFile $LogFile `
        -Arguments @('/configure', '/cfg', $InfFile, '/db', $db, '/verbose')
    if ($r.ExitCode -ne 0) { Write-ErrorLine $FailMessage; return $false }
    return $true
}
