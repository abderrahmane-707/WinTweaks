param (
    [Parameter(Position = 0)]
    [string]$LogPath
)

. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

# Return "N/A" for empty values
function Get-Value {
    param ($Value, [string]$Suffix = '')
    $text = "$Value".Trim()
    if ($null -eq $Value -or $text -eq '') { return 'N/A' }
    return "$text$Suffix"
}

# Convert driver date to readable text (supports DateTime or raw WMI string)
function Convert-DriverDate {
    param ($RawDate)
    if (-not $RawDate) { return $null }
    if ($RawDate -is [datetime]) { return $RawDate.ToString('yyyy-MM-dd') }
    try {
        return [System.Management.ManagementDateTimeConverter]::ToDateTime($RawDate).ToString('yyyy-MM-dd')
    } catch {
        return "$RawDate"
    }
}

# Convert a byte array (REG_BINARY) to UInt64 after padding to 8 bytes
function ConvertTo-UInt64Safe {
    param ($Value)
    if ($Value -is [byte[]]) {
        $padded = New-Object byte[] 8
        [Array]::Copy($Value, $padded, [Math]::Min($Value.Length, 8))
        return [BitConverter]::ToUInt64($padded, 0)
    }
    return [uint64][double]$Value
}

# Convert a registry string value (may be REG_BINARY) to text
function Convert-RegString {
    param ($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [byte[]]) {
        if ($Value.Length -ge 2 -and $Value[1] -eq 0) {
            $s = [System.Text.Encoding]::Unicode.GetString($Value)
        } else {
            $s = [System.Text.Encoding]::ASCII.GetString($Value)
        }
        return ($s -replace "`0", '').Trim()
    }
    return "$Value".Trim()
}

