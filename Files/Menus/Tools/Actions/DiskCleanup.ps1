# Disk Cleanup action
function Invoke-DiskCleanup {
    Start-Process -FilePath 'cleanmgr.exe' -ArgumentList '/d', $env:SystemDrive, '/VERYLOWDISK'
}
