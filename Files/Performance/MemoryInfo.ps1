param (
    [Parameter(Position = 0)]
    [string]$LogPath
)

. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

$ci = [System.Globalization.CultureInfo]::InvariantCulture

# Memory type per SMBIOS specification
function Get-MemoryTypeText {
    param ($Module)
    $map = @{
        18 = 'DDR';   19 = 'DDR2'; 20 = 'DDR2 FB-DIMM'; 24 = 'DDR3'; 26 = 'DDR4'
        27 = 'LPDDR'; 28 = 'LPDDR2'; 29 = 'LPDDR3'; 30 = 'LPDDR4'
        34 = 'DDR5';  35 = 'LPDDR5'
    }
    $code = [int]$Module.SMBIOSMemoryType
    if ($map.ContainsKey($code)) { return $map[$code] }
    if ($code -in 0, 1, 2) { return 'Unknown' }
    return "Code $code"
}

function Get-FormFactorText {
    param ($Code)
    $map = @{
        7  = 'SIMM';           8  = 'DIMM (Desktop)'; 11 = 'RIMM'
        12 = 'SODIMM (Laptop)'; 13 = 'SRIMM';         21 = 'BGA (soldered)'
    }
    $c = [int]$Code
    if ($map.ContainsKey($c)) { return $map[$c] }
    if ($c -in 0, 1, 2) { return 'Unknown' }
    return "Code $c"
}

# Translate JEDEC code to vendor name. The list is partial; the original code is always shown for verification.
function Get-ManufacturerText {
    param ($Raw)
    $clean = Convert-CleanString $Raw
    if (-not $clean) { return 'N/A' }

    if ($clean -match '^([0-9A-Fa-f]{4})(0{0,8})$') {
        $code  = $Matches[1].ToUpper()
        $names = @{
            '80CE' = 'Samsung';   '80AD' = 'SK Hynix'; '802C' = 'Micron'
            '859B' = 'Crucial';   '029E' = 'Corsair';  '04CB' = 'A-DATA'
            '0198' = 'Kingston';  '9801' = 'Kingston'
        }
        if ($names.ContainsKey($code)) { return "$($names[$code]) ($code)" }
        return "Unknown vendor code ($code)"
    }
    return $clean
}

function Get-EccText {
    param ($Code)
    switch ([int]$Code) {
        3 { 'None' }
        4 { 'Parity' }
        5 { 'Single-bit ECC' }
        6 { 'Multi-bit ECC' }
        7 { 'CRC' }
        default { 'Unknown' }
    }
}

# Channel from the slot name or Bank; returns $null if the firmware does not expose it
function Get-ChannelId {
    param ($Module)
    foreach ($text in @("$($Module.DeviceLocator)", "$($Module.BankLabel)")) {
        if ($text -match '(?i)(?:controller[\s_-]*(\d+)[\s_-]*)?channel[\s_-]*([A-D0-9])\b') {
            $id = $Matches[2].ToUpper()
            if ($Matches[1]) { $id = "C$($Matches[1])-$id" }
            return $id
        }
    }
    return $null
}

# Rank from the Attributes field (bits 0-3)
function Get-RankText {
    param ($Module)
    if ($null -eq $Module.Attributes) { return 'N/A' }
    switch ([int]$Module.Attributes -band 0xF) {
        1 { 'Single-rank' }
        2 { 'Dual-rank' }
        4 { 'Quad-rank' }
        8 { 'Octal-rank' }
        default { 'Unknown' }
    }
}

#  Data collection (each query in its own try block)
$os = $null; $cs = $null; $modules = @(); $array = $null; $pageFiles = @(); $pageSettings = @()

try { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop }
catch { Write-ConsoleLog $LogPath "Error querying operating system memory counters: $($_.Exception.Message)" }

try { $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop }
catch { Write-ConsoleLog $LogPath "Error querying computer system: $($_.Exception.Message)" }

try { $modules = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop | Sort-Object DeviceLocator) }
catch { Write-ConsoleLog $LogPath "Error querying physical memory modules: $($_.Exception.Message)" }

try {
    $arrays = @(Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction Stop)
    $array  = $arrays | Where-Object { $_.Use -eq 3 } | Select-Object -First 1   # 3 = System Memory
    if (-not $array) { $array = $arrays | Select-Object -First 1 }
} catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }

try { $pageFiles    = @(Get-CimInstance Win32_PageFileUsage   -ErrorAction Stop) } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
try { $pageSettings = @(Get-CimInstance Win32_PageFileSetting -ErrorAction Stop) } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }

$installedBytes = 0.0
if ($modules.Count -gt 0) {
    $installedBytes = [double](($modules | Measure-Object -Property Capacity -Sum).Sum)
}