function Get-OptionalProperty {
    param ($Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    $prop = $Object.PSObject.Properties[$Name]
    if ($prop) { return $prop.Value }
    return $null
}

# Read a property from Get-PnpDeviceProperty without aborting the script on failure
function Get-PnpProp {
    param ([string]$InstanceId, [string]$Key)
    if (-not $InstanceId) { return $null }
    try {
        return (Get-PnpDeviceProperty -InstanceId $InstanceId -KeyName $Key -ErrorAction Stop).Data
    } catch {
        return $null
    }
}

# Determine the GPU type (integrated / discrete / virtual)
function Get-GpuType {
    param ($Name)
    if (-not $Name) { return 'Unknown' }
    if ($Name -match 'Microsoft Basic|Remote|Virtual|VMware|Hyper-V|Parsec|QXL|VirtualBox') { return 'Virtual/Generic' }
    if ($Name -match 'Intel.*Arc.*\bA\d{3}') { return 'Discrete' }
    if ($Name -match 'Intel.*(UHD|HD Graphics|Iris|Xe|Arc.*Graphics)|Radeon(\(TM\))?\s+(Graphics|Vega)|Radeon\s+\d{3}M\b|AMD Radeon\(TM\) Graphics') { return 'Integrated' }
    return 'Discrete'
}

# Translate the Device Manager error code
function Get-ErrorText {
    param ($Code)
    if ($null -eq $Code) { return 'N/A' }
    $map = @{
        0  = 'Working properly'
        1  = 'Device is not configured correctly'
        3  = 'Driver may be corrupted or system is low on memory'
        10 = 'Device cannot start'
        12 = 'Device cannot find enough free resources'
        14 = 'Device requires a restart'
        18 = 'Reinstall the drivers for this device'
        22 = 'Device is disabled'
        24 = 'Device is not present or not working properly'
        28 = 'Drivers are not installed'
        31 = 'Device is not working properly (cannot load drivers)'
        32 = 'Driver (service) is disabled'
        37 = 'Driver returned a failure from its initialization routine'
        39 = 'Driver may be corrupted or missing'
        41 = 'Windows loaded the driver but cannot find the device'
        43 = 'Windows stopped this device (reported problems)'
        45 = 'Device is not currently connected'
        48 = 'Driver blocked from starting (known compatibility issue)'
        52 = 'Windows cannot verify the digital signature of the driver'
    }
    $c = [int]$Code
    if ($map.ContainsKey($c)) { return "$c - $($map[$c])" }
    return "Error code $c"
}

# Vendor name from Vendor ID
function Get-VendorName {
    param ([string]$VendorId)
    switch ($VendorId) {
        '10DE' { 'NVIDIA' }
        '1002' { 'AMD' }
        '1022' { 'AMD' }
        '8086' { 'Intel' }
        '1414' { 'Microsoft' }
        '15AD' { 'VMware' }
        '80EE' { 'VirtualBox' }
        default { $null }
    }
}

# Fetch the GPU driver key from the Display Class (used for memory, VBIOS, etc.)
function Get-GpuRegistryProps {
    param ($Gpu)

    $classPath = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    try {
        $keys = Get-ChildItem -Path $classPath -ErrorAction Stop |
            Where-Object { $_.PSChildName -match '^\d{4}$' }
    } catch { return $null }

    $fallback = $null
    foreach ($key in $keys) {
        $props = Get-ItemProperty -Path $key.PSPath -ErrorAction SilentlyContinue
        if (-not $props) { continue }

        # 1) Most precise: DeviceInstanceID (available on modern Windows 10)
        if ($props.DeviceInstanceID -and $Gpu.PNPDeviceID -and
            $props.DeviceInstanceID -eq $Gpu.PNPDeviceID) {
            return $props
        }

        # 2) MatchingDeviceId within PNPDeviceID
        if (-not $fallback -and $props.MatchingDeviceId -and $Gpu.PNPDeviceID -and
            $Gpu.PNPDeviceID -like "*$($props.MatchingDeviceId)*") {
            $fallback = $props
        }

        # 3) Description matching (DriverDesc) as last resort
        if (-not $fallback -and $props.DriverDesc -and $Gpu.Name -and
            (Convert-RegString $props.DriverDesc) -eq $Gpu.Name) {
            $fallback = $props
        }
    }
    return $fallback
}

# Read the real dedicated video memory (64-bit), falling back to AdapterRAM
function Get-VideoMemoryMB {
    param ($Gpu, $RegProps, $DxDedicatedBytes)

    if ($RegProps) {
        $mem = $RegProps.'HardwareInformation.qwMemorySize'
        if ($null -eq $mem) { $mem = $RegProps.'HardwareInformation.MemorySize' }
        if ($mem) {
            try { return [math]::Round([double](ConvertTo-UInt64Safe $mem) / 1MB, 0) } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
        }
    }
    if ($DxDedicatedBytes -and [double]$DxDedicatedBytes -gt 0) {
        return [math]::Round([double]$DxDedicatedBytes / 1MB, 0)
    }
    if ($null -ne $Gpu.AdapterRAM -and $Gpu.AdapterRAM -gt 0) {
        return [math]::Round($Gpu.AdapterRAM / 1MB, 0)
    }
    return $null
}

# DirectX from the Registry
function Format-MemoryMB {
    param ($Bytes)
    if ($null -eq $Bytes -or [double]$Bytes -le 0) { return $null }
    return "$([math]::Round([double]$Bytes / 1MB, 0)) MB"
}

function ConvertTo-FeatureLevelText {
    param ($Value)
    if ($null -eq $Value) { return $null }
    $map = @{
        0x9100 = '9_1';  0x9200 = '9_2';  0x9300 = '9_3'
        0xa000 = '10_0'; 0xa100 = '10_1'
        0xb000 = '11_0'; 0xb100 = '11_1'
        0xc000 = '12_0'; 0xc100 = '12_1'; 0xc200 = '12_2'
    }
    $v = [int]$Value
    if ($map.ContainsKey($v)) { return $map[$v] }
    return ('0x{0:X}' -f $v)
}

function Get-DirectXAdapters {
    $list = @()
    try {
        $keys = Get-ChildItem -Path 'HKLM:\SOFTWARE\Microsoft\DirectX' -ErrorAction Stop
    } catch { return $list }

    foreach ($k in $keys) {
        $p = Get-ItemProperty -Path $k.PSPath -ErrorAction SilentlyContinue
        if (-not $p -or -not (Get-OptionalProperty $p 'Description')) { continue }
        $vendorId = Get-OptionalProperty $p 'VendorId'
        $deviceId = Get-OptionalProperty $p 'DeviceId'
        $list += [PSCustomObject]@{
            Description          = "$(Get-OptionalProperty $p 'Description')".Trim()
            VendorId             = if ($null -ne $vendorId) { '{0:X4}' -f [int]$vendorId } else { $null }
            DeviceId             = if ($null -ne $deviceId) { '{0:X4}' -f [int]$deviceId } else { $null }
            DedicatedVideoMemory = Get-OptionalProperty $p 'DedicatedVideoMemory'
            SharedSystemMemory   = Get-OptionalProperty $p 'SharedSystemMemory'
            MaxD3D12FeatureLevel = Get-OptionalProperty $p 'MaxD3D12FeatureLevel'
        }
    }
    return $list
}

# Presence of the DirectX 12 library (the actual supported version per GPU appears in Feature Level)
function Get-DirectXRuntimeInfo {
    $dll = Join-Path $env:windir 'System32\d3d12.dll'
    if (Test-Path $dll) {
        $v = $null
        # FileVersion has an additional tag like (WinBuild.160101.0800); take the number only
        try { $v = ((Get-Item $dll).VersionInfo.FileVersion -split '\s+')[0] } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
        return "DirectX 12 runtime installed ($v)"
    }
    if (Test-Path (Join-Path $env:windir 'System32\d3d11.dll')) { return 'DirectX 11 runtime only' }
    return 'Unknown'
}

# Legacy version from the registry (does not reflect DirectX 12, for comparison only)
function Get-DirectXRegistryVersion {
    try {
        $dx = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\DirectX' -ErrorAction Stop
        if ($dx.Version) { return $dx.Version }
    } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
    return 'Unknown'
}

# Hardware-Accelerated GPU Scheduling
function Get-HwSchedulingStatus {
    try {
        $v = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name 'HwSchMode' -ErrorAction Stop).HwSchMode
        switch ([int]$v) {
            2 { return 'Enabled' }
            1 { return 'Disabled' }
            default { return "Unknown ($v)" }
        }
    } catch {
        return 'Not supported / not configured'
    }
}

