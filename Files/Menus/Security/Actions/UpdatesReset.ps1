# Reset / Repair Updates action
function Invoke-UpdatesReset {
    Invoke-ScriptFile -RelativePath 'Security\WindowsUpdates.ps1' -Arguments @('-Action', 'Reset')
}
