# DNS Server Test action
function Invoke-DnsServerTest {
    Clear-Host
    Invoke-ScriptFile -RelativePath 'Network\DNSTest.ps1'
    Complete-Operation
}
