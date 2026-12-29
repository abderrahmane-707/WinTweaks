# Performance menu
function Invoke-PerformanceMenu {
    $items = @(
        New-MenuItem 'Services' { Invoke-ServicesMenu }
        New-MenuItem 'Scheduled Tasks' { Invoke-ScheduledTasksAction }
        New-MenuItem 'Boot Up' { Invoke-BootUpAction }
        New-MenuItem 'Clean Up' { Invoke-PerformanceCleanUp }
        New-MenuItem 'Power Plan' { Invoke-PowerPlanMenu }
        New-MenuItem 'Hardware Info' { Invoke-HardwareInfoMenu }
    )
    Invoke-Menu -Title 'Performance' -Items $items
}