# Variable Refresh Rate (VRR) optimization for windowed games
function Get-VrrOptimizeStatus {
    try {
        $v = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' -Name 'DirectXUserGlobalSettings' -ErrorAction Stop).DirectXUserGlobalSettings
        if ($v -match 'VRROptimizeEnable=(\d)') {
            if ($Matches[1] -eq '1') { return 'Enabled' } else { return 'Disabled' }
        }
    } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
    return 'Not configured'
}

# Vulkan
function Get-VulkanInfo {
    $loader = Join-Path $env:windir 'System32\vulkan-1.dll'
    $info = [ordered]@{ LoaderPresent = (Test-Path $loader); LoaderVersion = $null; Drivers = @() }
    if ($info.LoaderPresent) {
        try { $info.LoaderVersion = (Get-Item $loader).VersionInfo.ProductVersion } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
    }
    foreach ($p in 'HKLM:\SOFTWARE\Khronos\Vulkan\Drivers', 'HKLM:\SOFTWARE\WOW6432Node\Khronos\Vulkan\Drivers') {
        try {
            $item = Get-Item -Path $p -ErrorAction Stop
            $info.Drivers += $item.GetValueNames()
        } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }
    }
    $info.Drivers = @($info.Drivers | Select-Object -Unique)
    return [PSCustomObject]$info
}

