# DISM Fast Check action
function Invoke-DismCheckHealth {
    Invoke-ScriptFile -RelativePath 'Tools\Dism.ps1' -Arguments @('-Action', 'CheckHealth')
}
