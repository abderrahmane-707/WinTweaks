# DNS provider definitions (dot-sourced by the main script)
$script:DnsProviders = @(
    @{ Label = 'Google Public';     Name = 'Google Public DNS';     V4 = '8.8.8.8',        '8.8.4.4';         V6 = '2001:4860:4860::8888', '2001:4860:4860::8844' }
    @{ Label = 'Cloudflare';        Name = 'Cloudflare DNS';        V4 = '1.1.1.1',        '1.0.0.1';         V6 = '2606:4700:4700::1111', '2606:4700:4700::1001' }
    @{ Label = 'Cloudflare Family'; Name = 'Cloudflare Family DNS'; V4 = '1.1.1.3',        '1.0.0.3';         V6 = '2606:4700:4700::1113', '2606:4700:4700::1003' }
    @{ Label = 'AdGuard';           Name = 'AdGuard DNS';           V4 = '94.140.14.14',   '94.140.15.15';    V6 = '2a10:50c0::ad1:ff',    '2a10:50c0::ad2:ff' }
    @{ Label = 'Clean Browsing';    Name = 'Clean Browsing DNS';    V4 = '185.228.168.168', '185.228.169.168'; V6 = '2a0d:2a00:1::',        '2a0d:2a00:2::' }
    @{ Label = 'Quad9';             Name = 'Quad9 DNS';             V4 = '9.9.9.9',        '149.112.112.112'; V6 = '2620:fe::fe',          '2620:fe::9' }
    @{ Label = 'OpenDNS';           Name = 'OpenDNS';               V4 = '208.67.222.222', '208.67.220.220';  V6 = '2620:119:35::35',     '2620:119:53::53' }
)
