# Active Plan action
function Invoke-PowerPlanActive {
    Clear-Host
    Invoke-ScriptFile -RelativePath 'Performance\ActivePlan.ps1'
    Complete-Operation
}
