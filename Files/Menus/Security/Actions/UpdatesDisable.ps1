# Disable Updates action
function Invoke-UpdatesDisable {
    Invoke-ScriptFile -RelativePath 'Security\WindowsUpdates.ps1' -Arguments @('-Action', 'Disable')
}
