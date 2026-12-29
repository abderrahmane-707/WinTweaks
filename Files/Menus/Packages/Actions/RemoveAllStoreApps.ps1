# Remove ALL Microsoft Store apps action
function Invoke-RemoveAllStoreApps {
    if (-not (Confirm-Action 'WARNING: This will remove ALL Microsoft Store apps')) { return }
    Invoke-ScriptFile -RelativePath 'Packages\Remove_All_MS.ps1'
    Complete-Operation
}
