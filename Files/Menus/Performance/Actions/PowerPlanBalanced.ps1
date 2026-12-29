# Balanced power plan action
function Invoke-PowerPlanBalanced {
    Set-ActivePowerPlan -Guid $script:BalancedGuid -Name 'Balanced'
}
