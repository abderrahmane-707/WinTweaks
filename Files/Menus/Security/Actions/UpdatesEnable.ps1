# Enable Updates action
function Invoke-UpdatesEnable {
    Invoke-ScriptFile -RelativePath 'Security\WindowsUpdates.ps1' -Arguments @('-Action', 'Enable')
}