$totalBytes = 0.0

#  Overview
Write-ConsoleLog $LogPath "Memory Information:"
if ($os -and $cs -and $cs.TotalPhysicalMemory -gt 0) {
    $totalBytes = [double]$cs.TotalPhysicalMemory
    $freeBytes  = [double]$os.FreePhysicalMemory * 1KB
    $usedBytes  = $totalBytes - $freeBytes
    $usagePct   = [math]::Round($usedBytes / $totalBytes * 100, 1)

    if ($installedBytes -gt 0) {
        Write-Field 'Installed (modules)' (Format-Size $installedBytes -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    }
    Write-Field 'Usable by Windows' (Format-Size $totalBytes -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    if ($installedBytes -gt $totalBytes) {
        $reserved = $installedBytes - $totalBytes
        Write-Field 'Hardware Reserved' "$([math]::Round($reserved / 1MB, 0)) MB (integrated graphics, firmware, etc.)"  -LabelWidth 24 -LogFile $LogPath
    }
    Write-Field 'Used Memory'      (Format-Size $usedBytes -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Available Memory' (Format-Size $freeBytes -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Memory Usage'     "$($usagePct.ToString('F1', $ci))%"  -LabelWidth 24 -LogFile $LogPath
} else {
    Write-ConsoleLog $LogPath "  Memory counters are not available."
}

#  Modules
Write-ConsoleLog $LogPath ""
Write-ConsoleLog $LogPath "Memory Modules:"
if ($modules.Count -gt 0) {
    foreach ($module in $modules) {
        $rated  = if ($module.Speed) { [int]$module.Speed } else { $null }
        $actual = if ($module.ConfiguredClockSpeed) { [int]$module.ConfiguredClockSpeed } else { $null }
        $volt   = if ($module.ConfiguredVoltage -and $module.ConfiguredVoltage -gt 0) {
            "$(([double]$module.ConfiguredVoltage / 1000).ToString('F2', $ci)) V"
        } else { 'N/A' }
        $voltRange = if ($module.MinVoltage -gt 0 -and $module.MaxVoltage -gt 0) {
            "$(([double]$module.MinVoltage / 1000).ToString('F2', $ci)) V / $(([double]$module.MaxVoltage / 1000).ToString('F2', $ci)) V"
        } else { 'N/A' }
        $widthText = if ($module.DataWidth -and $module.TotalWidth) { "$($module.DataWidth) / $($module.TotalWidth) bits" } else { 'N/A' }
        $eccActual = if ($module.DataWidth -and $module.TotalWidth) {
            if ([int]$module.TotalWidth -gt [int]$module.DataWidth) { 'Yes (ECC)' } else { 'No' }
        } else { 'N/A' }
        $chan = Get-ChannelId $module

        $slotName = Get-Value (Convert-CleanString $module.DeviceLocator) -PreserveWhitespace
        Write-ConsoleLog $LogPath "  Slot ${slotName}:"
        Write-Field 'Bank'           (Get-Value (Convert-CleanString $module.BankLabel) -PreserveWhitespace) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Channel'        $(if ($chan) { $chan } else { 'Unknown' }) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Manufacturer'   (Get-ManufacturerText $module.Manufacturer) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Part Number'    (Get-Value (Convert-CleanString $module.PartNumber) -PreserveWhitespace) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Serial Number'  (Get-Value (Convert-CleanString $module.SerialNumber) -PreserveWhitespace) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Capacity'       (Format-Size $module.Capacity -Style Binary) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Type'           (Get-MemoryTypeText $module) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Form Factor'    (Get-FormFactorText $module.FormFactor) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Rank'           (Get-RankText $module) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Data / Total Width' $widthText 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'ECC (actual)'   $eccActual 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Rated Speed'    $(if ($rated) { "$rated MT/s" } else { 'N/A' }) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Running Speed'  $(if ($actual) { "$actual MT/s" } else { 'N/A' }) 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Voltage'        $volt 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Min / Max Voltage' $voltRange 4 -LabelWidth 24 -LogFile $LogPath

        if ($rated -and $actual -and $actual -lt $rated) {
            Write-ConsoleLog $LogPath "    Note: running below rated speed; XMP/DOCP may be disabled in BIOS."
        }
        Write-ConsoleLog $LogPath ""
    }
} else {
    Write-ConsoleLog $LogPath "  No memory module information available"
	Write-ConsoleLog $LogPath ""
}

#  Current usage breakdown (performance counters via CIM, independent of Windows language)
Write-ConsoleLog $LogPath "Memory Usage Breakdown:"
try {
    $null = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -ErrorAction Stop
    Start-Sleep -Seconds 1     # Second sample to compute rates (Hard Faults)
    $perf = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -ErrorAction Stop

    $standby = [double]$perf.StandbyCacheNormalPriorityBytes + [double]$perf.StandbyCacheReserveBytes + [double]$perf.StandbyCacheCoreBytes
    if ($totalBytes -gt 0) {
        Write-Field 'In Use (excl. cache)' (Format-Size ($totalBytes - [double]$perf.AvailableBytes) -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    }
    Write-Field 'Available'          (Format-Size ([double]$perf.AvailableBytes) -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Cached (system)'    (Format-Size ([double]$perf.CacheBytes) -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Standby'            (Format-Size $standby -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Modified'           (Format-Size ([double]$perf.ModifiedPageListBytes) -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Free (zeroed)'      (Format-Size ([double]$perf.FreeAndZeroPageListBytes) -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Paged Pool'         (Format-Size ([double]$perf.PoolPagedBytes) -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Non-Paged Pool'     (Format-Size ([double]$perf.PoolNonpagedBytes) -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Hard Faults (Pages/s)' ([double]$perf.PagesInputPersec).ToString('F0', $ci)  -LabelWidth 24 -LogFile $LogPath
} catch {
    Write-ConsoleLog $LogPath "  Performance counters are not available: $($_.Exception.Message)"
}

# Memory compression
try {
    $mm = Get-MMAgent -ErrorAction Stop
    Write-Field 'Memory Compression' $(if ($mm.MemoryCompression) { 'Enabled' } else { 'Disabled' })  -LabelWidth 24 -LogFile $LogPath
    $mc = Get-Process -Name 'Memory Compression' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($mc) { Write-Field 'Compressed Store' (Format-Size ([double]$mc.WorkingSet64) -Style Binary)  -LabelWidth 24 -LogFile $LogPath }
} catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }

# Slots and error correction type (Max Supported removed)
if ($array) {
    Write-ConsoleLog $LogPath ""
    Write-ConsoleLog $LogPath "Motherboard Memory Capabilities:"
    $slotsTotal = [int]$array.MemoryDevices
    $slotsUsed  = $modules.Count
    if ($slotsTotal -gt 0) {
        Write-Field 'Slots (used / total)' "$slotsUsed / $slotsTotal"  -LabelWidth 24 -LogFile $LogPath
    }
    Write-Field 'Error Correction' (Get-EccText $array.MemoryErrorCorrection)  -LabelWidth 24 -LogFile $LogPath
}

#  Virtual memory and page file
Write-ConsoleLog $LogPath ""
Write-ConsoleLog $LogPath "Commit Memory (RAM + Page File):"
if ($os) {
    $commitLimit = [double]$os.TotalVirtualMemorySize * 1KB
    $commitFree  = [double]$os.FreeVirtualMemory * 1KB
    $commitUsed  = $commitLimit - $commitFree

    Write-Field 'Commit Limit'     (Format-Size $commitLimit -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Commit Used'      (Format-Size $commitUsed -Style Binary)  -LabelWidth 24 -LogFile $LogPath
    Write-Field 'Commit Available' (Format-Size $commitFree -Style Binary)  -LabelWidth 24 -LogFile $LogPath

    if ($commitLimit -gt 0) {
        $commitPct = [math]::Round($commitUsed / $commitLimit * 100, 1)
        Write-Field 'Commit Usage' "$($commitPct.ToString('F1', $ci))%"  -LabelWidth 24 -LogFile $LogPath
    }
} else {
    Write-ConsoleLog $LogPath "  Commit counters are not available."
}

Write-ConsoleLog $LogPath ""
Write-ConsoleLog $LogPath "Page File:"
if ($cs) {
    Write-Field 'Managed Automatically' $(if ($cs.AutomaticManagedPagefile) { 'Yes' } else { 'No' })  -LabelWidth 24 -LogFile $LogPath
}
if ($pageFiles.Count -gt 0) {
    foreach ($pf in $pageFiles) {
        Write-ConsoleLog $LogPath "  $($pf.Name)"
        Write-Field 'Allocated' "$($pf.AllocatedBaseSize) MB" 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Current Usage' "$($pf.CurrentUsage) MB" 4 -LabelWidth 24 -LogFile $LogPath
        Write-Field 'Peak Usage' "$($pf.PeakUsage) MB" 4 -LabelWidth 24 -LogFile $LogPath

        $setting = $pageSettings | Where-Object { $_.Name -eq $pf.Name } | Select-Object -First 1
        if ($setting) {
            Write-Field 'Configured Initial/Max' "$($setting.InitialSize) MB / $($setting.MaximumSize) MB" 4 -LabelWidth 24 -LogFile $LogPath
        }
    }
} else {
    Write-ConsoleLog $LogPath "  No page file configured."
}
