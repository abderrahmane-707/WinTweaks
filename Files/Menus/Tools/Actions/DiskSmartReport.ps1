# SMART Report action
function Invoke-DiskSmartReport {
    Clear-Host
    Invoke-ScriptFile -RelativePath 'Tools\DiskSmart.ps1' -AllowedExitCodes 0, 1, 2, 3
    Complete-Operation
}
