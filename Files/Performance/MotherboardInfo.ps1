param (
    [Parameter(Position = 0)]
    [string]$LogPath
)

. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

# Chassis type per SMBIOS
function Get-ChassisText {
    param ($Codes)
    if (-not $Codes) { return 'N/A' }
    $map = @{
        1 = 'Other'; 2 = 'Unknown'; 3 = 'Desktop'; 4 = 'Low Profile Desktop'; 5 = 'Pizza Box'
        6 = 'Mini Tower'; 7 = 'Tower'; 8 = 'Portable'; 9 = 'Laptop'; 10 = 'Notebook'
        11 = 'Hand Held'; 12 = 'Docking Station'; 13 = 'All in One'; 14 = 'Sub Notebook'
        15 = 'Space-saving'; 16 = 'Lunch Box'; 17 = 'Main Server Chassis'; 23 = 'Rack Mount Chassis'
        24 = 'Sealed-case PC'; 30 = 'Tablet'; 31 = 'Convertible'; 32 = 'Detachable'
        33 = 'IoT Gateway'; 34 = 'Embedded PC'; 35 = 'Mini PC'; 36 = 'Stick PC'
    }
    $names = @($Codes | ForEach-Object {
        $c = [int]$_
        if ($map.ContainsKey($c)) { $map[$c] } else { "Code $c" }
    })
    return ($names -join ', ')
}

# Boot type: PEFirmwareType (1 = BIOS, 2 = UEFI) then SecureBoot key as fallback
function Get-FirmwareType {
    try {
        $t = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control' -Name PEFirmwareType -ErrorAction Stop).PEFirmwareType
        if ($t -eq 2) { return 'UEFI' }
        if ($t -eq 1) { return 'Legacy BIOS' }
    } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }

    # Fallback: kernel32!GetFirmwareType (Windows 8+): 1 = BIOS, 2 = UEFI
    try {
        if (-not ('FirmwareNative' -as [type])) {
            Add-Type -ErrorAction Stop -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class FirmwareNative {
    [DllImport("kernel32.dll")]
    public static extern bool GetFirmwareType(ref uint FirmwareType);
}
'@
        }
        $ft = [uint32]0
        if ([FirmwareNative]::GetFirmwareType([ref]$ft)) {
            if ($ft -eq 2) { return 'UEFI' }
            if ($ft -eq 1) { return 'Legacy BIOS' }
        }
    } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }

    if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State') { return 'UEFI' }
    return 'Unknown'
}

function Get-SecureBootStatus {
    param ([string]$FirmwareType)
    if ($FirmwareType -eq 'Legacy BIOS') { return 'Not supported (Legacy BIOS)' }
    try {
        $v = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -Name UEFISecureBootEnabled -ErrorAction Stop).UEFISecureBootEnabled
        if ($v -eq 1) { return 'Enabled' } else { return 'Disabled' }
    } catch {
        return 'Not available'
    }
}

#  Data collection (each query in its own try block)
$board = $null; $cs = $null; $csp = $null; $enc = $null; $bios = $null; $cpu = $null

try { $board = Get-CimInstance Win32_BaseBoard -ErrorAction Stop | Select-Object -First 1 }
catch { Write-ConsoleLog $LogPath "Error accessing motherboard information: $($_.Exception.Message)" }

try { $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop }
catch { Write-ConsoleLog $LogPath "Error accessing computer system information: $($_.Exception.Message)" }

try { $csp = Get-CimInstance Win32_ComputerSystemProduct -ErrorAction Stop | Select-Object -First 1 } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
try { $enc = Get-CimInstance Win32_SystemEnclosure -ErrorAction Stop | Select-Object -First 1 } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }

try { $bios = Get-CimInstance Win32_BIOS -ErrorAction Stop | Select-Object -First 1 }
catch { Write-ConsoleLog $LogPath "Error accessing BIOS information: $($_.Exception.Message)" }

try { $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1 } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }

