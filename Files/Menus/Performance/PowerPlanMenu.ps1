# Power Plan submenu
function Invoke-PowerPlanMenu {
    $items = @(
        New-MenuItem 'Ultimate Performance' { Invoke-UltimatePerformanceAction }
        New-MenuItem 'High Performance' { Invoke-PowerPlanHighPerformance }
        New-MenuItem 'Balanced' { Invoke-PowerPlanBalanced }
        New-MenuItem 'Power Saver' { Invoke-PowerPlanPowerSaver }
        New-MenuItem 'Active Plan' { Invoke-PowerPlanActive }
    )
    Invoke-Menu -Title 'Power Plan' -Items $items
}
