# DISM Component Cleanup action
function Invoke-DismComponentCleanup {
    Invoke-ScriptFile -RelativePath 'Tools\Dism.ps1' -Arguments @('-Action', 'ComponentCleanup')
}
