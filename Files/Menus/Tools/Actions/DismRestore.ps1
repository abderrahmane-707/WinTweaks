# DISM Fix Corruption action
function Invoke-DismRestore {
    Invoke-ScriptFile -RelativePath 'Tools\Dism.ps1' -Arguments @('-Action', 'Restore')
}
