# DISM Deep Check action
function Invoke-DismScanHealth {
    Invoke-ScriptFile -RelativePath 'Tools\Dism.ps1' -Arguments @('-Action', 'ScanHealth')
}
