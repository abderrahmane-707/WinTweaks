param (
    [Parameter(Position = 0)]
    [string]$LogPath
)

. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

$script:HadError = $false

# One failing query must not kill the whole report
function Get-CimSafe([string]$Class) {
    try {
        Get-CimInstance -ClassName $Class -ErrorAction Stop
    }
    catch {
        $script:HadError = $true
        Write-ConsoleLog $LogPath "  [!] $Class query failed: $($_.Exception.Message)"
        $null
    }
}

Write-ConsoleLog $LogPath 'System Information:'

$os    = Get-CimSafe Win32_OperatingSystem
$cs    = Get-CimSafe Win32_ComputerSystem
$procs = @(Get-CimSafe Win32_Processor | Where-Object { $_ })
$bios  = Get-CimSafe Win32_BIOS
$tz    = Get-CimSafe Win32_TimeZone

# Build revision (UBR) and feature version are only in the registry
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
$osVersion = if ($cv -and $null -ne $cv.UBR) { "$($os.Version).$($cv.UBR)" } else { $os.Version }
if ($cv.DisplayVersion) { $osVersion += " ($($cv.DisplayVersion))" }

$uptime = if ($os.LastBootUpTime) { (Get-Date) - $os.LastBootUpTime } else { $null }
$uptimeText = if ($uptime) { '{0}d {1}h {2}m' -f $uptime.Days, $uptime.Hours, $uptime.Minutes } else { 'n/a' }

$domain = if ($cs.PartOfDomain) { "Domain: $($cs.Domain)" } else { "Workgroup: $($cs.Workgroup)" }

# Memory section intentionally omitted
Write-Field 'Host Name'             $cs.Name  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'Domain / Workgroup'    $domain  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'OS Name'               $os.Caption  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'OS Version'            $osVersion  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'OS Architecture'       $os.OSArchitecture  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'OS Manufacturer'       $os.Manufacturer  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'Registered Owner'      $os.RegisteredUser  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'Product ID'            $os.SerialNumber  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'Original Install Date' (Format-Date $os.InstallDate -Format 'yyyy-MM-dd HH:mm:ss' -EmptyValue 'n/a')  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'System Boot Time'      (Format-Date $os.LastBootUpTime -Format 'yyyy-MM-dd HH:mm:ss' -EmptyValue 'n/a')  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'Uptime'                $uptimeText  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'System Manufacturer'   $cs.Manufacturer  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'System Model'          $cs.Model  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'System Type'           $cs.SystemType  -LabelWidth 26 -LogFile $LogPath -NullAsNA

for ($i = 0; $i -lt $procs.Count; $i++) {
    $p = $procs[$i]
    Write-Field "Processor $($i + 1)" ('{0} ({1} cores / {2} threads)' -f "$($p.Name)".Trim(), $p.NumberOfCores, $p.NumberOfLogicalProcessors)  -LabelWidth 26 -LogFile $LogPath -NullAsNA
}

Write-Field 'BIOS Version'          $bios.SMBIOSBIOSVersion  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'BIOS Date'             (Format-Date $bios.ReleaseDate -Format 'yyyy-MM-dd HH:mm:ss' -EmptyValue 'n/a')  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'System Directory'      $os.SystemDirectory  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'System Locale'         (Get-WinSystemLocale).Name  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'UI Languages'          ($os.MUILanguages -join ', ')  -LabelWidth 26 -LogFile $LogPath -NullAsNA
Write-Field 'Time Zone'             $tz.Description  -LabelWidth 26 -LogFile $LogPath -NullAsNA

if ($script:HadError) { exit 1 }
