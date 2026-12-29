# DNS Server submenu
function Invoke-DnsMenu {
    $items = @()
    foreach ($provider in $script:DnsProviders) {
        $items += New-MenuItem -Label $provider.Label -Action { param($p) Invoke-DnsSetProvider -Provider $p } -Argument $provider
    }
    $items += New-MenuItem 'Default' { Invoke-DnsDefault }
    $items += New-MenuItem 'DNS Server Test' { Invoke-DnsServerTest }
    $items += New-MenuItem 'DNS Status' { Invoke-DnsStatus }
    Invoke-Menu -Title 'DNS Server' -Items $items
}
