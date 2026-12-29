# Change DNS to a selected provider
function Invoke-DnsSetProvider {
    param([Parameter(Mandatory)][hashtable]$Provider)
    $log = New-LogSession -Category 'Network' -Name 'DNS'
    if (-not $log) { return }
    Write-Host
    Write-Host "Setting $($Provider.Name) on all connected interfaces"
    Invoke-ScriptFile -RelativePath 'Network\SetDNS.ps1' -Arguments @(
        '-DnsIPv4Primary',   $Provider.V4[0],
        '-DnsIPv4Secondary', $Provider.V4[1],
        '-DnsIPv6Primary',   $Provider.V6[0],
        '-DnsIPv6Secondary', $Provider.V6[1],
        '-LogPath',          $log
    )
    Complete-Operation -LogFile $log
}
