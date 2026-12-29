# DNS Status action
function Invoke-DnsStatus {
    Clear-Host
    Invoke-ScriptFile -RelativePath 'Network\DNSStatus.ps1'
    Complete-Operation
}
