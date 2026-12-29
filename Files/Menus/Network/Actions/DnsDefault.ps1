# Default DNS action (restore automatic DNS via DHCP)
function Invoke-DnsDefault {
    Clear-Host
    Invoke-ScriptFile -RelativePath 'Network\SetDHCP.ps1'
    Complete-Operation
}
