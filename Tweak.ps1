#Requires -Version 5.1
#Requires -RunAsAdministrator

# Load shared helpers and data definitions
. (Join-Path $PSScriptRoot 'Files\Common\Init.ps1')
. (Join-Path $PSScriptRoot 'Files\Common\Menu.ps1')
. (Join-Path $PSScriptRoot 'Files\Common\Power.ps1')
. (Join-Path $PSScriptRoot 'Files\Common\Customization.ps1')
. (Join-Path $PSScriptRoot 'Files\Common\DnsProviders.ps1')

# Load every menu and action file
$menusRoot = Join-Path $PSScriptRoot 'Files\Menus'
foreach ($menuFile in Get-ChildItem -LiteralPath $menusRoot -Recurse -Filter '*.ps1' | Sort-Object FullName) {
    . $menuFile.FullName
}

$Host.UI.RawUI.WindowTitle = 'WinTweaks'

# Main menu
function Show-Banner {
    param([int]$Margin = 23)
    Write-Host
    Write-Host (' ' * ($Margin + 35) + '\\!//')
    Write-Host (' ' * ($Margin + 35) + '(o o)')
}

function Show-MainMenu {
    param(
        [string[]]$Labels,
        [string]$BackLabel = 'Exit',
        [int]$Margin = 23
    )

    $frameWidth  = 75
    $columnWidth = 55
    $wings       = 'oOOo-(_)-oOOo'
    $side        = '-' * (($frameWidth - $wings.Length) / 2)
    $framePad    = ' ' * $Margin
    $itemPad     = ' ' * ($Margin + 4)

    Show-Banner -Margin $Margin
    Write-Host ($framePad + $side + $wings + $side)
    Write-Host

    for ($i = 0; $i -lt $Labels.Count; $i += 2) {
        $left  = '[{0}] {1}' -f ($i + 1), $Labels[$i]
        $right = ''
        if ($i + 1 -lt $Labels.Count) {
            $right = '[{0}] {1}' -f ($i + 2), $Labels[$i + 1]
        }
        Write-Host ($itemPad + $left.PadRight($columnWidth) + $right)
        Write-Host
    }

    Write-Host "$(' ' * ($Margin + 34))[0] $BackLabel"
    Write-Host
    Write-Host ($framePad + '-' * $frameWidth)
    Write-Host
}

function Start-WinTweaks {
    $items = [ordered]@{
        'Performance'   = { Invoke-PerformanceMenu }
        'Security'      = { Invoke-SecurityMenu }
        'Network'       = { Invoke-NetworkMenu }
        'Packages'      = { Invoke-PackagesMenu }
        'Customization' = { Invoke-CustomizationMenu }
        'System'        = { Invoke-SystemMenu }
        'Tools'         = { Invoke-ToolsMenu }
        'Other'         = { Invoke-OtherMenu }
    }
    $labels = @($items.Keys)

    Initialize-DataRoot
    Push-Location -LiteralPath $script:Root
    try {
        while ($true) {
            Clear-Host
            Show-MainMenu -Labels $labels -BackLabel 'Exit'

            $choice = "$(Read-Host 'Select an option')".Trim()
            $number = 0

            if (-not [int]::TryParse($choice, [ref]$number) -or
                $number -lt 0 -or $number -gt $labels.Count) {
                Write-Host
                Write-ErrorLine "Invalid selection. Please choose a valid option between (0-$($labels.Count))"
                Wait-Key
                continue
            }

            if ($number -eq 0) { break }

            try {
                & $items[$labels[$number - 1]]
            }
            catch {
                Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
                Read-Host 'Press Enter to continue' | Out-Null
            }
        }
    }
    finally {
        Pop-Location
    }
}

if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    Write-Host '[ERROR] Run this script from a 64-bit PowerShell window' -ForegroundColor Red
    exit 1
}

Start-WinTweaks
