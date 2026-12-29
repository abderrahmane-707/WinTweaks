# Default Services action
function Invoke-ServicesDefault {
    Invoke-ScriptFile -RelativePath 'Performance\ServiceProfile.ps1' -Arguments @(
        '-FileName', 'DefaultServices.txt',
        '-Message', 'Restoring Windows services to default startup',
        '-LogName', 'DefaultServices'
    )
}
