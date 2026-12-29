# Ultimate Performance power plan action (add or remove)
function Invoke-UltimatePerformanceAction {
    Show-BinaryChoice `
        -Option1Label  'Add Ultimate Performance plan' `
        -Option1Action {
            Invoke-ScriptFile -RelativePath 'Performance\AddUltimatePerformance.ps1'
            Complete-Operation
        } `
        -Option2Label 'Remove Ultimate Performance plan' `
        -Option2Action {
            Invoke-ScriptFile -RelativePath 'Performance\RemoveUltimatePerformance.ps1' -AllowedExitCodes 0, 1
            Complete-Operation
        }
}
