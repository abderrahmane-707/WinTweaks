# Services Tweaks action
function Invoke-ServicesTweaks {
    Invoke-ScriptFile -RelativePath 'Performance\ServiceProfile.ps1' -Arguments @(
        '-FileName', 'ServicesTweaks.txt',
        '-Message', 'Tweaking Windows services',
        '-LogName', 'ServicesTweaks'
    )
}