# OpenCL and CUDA
function Get-ComputeInfo {
    $sys32 = Join-Path $env:windir 'System32'
    $cudaDll   = Join-Path $sys32 'nvcuda.dll'
    $openclDll = Join-Path $sys32 'OpenCL.dll'

    $cudaVer = $null
    if (Test-Path $cudaDll) { try { $cudaVer = (Get-Item $cudaDll).VersionInfo.FileVersion } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" } }

    $oclVer = $null
    if (Test-Path $openclDll) { try { $oclVer = (Get-Item $openclDll).VersionInfo.FileVersion } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" } }

    $oclVendors = @()
    try {
        $oclVendors = @((Get-Item -Path 'HKLM:\SOFTWARE\Khronos\OpenCL\Vendors' -ErrorAction Stop).GetValueNames())
    } catch { Write-Verbose "Non-fatal error ignored: $($_.Exception.Message)" }

    [PSCustomObject]@{
        CudaAvailable    = (Test-Path $cudaDll)
        CudaDriverDll    = $cudaVer
        OpenCLAvailable  = (Test-Path $openclDll)
        OpenCLLoader     = $oclVer
        OpenCLVendors    = $oclVendors
    }
}

# Connected monitors
function ConvertTo-MonitorText {
    param ($Codes)
    if (-not $Codes) { return $null }
    return (-join ($Codes | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ })).Trim()
}

function Get-MonitorInfo {
    $list = @()
    try {
        $ids    = @(Get-CimInstance -Namespace 'root\wmi' -ClassName WmiMonitorID -ErrorAction Stop)
        $params = @(Get-CimInstance -Namespace 'root\wmi' -ClassName WmiMonitorBasicDisplayParams -ErrorAction SilentlyContinue)
    } catch {
        Write-ConsoleLog $LogPath "Unable to query WmiMonitorID: $($_.Exception.Message)"
        return @()
    }

    foreach ($m in $ids) {
        $p = $params | Where-Object { $_.InstanceName -eq $m.InstanceName } | Select-Object -First 1
        $sizeText = $null
        if ($p -and $p.MaxHorizontalImageSize -and $p.MaxVerticalImageSize) {
            $h = [double]$p.MaxHorizontalImageSize
            $v = [double]$p.MaxVerticalImageSize
            $diag = [math]::Round([math]::Sqrt($h * $h + $v * $v) / 2.54, 1)
            $sizeText = "$diag inch ($($p.MaxHorizontalImageSize) x $($p.MaxVerticalImageSize) cm)"
        }
        $list += [PSCustomObject]@{
            Name         = Get-Value $(
                $fn = ConvertTo-MonitorText $m.UserFriendlyName
                if ($fn) { $fn } else {
                    ('{0} {1} (generic name)' -f (ConvertTo-MonitorText $m.ManufacturerName), (ConvertTo-MonitorText $m.ProductCodeID)).Trim()
                }
            )
            Manufacturer = Get-Value (ConvertTo-MonitorText $m.ManufacturerName)
            ProductCode  = Get-Value (ConvertTo-MonitorText $m.ProductCodeID)
            Serial       = Get-Value (ConvertTo-MonitorText $m.SerialNumberID)
            YearOfManufacture = Get-Value $m.YearOfManufacture
            Size         = Get-Value $sizeText
            Active       = $m.Active
        }
    }
    return $list
}

# Collect GPU information
function Get-GPUInfo {
    param ($DxAdapters)

    try {
        $gpus = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop)
    } catch {
        Write-ConsoleLog $LogPath "Unable to query Win32_VideoController: $($_.Exception.Message)"
        return @()
    }

    try {
        $drivers = @(Get-CimInstance -ClassName Win32_PnPSignedDriver -Filter "DeviceClass = 'DISPLAY'" -ErrorAction Stop)
    } catch {
        Write-ConsoleLog $LogPath "Unable to query Win32_PnPSignedDriver: $($_.Exception.Message)"
        $drivers = @()
    }

    foreach ($g in $gpus) {
        $matchingDriver = $null

        if ($drivers.Count -gt 0) {
            # 1) Match by PNPDeviceID
            if ($g.PNPDeviceID) {
                $matchingDriver = $drivers |
                    Where-Object { $_.DeviceID -eq $g.PNPDeviceID } |
                    Select-Object -First 1
            }
            # 2) Match by name (independent, works even if PNPDeviceID is empty)
            if (-not $matchingDriver -and $g.Name) {
                $matchingDriver = $drivers |
                    Where-Object { $_.DeviceName -eq $g.Name } |
                    Select-Object -First 1
            }
        }

        $regProps   = Get-GpuRegistryProps $g
        $rawDate    = if ($matchingDriver -and $matchingDriver.DriverDate) { $matchingDriver.DriverDate } else { $g.DriverDate }
        $driverDate = Convert-DriverDate $rawDate

        # DirectX data from the registry (match by Vendor/Device then by name)
        $dx = $null
        if ($DxAdapters -and $DxAdapters.Count -gt 0) {
            if ($g.PNPDeviceID -match 'VEN_([0-9A-F]{4})&DEV_([0-9A-F]{4})') {
                $vid = $Matches[1]; $did = $Matches[2]
                $dx = $DxAdapters | Where-Object { $_.VendorId -eq $vid -and $_.DeviceId -eq $did } | Select-Object -First 1
            }
            if (-not $dx -and $g.Name) {
                $dx = $DxAdapters | Where-Object { $_.Description -eq $g.Name } | Select-Object -First 1
            }
        }

        $ramMB      = Get-VideoMemoryMB $g $regProps $(if ($dx) { $dx.DedicatedVideoMemory })

        # Vendor / Device ID
        $vendorId = $null; $deviceId = $null; $subsys = $null
        if ($g.PNPDeviceID -match 'VEN_([0-9A-F]{4})&DEV_([0-9A-F]{4})') {
            $vendorId = $Matches[1]; $deviceId = $Matches[2]
        }
        if ($g.PNPDeviceID -match 'SUBSYS_([0-9A-F]{8})') { $subsys = $Matches[1] }

        # Resolution and refresh rate (ignore inactive adapters)
        $isActive   = [bool]($g.CurrentHorizontalResolution -and $g.CurrentVerticalResolution)
        $currentRes = $null
        if ($isActive) { $currentRes = "$($g.CurrentHorizontalResolution) x $($g.CurrentVerticalResolution)" }

        $refresh = if ($g.CurrentRefreshRate) { "$($g.CurrentRefreshRate) Hz" } else { $null }
        $maxRefresh = if ($g.MaxRefreshRate) { "$($g.MaxRefreshRate) Hz" } else { $null }
        $bpp = if ($g.CurrentBitsPerPixel) { "$($g.CurrentBitsPerPixel) bit" } else { $null }

        # PCI location and install date
        $location    = Get-PnpProp $g.PNPDeviceID 'DEVPKEY_Device_LocationInfo'
        $installDate = Get-PnpProp $g.PNPDeviceID 'DEVPKEY_Device_InstallDate'
        $installText = if ($installDate -is [datetime]) { $installDate.ToString('yyyy-MM-dd') } else { $null }

        # Signature status
        $signedText = $null
        if ($matchingDriver) {
            $signedText = if ($matchingDriver.IsSigned) { 'Signed' } else { 'Not signed' }
        }

        [PSCustomObject]@{
            Index                = Get-Value $g.DeviceID
            Name                 = Get-Value $g.Name
            Type                 = Get-GpuType $g.Name
            IsPrimary            = 'No'
            DisplayActive        = if ($isActive) { 'Yes' } else { 'No' }
            VideoProcessor       = Get-Value $g.VideoProcessor
            AdapterCompatibility = Get-Value $g.AdapterCompatibility
            VendorId             = Get-Value $vendorId
            VendorName           = Get-Value (Get-VendorName $vendorId)
            DeviceIdHex          = Get-Value $deviceId
            SubsystemId          = Get-Value $subsys
            PciLocation          = Get-Value $location
            Status               = Get-Value $g.Status
            ErrorCode            = Get-ErrorText $g.ConfigManagerErrorCode
            ErrorCodeRaw         = $g.ConfigManagerErrorCode
            AdapterRAM           = Get-Value $ramMB ' MB'
            SharedMemory         = Get-Value $(if ($dx) { Format-MemoryMB $dx.SharedSystemMemory })
            ChipType             = Get-Value (Convert-RegString $(if ($regProps) { $regProps.'HardwareInformation.ChipType' }))
            DacType              = Get-Value (Convert-RegString $(if ($regProps) { $regProps.'HardwareInformation.DACType' }))
            AdapterString        = Get-Value (Convert-RegString $(if ($regProps) { $regProps.'HardwareInformation.AdapterString' }))
            VBios                = Get-Value (Convert-RegString $(if ($regProps) { $regProps.'HardwareInformation.BiosString' }))
            OpenGLDriver         = Get-Value (Convert-RegString $(if ($regProps) { $regProps.OpenGLDriverName }))
            CurrentResolution    = Get-Value $currentRes
            RefreshRate          = Get-Value $refresh
            MaxRefreshRate       = Get-Value $maxRefresh
            BitsPerPixel         = Get-Value $bpp
            VideoModeDescription = Get-Value $g.VideoModeDescription
            DriverVersion        = Get-Value $g.DriverVersion
            DriverDate           = Get-Value $driverDate
            DriverInstallDate    = Get-Value $installText
            DriverProvider       = Get-Value $(if ($matchingDriver) { $matchingDriver.DriverProviderName })
            DriverSigned         = Get-Value $signedText
            DriverSigner         = Get-Value $(if ($matchingDriver) { $matchingDriver.Signer })
            InfName              = Get-Value $(if ($matchingDriver) { $matchingDriver.InfName })
            MaxFeatureLevel      = Get-Value $(if ($dx) { ConvertTo-FeatureLevelText $dx.MaxD3D12FeatureLevel })
        }
    }
}

