# Services Tweaks (Safe) action
function Invoke-ServicesTweaksSafe {
    Invoke-ScriptFile -RelativePath 'Performance\ServiceProfile.ps1' -Arguments @(
        '-FileName', 'SafeServicesTweaks.txt',
        '-Message', 'Tweaking Windows services in safe mode',
        '-LogName', 'SafeServicesTweaks'
    )
}
