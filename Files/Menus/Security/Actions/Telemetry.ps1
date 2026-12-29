# Windows Telemetry action (disable or restore telemetry)
function Invoke-TelemetryAction {
    Show-BinaryChoice `
        -Option1Label  'Disable Windows telemetry' `
        -Option1Action { Invoke-ScriptFile -RelativePath 'Security\Telemetry.ps1' -Arguments @('-Action', 'Disable') } `
        -Option2Label 'Restore default Windows telemetry' `
        -Option2Action { Invoke-ScriptFile -RelativePath 'Security\Telemetry.ps1' -Arguments @('-Action', 'Restore') }
}
