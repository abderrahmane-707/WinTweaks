# Activation Status action
function Invoke-ActivationStatus {
    Clear-Host
    Invoke-ScriptFile -RelativePath 'System\ActivationStatus.ps1'
    Complete-Operation
}
