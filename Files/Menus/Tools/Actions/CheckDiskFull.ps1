# Check Disk: full disk scan
function Invoke-CheckDiskFull {
    Invoke-ScriptFile -RelativePath 'Tools\CheckDisk.ps1' -Arguments @('-Source', 'All')
}