# Execution
$dxAdapters = @(Get-DirectXAdapters)
$gpuInfo    = @(Get-GPUInfo -DxAdapters $dxAdapters)

# Determine the primary GPU (most likely): first adapter with an active current resolution
$primary = $gpuInfo | Where-Object { $_.DisplayActive -eq 'Yes' } | Select-Object -First 1
if ($primary) { $primary.IsPrimary = 'Yes (likely)' }

# Detect hybrid graphics (Optimus / AMD Switchable)
$hasIntegrated = @($gpuInfo | Where-Object { $_.Type -eq 'Integrated' }).Count -gt 0
$hasDiscrete   = @($gpuInfo | Where-Object { $_.Type -eq 'Discrete' }).Count -gt 0
$hybrid = if ($hasIntegrated -and $hasDiscrete) { 'Yes (integrated + discrete detected)' } else { 'No' }

$sysInfo = [PSCustomObject]@{
    DirectXVersion      = Get-DirectXRuntimeInfo
    DirectXRegistry     = Get-DirectXRegistryVersion
    HwScheduling        = Get-HwSchedulingStatus
    VrrWindowedGames    = Get-VrrOptimizeStatus
    Vulkan              = Get-VulkanInfo
    Compute             = Get-ComputeInfo
    HybridGraphics      = $hybrid
    Monitors            = @(Get-MonitorInfo)
}

