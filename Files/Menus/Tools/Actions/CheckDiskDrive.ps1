# Check Disk: scan a drive letter
function Invoke-CheckDiskDrive {
    Invoke-ScriptFile -RelativePath 'Tools\CheckDisk.ps1' -Arguments @('-Source', 'Drive')
}
