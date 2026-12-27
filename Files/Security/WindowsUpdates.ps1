param(
    [Parameter(Mandatory)]
    [ValidateSet('Disable', 'Enable', 'Reset')]
    [string]$Action
)

# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')
. (Join-Path $PSScriptRoot '..\Common\Cleanup.ps1')
. (Join-Path $PSScriptRoot '..\Common\Security.ps1')

function Disable-WindowsUpdates {
    $log = New-LogSession -Category 'Security' -Name 'DisableUpdates'
    if (-not $log) { return }
    $names = 'BITS', 'UsoSvc', 'wuauserv'
    Write-Host
    Write-Host 'Disabling Windows Updates via registry'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\DisableUpdates.reg') -LogFile $log
    Write-Host 'Disabling Windows Update services'
    Set-ServiceStartupLog -Names $names -StartMode 'disabled' -LogFile $log
    Write-Host 'Stopping Windows Update services'
    Invoke-ServiceControl -Action Stop -Names $names -LogFile $log
    Remove-FolderLogged -Message 'Deleting SoftwareDistribution folder' -Path (Join-Path $env:SystemRoot 'SoftwareDistribution') -LogFile $log
    Remove-FileLogged   -Message 'Deleting Windows Update log file'     -Path (Join-Path $env:SystemRoot 'WindowsUpdate.log')    -LogFile $log
    Complete-Operation -LogFile $log
}

function Enable-WindowsUpdates {
    $log = New-LogSession -Category 'Security' -Name 'DefaultUpdates'
    if (-not $log) { return }
    Write-Host
    Write-Host 'Restoring default Windows Update registry settings'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\DefaultUpdates.reg') -LogFile $log
    Write-Host 'Restoring Windows Update services to default startup'
    Set-ServiceStartupLog -Names 'UsoSvc' -StartMode 'delayed-auto' -LogFile $log
    Set-ServiceStartupLog -Names 'BITS', 'wuauserv' -StartMode 'demand' -LogFile $log
    Complete-Operation -LogFile $log
}

function Reset-WindowsUpdates {
    if (-not (Confirm-Action 'WARNING: This will purge all Windows Update data and reset security policies')) { return }
    $log = New-LogSession -Category 'Security' -Name 'ResetUpdates'
    if (-not $log) { return }
    $system32 = Join-Path $env:SystemRoot 'System32'
    Write-Host
    Write-Host 'Resetting Windows Update registry keys to default'
    $null = Import-RegFile -Path (Join-Path $script:Root 'Files\Security\ResetUpdates.reg') -LogFile $log
    Write-Host 'Stopping Windows Update services'
    Invoke-ServiceControl -Action Stop -LogFile $log `
        -Names 'BITS', 'CryptSvc', 'DoSvc', 'UsoSvc', 'WaaSMedicSvc', 'wuauserv', 'WinHttpAutoProxySvc'
    Remove-FolderLogged -Message 'Deleting SoftwareDistribution folder' -Path (Join-Path $env:SystemRoot 'SoftwareDistribution') -LogFile $log
    Remove-FolderLogged -Message 'Deleting Catroot2 folder' -Path (Join-Path $system32 'catroot2') -LogFile $log
    Remove-FileLogged   -Message 'Clearing BITS queue manager data files' `
        -Path (Join-Path $env:ALLUSERSPROFILE 'Microsoft\Network\Downloader\qmgr*.dat') -LogFile $log
    Remove-FileLogged   -Message 'Deleting Windows Update log file' -Path (Join-Path $env:SystemRoot 'WindowsUpdate.log') -LogFile $log
    Write-Host 'Resetting security descriptors for BITS and wuauserv services'
    $sddl = 'D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWLOCRRC;;;AU)(A;;CCLCSWRPWPDTLOCRRC;;;PU)'
    foreach ($svc in 'bits', 'wuauserv') {
        $null = Invoke-NativeLogged -FilePath 'sc.exe' -Arguments @('sdset', $svc, $sddl) -LogFile $log
    }
    Write-Host 'Re-registering critical system libraries'
    $dlls = 'atl.dll', 'urlmon.dll', 'mshtml.dll', 'shdocvw.dll', 'browseui.dll', 'jscript.dll', 'vbscript.dll',
    'scrrun.dll', 'msxml.dll', 'msxml3.dll', 'msxml6.dll', 'actxprxy.dll', 'softpub.dll', 'wintrust.dll',
    'dssenh.dll', 'rsaenh.dll', 'gpkcsp.dll', 'sccbase.dll', 'slbcsp.dll', 'cryptdlg.dll', 'oleaut32.dll',
    'ole32.dll', 'shell32.dll', 'initpki.dll', 'wuapi.dll', 'wuaueng.dll', 'wups.dll', 'wups2.dll',
    'qmgr.dll', 'qmgrprxy.dll', 'wucltux.dll', 'muweb.dll'
    foreach ($dll in $dlls) {
        $path = Join-Path $system32 $dll
        if (Test-Path -LiteralPath $path) {
            $null = Invoke-NativeLogged -FilePath 'regsvr32.exe' -Arguments @('/s', $path) -LogFile $log
        }
    }
    $null = Invoke-SecurityBaseline -InfFile (Join-Path $env:SystemRoot 'inf\defltbase.inf') `
        -Message 'Applying default security policy baseline' `
        -FailMessage 'Failed to apply default security policy baseline' -LogFile $log
    Write-Host 'Clearing all BITS download jobs'
    try { Get-BitsTransfer -AllUsers -ErrorAction Stop | Remove-BitsTransfer -ErrorAction Stop }
    catch { Write-Log $log "[FAILED]: BITS jobs : $($_.Exception.Message)" }
    Write-Host 'Restoring Windows Update services to default startup'
    Set-ServiceStartupLog -Names 'CryptSvc' -StartMode 'auto' -LogFile $log
    Set-ServiceStartupLog -Names 'UsoSvc', 'DoSvc' -StartMode 'delayed-auto' -LogFile $log
    Set-ServiceStartupLog -Names 'BITS', 'WaaSMedicSvc', 'wuauserv', 'WinHttpAutoProxySvc' -StartMode 'demand' -LogFile $log
    Write-Host 'Resetting TCP/IP stack, Winsock, and proxies'
    $null = Invoke-NativeLogged -FilePath 'netsh.exe' -Arguments @('int', 'ip', 'reset')            -LogFile $log
    $null = Invoke-NativeLogged -FilePath 'netsh.exe' -Arguments @('winsock', 'reset')              -LogFile $log
    $null = Invoke-NativeLogged -FilePath 'netsh.exe' -Arguments @('winhttp', 'reset', 'proxy')     -LogFile $log
    Clear-DnsResolverCache -LogFile $log
    $null = Invoke-NativeLogged -Message 'Releasing IP addresses' -FilePath 'ipconfig.exe' -Arguments @('/release') -LogFile $log
    $null = Invoke-NativeLogged -Message 'Renewing IP addresses'  -FilePath 'ipconfig.exe' -Arguments @('/renew')   -LogFile $log
    Write-Host 'Registering DNS name'
    try { Register-DnsClient -ErrorAction Stop }
    catch { Write-Log $log "[FAILED]: DNS registration : $($_.Exception.Message)" }
    Request-Restart
    Complete-Operation -LogFile $log
}

try {
    switch ($Action) {
        'Disable' { Disable-WindowsUpdates }
        'Enable'  { Enable-WindowsUpdates }
        'Reset'   { Reset-WindowsUpdates }
    }
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
