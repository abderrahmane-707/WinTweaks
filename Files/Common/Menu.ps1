# Shared menu engine used by all menu files
function New-MenuItem {
    param(
        [Parameter(Mandatory)][string]$Label,
        [Parameter(Mandatory)][scriptblock]$Action,
        $Argument = $null
    )
    [pscustomobject]@{ Label = $Label; Action = $Action; Argument = $Argument }
}

function Invoke-MenuAction {
    param(
        [Parameter(Mandatory)][scriptblock]$Action,
        $Argument = $null
    )
    try { & $Action $Argument }
    catch {
        Write-Host
        Write-ErrorLine $_.Exception.Message
        Wait-Key
    }
}

function Show-MenuFrame {
    # Alignment: Left Margin 23, Frame Width 75, Col Gap 55
    param(
        [string]$Title,
        [object[]]$Items,
        [string]$BackLabel
    )

    $margin = 23
    $width  = 75
    $colGap = 55
    $indent = ' ' * $margin

    Write-Host
    if ($Title) {
        $text = " $Title "
        $left = [math]::Floor(($width - $text.Length) / 2)
        $line = ('-' * $left) + $text + ('-' * ($width - $left - $text.Length))
    }
    else {
        $line = '-' * $width
    }
    Write-Host "$indent$line"
    Write-Host

    for ($i = 0; $i -lt $Items.Count; $i += 2) {
        $leftItem  = '[{0}] {1}' -f ($i + 1), $Items[$i].Label

        $rightItem = ''
        if ($i + 1 -lt $Items.Count) {
            $rightItem = '[{0}] {1}' -f ($i + 2), $Items[$i + 1].Label
        }

        # Calculate padding for the first column to ensure the second starts exactly $colGap chars later
        $paddingLen = $colGap - $leftItem.Length
        if ($paddingLen -lt 1) { $paddingLen = 1 }

        $lineContent = "{0}{1}" -f $leftItem, (' ' * $paddingLen)

        if ($rightItem) {
            $lineContent += $rightItem
        }

        Write-Host "$indent$lineContent"
        Write-Host
    }

    $back = "[0] $BackLabel"
    $backIndent = $margin + [math]::Floor(($width - $back.Length) / 2)
    Write-Host "$(' ' * $backIndent)$back"
    Write-Host
    Write-Host "$indent$('-' * $width)"
}

function Invoke-Menu {
    param(
        [string]$Title,
        [Parameter(Mandatory)][object[]]$Items,
        [string]$BackLabel = 'Back',
        [scriptblock]$Header
    )
    while ($true) {
        Clear-Host
        if ($Header) { & $Header }
        Show-MenuFrame -Title $Title -Items $Items -BackLabel $BackLabel
        Write-Host
        $choice = (Read-Host 'Select an option').Trim()
        if ($choice -eq '0') { return }
        $index = 0
        if ([int]::TryParse($choice, [ref]$index) -and $index -ge 1 -and $index -le $Items.Count) {
            $chosen = $Items[$index - 1]
            Invoke-MenuAction -Action $chosen.Action -Argument $chosen.Argument
            continue
        }
        Write-Host
        Write-ErrorLine "Invalid selection. Please choose a valid option between (0-$($Items.Count))"
        Wait-Key
    }
}

function Show-BinaryChoice {
    # Simple binary choice menu (replaces Invoke-ApplyRevertMenu)
    # Uses fixed indentation to match the requested style
    param(
        [Parameter(Mandatory)][string]$Option1Label,
        [Parameter(Mandatory)][scriptblock]$Option1Action,
        [Parameter(Mandatory)][string]$Option2Label,
        [Parameter(Mandatory)][scriptblock]$Option2Action
    )
    while ($true) {
        Clear-Host
        Write-Host
        Write-Host "     [1] $Option1Label"
        Write-Host
        Write-Host "     [2] $Option2Label"
        Write-Host
        Write-Host '     [0] Back'
        Write-Host
        $choice = (Read-Host 'Select an option').Trim()
        switch ($choice) {
            '1' {
                Invoke-MenuAction -Action $Option1Action
                return
            }
            '2' {
                Invoke-MenuAction -Action $Option2Action
                return
            }
            '0' { return }
            default {
                Write-Host
                Write-ErrorLine 'Invalid selection. Please choose a valid option between (0-2)'
                Wait-Key
            }
        }
    }
}

function Invoke-InfoScript {
    # Run an info/report script with a fresh log file
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$Name
    )
    $log = New-LogSession -Category $Category -Name $Name
    if (-not $log) { return }
    Clear-Host
    Invoke-ScriptFile -RelativePath "$Category\$Name.ps1" -Arguments @($log)
    Complete-Operation -LogFile $log
}
