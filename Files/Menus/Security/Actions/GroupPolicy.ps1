# Group Policies action (remove or restore policy settings)
function Invoke-GroupPolicyAction {
    Show-BinaryChoice `
        -Option1Label  'Remove all policy settings' `
        -Option1Action { Invoke-ScriptFile -RelativePath 'Security\GroupPolicy.ps1' -Arguments @('-Action', 'Remove') } `
        -Option2Label 'Restore all policy settings (from backup files)' `
        -Option2Action { Invoke-ScriptFile -RelativePath 'Security\GroupPolicy.ps1' -Arguments @('-Action', 'Restore') }
}
