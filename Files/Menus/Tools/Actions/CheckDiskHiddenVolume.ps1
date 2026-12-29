# Check Disk: scan a hidden volume
function Invoke-CheckDiskHiddenVolume {
    Invoke-ScriptFile -RelativePath 'Tools\CheckDisk.ps1' -Arguments @('-Source', 'Pick')
}
