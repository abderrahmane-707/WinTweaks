# Delete Script Data action
function Invoke-DeleteScriptData {
    Clear-Host
    Invoke-ScriptFile -RelativePath 'Other\DeleteScriptData.ps1' -Arguments @($script:DataRoot)
    Complete-Operation
}
