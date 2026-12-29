# Customization tweak manager and loader for the definitions in TweakDefinitions\
function New-ServiceOp {
    param([Parameter(Mandatory)][string[]]$Names, [Parameter(Mandatory)][string]$Mode)
    @{ Names = $Names; Mode = $Mode }
}

function Invoke-RegFiles {
    param(
        [Parameter(Mandatory)][string]$LogName,
        [Parameter(Mandatory)][string[]]$RelativePaths,
        [Parameter(Mandatory)][string]$Message
    )
    $log = New-LogSession -Category 'Customization' -Name $LogName
    if (-not $log) { return }
    Write-Host
    Write-Host $Message
    foreach ($relative in $RelativePaths) {
        $null = Import-RegFile -Path (Join-Path $script:Root $relative) -LogFile $log
    }
    Complete-Operation -LogFile $log
}

function Get-PowerSettingsFolder {
    Join-Path ([Environment]::GetFolderPath('Desktop')) 'Powerful Settings.{ED7BA470-8E54-465E-825C-99712043E01C}'
}

function Invoke-Tweak {
    param(
        [Parameter(Mandatory)][hashtable]$Tweak,
        [Parameter(Mandatory)][ValidateSet('Apply', 'Revert')][string]$Direction
    )
    $custom = $Tweak["${Direction}Script"]
    if ($custom) {
        & $custom
        return
    }
    $services = $Tweak["${Direction}Services"]
    if ($services) {
        foreach ($op in $services) {
            Set-ServiceStartupLog -Names $op.Names -StartMode $op.Mode
        }
    }
    $files = $Tweak["${Direction}Files"]
    if ($files) {
        $fileName = Split-Path -Leaf $files[0]
        $logName  = [System.IO.Path]::GetFileNameWithoutExtension($fileName)
        Invoke-RegFiles -LogName $logName -RelativePaths $files -Message 'Importing registry settings'
    }
    else {
        Complete-Operation
    }
}

function Invoke-TweakMenu {
    param([Parameter(Mandatory)][hashtable]$Tweak)
    Show-BinaryChoice `
        -Option1Label  $Tweak.ApplyLabel  -Option1Action { Invoke-Tweak -Tweak $Tweak -Direction Apply } `
        -Option2Label $Tweak.RevertLabel -Option2Action { Invoke-Tweak -Tweak $Tweak -Direction Revert }
}

function New-TweakMenuItem {
    param([Parameter(Mandatory)][hashtable]$Tweak)
    New-MenuItem -Label $Tweak.Label -Action { param($t) Invoke-TweakMenu -Tweak $t } -Argument $Tweak
}

# Load every tweak definition from its own file
$script:Tweaks = @{}
$definitionsPath = Join-Path $script:Root 'Files\Customization\TweakDefinitions'
foreach ($definition in Get-ChildItem -LiteralPath $definitionsPath -Filter '*.ps1' | Sort-Object Name) {
    . $definition.FullName
}
