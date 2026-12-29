# Scheduled Tasks action (disable or enable scheduled tasks)
function Invoke-ScheduledTasksAction {
    Show-BinaryChoice `
        -Option1Label  'Disable unnecessary scheduled tasks' `
        -Option1Action { Invoke-ScriptFile -RelativePath 'Performance\ScheduledTasks.ps1' -Arguments @('-Action', 'Disable') } `
        -Option2Label 'Enable previously disabled scheduled tasks' `
        -Option2Action { Invoke-ScriptFile -RelativePath 'Performance\ScheduledTasks.ps1' -Arguments @('-Action', 'Enable') }
}
