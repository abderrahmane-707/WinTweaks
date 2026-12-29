# Shared formatting, value, date and folder-size helpers
# All variants preserve the exact output of the previous per-script implementations.

function Format-Size {
    param(
        [Parameter(Mandatory)][double]$Bytes,
        [ValidateSet('Compact', 'Binary', 'FileSize')][string]$Style = 'Compact'
    )
    switch ($Style) {
        'Compact' {
            # Original Common\Cleanup.ps1 Format-Size behavior
            if ($Bytes -ge 1GB) { return '{0:N2} GB' -f ($Bytes / 1GB) }
            if ($Bytes -ge 1MB) { return '{0:N1} MB' -f ($Bytes / 1MB) }
            return '{0:N0} KB' -f ($Bytes / 1KB)
        }
        'Binary' {
            # Original MemoryInfo.ps1 / HardDiskInfo.ps1 Format-Size behavior
            if ($Bytes -le 0) { return 'N/A' }
            $sizes = 'Bytes', 'KB', 'MB', 'GB', 'TB', 'PB'
            $order = 0
            while ($Bytes -ge 1024 -and $order -lt $sizes.Length - 1) {
                $order++
                $Bytes /= 1024
            }
            return '{0} {1}' -f $Bytes.ToString('F2', [cultureinfo]::InvariantCulture), $sizes[$order]
        }
        'FileSize' {
            # Original CompressHiveFiles.ps1 Format-FileSize behavior
            if ($Bytes -ge 1GB) { return '{0:N2} GB' -f ($Bytes / 1GB) }
            elseif ($Bytes -ge 1MB) { return '{0:N2} MB' -f ($Bytes / 1MB) }
            elseif ($Bytes -ge 1KB) { return '{0:N2} KB' -f ($Bytes / 1KB) }
            else { return "$([long]$Bytes) Bytes" }
        }
    }
}

function Write-Field {
    # Formatted line (label: value) with uniform indentation
    param(
        [Parameter(Mandatory)][string]$Label,
        $Value,
        [int]$Indent = 2,
        [int]$LabelWidth = 26,
        [string]$LogFile,
        [switch]$NullAsNA
    )
    if ($NullAsNA -and ($null -eq $Value -or "$Value" -eq '')) { $Value = 'n/a' }
    Write-ConsoleLog $LogFile ((' ' * $Indent) + ("${Label}:").PadRight($LabelWidth) + " $Value")
}

function Convert-CleanString {
    # Convert empty/placeholder firmware strings to $null
    param(
        $Value,
        [ValidateSet('Memory', 'Motherboard')][string]$Preset = 'Memory'
    )
    $t = "$Value".Trim()
    if ($t -eq '') { return $null }
    $pattern = if ($Preset -eq 'Motherboard') {
        '^(To Be Filled By O\.E\.M\.|Default string|None|N/A|Not Applicable|Not Specified|System Serial Number|System Product Name|System manufacturer|System Version|System SKUNumber|Asset Tag|Unknown|Undefined|0+)$'
    }
    else {
        '^(Unknown|Undefined|Not Specified|To Be Filled By O\.E\.M\.|None|N/A|Default string|0+|SerNum\d*|PartNum\d*|Manufacturer\d*|Array\d+_PartNumber\d*)$'
    }
    if ($t -match $pattern) { return $null }
    return $t
}

function Get-Value {
    # Return "N/A" for empty values; supports the legacy Get-OrNA variants
    param(
        $Value,
        [string]$Suffix = '',
        [switch]$PreserveWhitespace,
        [ValidateSet('None', 'Memory', 'Motherboard')][string]$CleanPreset = 'None'
    )
    if ($CleanPreset -ne 'None') {
        $clean = Convert-CleanString -Value $Value -Preset $CleanPreset
        if ($null -eq $clean) { return 'N/A' }
        return "$clean$Suffix"
    }
    $text = "$Value".Trim()
    if ($null -eq $Value -or $text -eq '') { return 'N/A' }
    if ($PreserveWhitespace) { return "$Value$Suffix" }
    return "$text$Suffix"
}

function Get-YesNo {
    # Convert boolean values to Yes/No
    param($Value)
    if ($null -eq $Value) { return 'N/A' }
    if ($Value) { return 'Yes' }
    return 'No'
}

function Format-Date {
    # InvariantCulture: avoids Hijri calendar / localized digits on Arabic systems
    param(
        $Date,
        [string]$Format = 'dd/MM/yyyy HH:mm',
        [string]$EmptyValue = 'n/a',
        [switch]$CoerceToText
    )
    if ($Date -is [datetime]) {
        return $Date.ToString($Format, [cultureinfo]::InvariantCulture)
    }
    if ($CoerceToText) { return "$Date" }
    if ($Date) {
        return $Date.ToString($Format, [cultureinfo]::InvariantCulture)
    }
    return $EmptyValue
}

function Get-FolderSize {
    param([Parameter(Mandatory)][string]$Path)
    $total = [long]0
    foreach ($file in Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue) {
        $total += $file.Length
    }
    return $total
}