#  System identity
Write-ConsoleLog $LogPath "System Identity:"
if ($cs) {
    Write-Field 'Manufacturer'    (Get-Value $cs.Manufacturer -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'Model'           (Get-Value $cs.Model -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'Family'          (Get-Value $cs.SystemFamily -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'SKU Number'      (Get-Value $cs.SystemSKUNumber -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
} else {
    Write-ConsoleLog $LogPath "  No computer system information found."
}
if ($csp) {
    Write-Field 'Version'         (Get-Value $csp.Version -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'System Serial'   (Get-Value $csp.IdentifyingNumber -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'UUID'            (Get-Value $csp.UUID -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
}
if ($enc) {
    Write-Field 'Chassis Type'    (Get-ChassisText $enc.ChassisTypes)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'Asset Tag'       (Get-Value $enc.SMBIOSAssetTag -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
}

#  Motherboard
Write-ConsoleLog $LogPath ""
Write-ConsoleLog $LogPath "Motherboard Information:"
if ($board) {
    Write-Field 'Manufacturer'    (Get-Value $board.Manufacturer -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'Product/Model'   (Get-Value $board.Product -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'Version'         (Get-Value $board.Version -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'Board Serial'    (Get-Value $board.SerialNumber -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath

    # Semi-static logical properties are combined into one line (only enabled ones)
    $flags = @()
    if ($board.HostingBoard)          { $flags += 'Hosting Board' }
    if ($board.HotSwappable)          { $flags += 'Hot Swappable' }
    if ($board.Removable)             { $flags += 'Removable' }
    if ($board.Replaceable)           { $flags += 'Replaceable' }
    if ($board.RequiresDaughterBoard) { $flags += 'Requires Daughter Board' }
    Write-Field 'Board Properties' $(if ($flags.Count -gt 0) { $flags -join ', ' } else { '-' })  -LabelWidth 28 -LogFile $LogPath
} else {
    Write-ConsoleLog $LogPath "  No motherboard information found."
}

#  Firmware (BIOS/UEFI)
Write-ConsoleLog $LogPath ""
Write-ConsoleLog $LogPath "Firmware/BIOS Information:"
$firmwareType = Get-FirmwareType
$secureBoot   = Get-SecureBootStatus $firmwareType
Write-Field 'Firmware Type' $firmwareType  -LabelWidth 28 -LogFile $LogPath
Write-Field 'Secure Boot'   $secureBoot  -LabelWidth 28 -LogFile $LogPath

if ($bios) {
    Write-Field 'BIOS Manufacturer' (Get-Value $bios.Manufacturer -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath
    Write-Field 'BIOS Name'         (Get-Value $bios.Name -CleanPreset Motherboard)  -LabelWidth 28 -LogFile $LogPath

    # SMBIOSBIOSVersion is the version as shown in the BIOS screen, and may differ from Version
    $smbiosBiosVer = Get-Value $bios.SMBIOSBIOSVersion -CleanPreset Motherboard
    $biosVer       = Get-Value $bios.Version -CleanPreset Motherboard
    Write-Field 'BIOS Version' $smbiosBiosVer  -LabelWidth 28 -LogFile $LogPath
    if ($biosVer -ne 'N/A' -and $biosVer -ne $smbiosBiosVer) {
        Write-Field 'BIOS Version (WMI)' $biosVer  -LabelWidth 28 -LogFile $LogPath
    }

    $date = if ($bios.ReleaseDate -is [datetime]) { $bios.ReleaseDate.ToString('yyyy-MM-dd') } else { 'N/A' }
    Write-Field 'BIOS Release Date' $date  -LabelWidth 28 -LogFile $LogPath

    # BIOS serial number is shown only if it differs from the system serial
    $biosSerial = Convert-CleanString $bios.SerialNumber -Preset Motherboard
    $sysSerial  = if ($csp) { Convert-CleanString $csp.IdentifyingNumber -Preset Motherboard } else { $null }
    if ($biosSerial -and $biosSerial -ne $sysSerial) {
        Write-Field 'BIOS Serial' $biosSerial  -LabelWidth 28 -LogFile $LogPath
    }

    if ($null -ne $bios.SMBIOSMajorVersion) {
        Write-Field 'SMBIOS Version' "$($bios.SMBIOSMajorVersion).$($bios.SMBIOSMinorVersion)"  -LabelWidth 28 -LogFile $LogPath
    }

    # Embedded controller version (255 means not supported)
    if ($null -ne $bios.EmbeddedControllerMajorVersion -and $bios.EmbeddedControllerMajorVersion -ne 255) {
        Write-Field 'Embedded Controller' "$($bios.EmbeddedControllerMajorVersion).$($bios.EmbeddedControllerMinorVersion)"  -LabelWidth 28 -LogFile $LogPath
    }
} else {
    Write-ConsoleLog $LogPath "  No BIOS information found."
}

#  Readiness: virtualization and TPM
Write-ConsoleLog $LogPath ""
Write-ConsoleLog $LogPath "Platform Readiness:"

if ($cpu) {
    Write-Field 'Virtualization (firmware)' $(if ($cpu.VirtualizationFirmwareEnabled) { 'Enabled' } else { 'Disabled / not reported' })  -LabelWidth 28 -LogFile $LogPath
}
if ($cs -and $null -ne $cs.HypervisorPresent) {
    Write-Field 'Hypervisor Active' $(if ($cs.HypervisorPresent) { 'Yes' } else { 'No' })  -LabelWidth 28 -LogFile $LogPath
}

# TPM
$tpmText = 'Not detected'
try {
    $tpm = Get-CimInstance -Namespace 'root\cimv2\Security\MicrosoftTpm' -ClassName Win32_Tpm -ErrorAction Stop | Select-Object -First 1
    if ($tpm) {
        $spec = ("$($tpm.SpecVersion)" -split ',')[0].Trim()
        $tpmText = "Present, spec $spec"
    }
} catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
Write-Field 'TPM' $tpmText  -LabelWidth 28 -LogFile $LogPath