if ($gpuInfo.Count -gt 0) {
    $i = 1
    foreach ($g in $gpuInfo) {
        Write-ConsoleLog $LogPath "GPU #$i - $($g.Name)"

        Write-ConsoleLog $LogPath "  Basic Information:"
        Write-ConsoleLog $LogPath "    Name:                    $($g.Name)"
        Write-ConsoleLog $LogPath "    Type:                    $($g.Type)"
        Write-ConsoleLog $LogPath "    Primary Adapter:         $($g.IsPrimary)"
        Write-ConsoleLog $LogPath "    Display Output Active:   $($g.DisplayActive)"
        Write-ConsoleLog $LogPath "    Video Processor:         $($g.VideoProcessor)"
        Write-ConsoleLog $LogPath "    Manufacturer:            $($g.AdapterCompatibility)"
        Write-ConsoleLog $LogPath "    Status:                  $($g.Status)"
        Write-ConsoleLog $LogPath "    Device Error Code:       $($g.ErrorCode)"

        Write-ConsoleLog $LogPath ""
        Write-ConsoleLog $LogPath "  Hardware Identifiers:"
        Write-ConsoleLog $LogPath "    Vendor ID:               $($g.VendorId) ($($g.VendorName))"
        Write-ConsoleLog $LogPath "    Device ID (hex):         $($g.DeviceIdHex)"
        Write-ConsoleLog $LogPath "    Subsystem ID:            $($g.SubsystemId)"
        Write-ConsoleLog $LogPath "    PCI Location:            $($g.PciLocation)"
        $hwExtra = [ordered]@{
            'Chip Type:      ' = $g.ChipType
            'DAC Type:       ' = $g.DacType
            'Adapter String: ' = $g.AdapterString
            'VBIOS:          ' = $g.VBios
        }
        $hwReported = @($hwExtra.GetEnumerator() | Where-Object { $_.Value -ne 'N/A' })
        if ($hwReported.Count -gt 0) {
            foreach ($item in $hwReported) { Write-ConsoleLog $LogPath "    $($item.Key)         $($item.Value)" }
        } else {
            Write-ConsoleLog $LogPath "    Chip/DAC/VBIOS:          (not reported by driver)"
        }

        Write-ConsoleLog $LogPath ""
        Write-ConsoleLog $LogPath "  Memory & Display:"
        Write-ConsoleLog $LogPath "    Adapter RAM (dedicated): $($g.AdapterRAM)"
        Write-ConsoleLog $LogPath "    Shared System Memory:    $($g.SharedMemory)"
        Write-ConsoleLog $LogPath "    Current Resolution:      $($g.CurrentResolution)"
        Write-ConsoleLog $LogPath "    Refresh Rate:            $($g.RefreshRate)"
        Write-ConsoleLog $LogPath "    Max Refresh Rate:        $($g.MaxRefreshRate)"
        Write-ConsoleLog $LogPath "    Color Depth:             $($g.BitsPerPixel)"

        Write-ConsoleLog $LogPath ""
        Write-ConsoleLog $LogPath "  Driver Details:"
        Write-ConsoleLog $LogPath "    Driver Version:          $($g.DriverVersion)"
        Write-ConsoleLog $LogPath "    Driver Date:             $($g.DriverDate)"
        Write-ConsoleLog $LogPath "    Driver Install Date:     $($g.DriverInstallDate)"
        Write-ConsoleLog $LogPath "    Driver Provider:         $($g.DriverProvider)"
        Write-ConsoleLog $LogPath "    Signature Status:        $($g.DriverSigned)"
        Write-ConsoleLog $LogPath "    Signer:                  $($g.DriverSigner)"
        Write-ConsoleLog $LogPath "    INF Name:                $($g.InfName)"
        Write-ConsoleLog $LogPath "    Max D3D12 Feature Level: $($g.MaxFeatureLevel)"
        Write-ConsoleLog $LogPath "    OpenGL Driver:           $(if ($g.OpenGLDriver -eq 'N/A') { '(not reported by driver)' } else { $g.OpenGLDriver })"
        Write-ConsoleLog $LogPath "    Device ID:               $($g.Index)"

        if ($g.Name -match 'Microsoft Basic Display') {
            Write-ConsoleLog $LogPath ""
            Write-ConsoleLog $LogPath "  Warning: generic Microsoft driver in use; the vendor GPU driver is not installed"
        }
        if ($null -ne $g.ErrorCodeRaw -and [int]$g.ErrorCodeRaw -ne 0) {
            Write-ConsoleLog $LogPath ""
            Write-ConsoleLog $LogPath "  Warning: device reports problem - $($g.ErrorCode)"
        }
        if ($g.DriverSigned -eq 'Not signed') {
            Write-ConsoleLog $LogPath ""
            Write-ConsoleLog $LogPath "  Warning: the display driver is not digitally signed"
        }

        Write-ConsoleLog $LogPath ""
        $i++
    }

    Write-ConsoleLog $LogPath "System Graphics Details:"
    Write-ConsoleLog $LogPath "  DirectX Version:               $($sysInfo.DirectXVersion)"
    Write-ConsoleLog $LogPath "  DirectX Registry Version:      $($sysInfo.DirectXRegistry) (legacy value, does not reflect DX12)"
    Write-ConsoleLog $LogPath "  HW-Accelerated GPU Scheduling: $($sysInfo.HwScheduling)"
    Write-ConsoleLog $LogPath "  VRR in Windowed Games:         $($sysInfo.VrrWindowedGames)"
    Write-ConsoleLog $LogPath "  Hybrid Graphics:               $($sysInfo.HybridGraphics)"

    Write-ConsoleLog $LogPath ""
    Write-ConsoleLog $LogPath "Graphics APIs:"
    $vk = $sysInfo.Vulkan
    Write-ConsoleLog $LogPath "  Vulkan Loader:           $(if ($vk.LoaderPresent) { "Present (v$($vk.LoaderVersion))" } else { 'Not found' })"
    Write-ConsoleLog $LogPath "  Vulkan Driver Manifests: $(if ($vk.Drivers.Count -gt 0) { $vk.Drivers -join '; ' } else { 'N/A' })"
    $cp = $sysInfo.Compute
    Write-ConsoleLog $LogPath "  CUDA:                    $(if ($cp.CudaAvailable) { "Available (nvcuda.dll $($cp.CudaDriverDll))" } else { 'Not available' })"
    Write-ConsoleLog $LogPath "  OpenCL:                  $(if ($cp.OpenCLAvailable) { "Available (loader $($cp.OpenCLLoader))" } else { 'Not available' })"
    Write-ConsoleLog $LogPath "  OpenCL Vendors:          $(if ($cp.OpenCLVendors.Count -gt 0) { $cp.OpenCLVendors -join '; ' } else { 'N/A' })"

    Write-ConsoleLog $LogPath ""
    Write-ConsoleLog $LogPath "Connected Monitors ($($sysInfo.Monitors.Count)):"
    if ($sysInfo.Monitors.Count -gt 0) {
        $m = 1
        foreach ($mon in $sysInfo.Monitors) {
            Write-ConsoleLog $LogPath "  Monitor #$m - $($mon.Name)"
            Write-ConsoleLog $LogPath "    Manufacturer:          $($mon.Manufacturer)"
            Write-ConsoleLog $LogPath "    Product Code:          $($mon.ProductCode)"
            Write-ConsoleLog $LogPath "    Serial:                $($mon.Serial)"
            Write-ConsoleLog $LogPath "    Year of Manufacture:   $($mon.YearOfManufacture)"
            Write-ConsoleLog $LogPath "    Size:                  $($mon.Size)"
            $m++
        }
    } else {
        Write-ConsoleLog $LogPath "  No monitor information available"
    }
} else {
    Write-ConsoleLog $LogPath "No GPU information found on this system."
}
