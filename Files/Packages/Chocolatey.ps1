# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user) | Where-Object { $_ }) -join ';'
    $choco = [Environment]::GetEnvironmentVariable('ChocolateyInstall', 'Machine')
    if ($choco) { $env:ChocolateyInstall = $choco }
}

function Confirm-Chocolatey {
    if (Get-Command -Name 'choco.exe' -ErrorAction SilentlyContinue) { return $true }
    Clear-Host
    if (-not (Read-YesNo 'choco not found in PATH. Do you want to install the Chocolatey package manager?')) {
        return $false
    }
    Write-Host
    Write-Host 'Installing Chocolatey'
    Invoke-ScriptFile -RelativePath 'Packages\InstallChoco.ps1'
    Update-SessionPath
    if (-not (Get-Command -Name 'choco.exe' -ErrorAction SilentlyContinue)) {
        Write-Host
        Write-Host 'Chocolatey installation failed or choco was not found in PATH' -ForegroundColor Red
        Wait-Key
        return $false
    }
    return $true
}

function Invoke-Choco {
    param([Parameter(Mandatory)][string[]]$Arguments)
    $exe  = (Get-Command -Name 'choco.exe' -ErrorAction Stop).Source
    $proc = Start-Process -FilePath $exe -ArgumentList $Arguments -NoNewWindow -Wait -PassThru
    return $proc.ExitCode
}

function Read-PackageList {
    param([Parameter(Mandatory)][string]$File)
    if (-not (Test-Path -LiteralPath $File)) {
        Write-ErrorLine "File not found: $File"
        return @()
    }
    $packages = foreach ($line in Get-Content -LiteralPath $File) {
        $line = $line.Trim()
        if (-not $line -or $line.StartsWith('#')) { continue }
        $parts = $line -split '\|', 2
        $id    = $parts[0].Trim()
        if (-not $id) { continue }
        [pscustomobject]@{
            Id       = $id
            Label    = if ($parts.Count -gt 1 -and $parts[1].Trim()) { $parts[1].Trim() } else { $id }
            Selected = $false
        }
    }
    @($packages)
}

function Show-PackageMenu {
    param([Parameter(Mandatory)][object[]]$Packages)
    Clear-Host
    Write-Host
    $text = ' Chocolatey '
    $left = [math]::Floor((75 - $text.Length) / 2)
    Write-Host (' ' * 14 + ('-' * $left) + $text + ('-' * (75 - $left - $text.Length)))
    Write-Host
    $count = $Packages.Count
    $rows  = [int][math]::Ceiling($count / 3)
    $longest = ($Packages | ForEach-Object { $_.Label.Length } | Measure-Object -Maximum).Maximum
    $width   = [math]::Max(25, $longest + 8)
    for ($r = 0; $r -lt $rows; $r++) {
        Write-Host -NoNewline (' ' * 18)
        for ($c = 0; $c -lt 3; $c++) {
            $i = $r + $rows * $c
            if ($i -ge $count) { continue }
            $p     = $Packages[$i]
            $mark  = if ($p.Selected) { '*' } else { ' ' }
            $cell  = ('{0} [{1}] {2}' -f $mark, ($i + 1), $p.Label).PadRight($width)
            $color = @{}
            if ($p.Selected) { $color.ForegroundColor = 'Green' }
            Write-Host -NoNewline $cell @color
        }
        Write-Host
    }
    Write-Host
    Write-Host '   [U] Update Packages'
    Write-Host '   [R] Remove Packages'
    Write-Host
    Write-Host (' ' * 14 + ('-' * 75))
    Write-Host
    Write-Host (' ' * 20 + '[A] Select All            [D] Deselect All            [0] Back')
    Write-Host
    Write-Host 'Tip: You can select multiple items, e.g. 1,3,5 or 1-5 or 1-3,7,10-12'
}

function Switch-PackageSelection {
    param(
        [Parameter(Mandatory)][object[]]$Packages,
        [Parameter(Mandatory)][string]$InputText
    )
    $invalid = [System.Collections.Generic.List[string]]::new()
    $max     = $Packages.Count
    foreach ($token in @($InputText -split '[,\s]+' | Where-Object { $_ })) {
        $numbers = $null
        if ($token -match '^(\d{1,9})-(\d{1,9})$') {
            $from = [int]$Matches[1]
            $to   = [int]$Matches[2]
            if ($from -ge 1 -and $to -le $max -and $from -le $to) { $numbers = $from..$to }
        }
        elseif ($token -match '^\d{1,9}$') {
            $n = [int]$token
            if ($n -ge 1 -and $n -le $max) { $numbers = @($n) }
        }
        if ($null -eq $numbers) { $invalid.Add($token); continue }
        foreach ($n in $numbers) { $Packages[$n - 1].Selected = -not $Packages[$n - 1].Selected }
    }
    if ($invalid.Count -gt 0) {
        Write-Host
        Write-Host "Invalid or out-of-range input: $($invalid -join ' ')"
        Wait-Key
    }
}

function Install-SelectedPackages {
    param([Parameter(Mandatory)][object[]]$Packages)
    $ids = @($Packages | Where-Object { $_.Selected } | ForEach-Object { $_.Id })
    if ($ids.Count -eq 0) {
        Write-Host
        Write-Host 'No packages selected'
        Wait-Key
        return $false
    }
    Clear-Host
    Write-Host 'Selected packages:'
    foreach ($id in $ids) { Write-Host "    - $id" }
    Write-Host
    if (-not (Read-YesNo 'Do you want to continue?')) {
        Write-Host
        Write-Host 'The operation was cancelled'
        Wait-Key
        return $false
    }
    Write-Host
    $null = Invoke-Choco -Arguments (@('install') + $ids + @('--ignorechecksum', '-y'))
    return $true
}

function Invoke-PackageAction {
    param([Parameter(Mandatory)][ValidateSet('Update', 'Remove')][string]$Mode)
    Clear-Host
    if ($Mode -eq 'Update') {
        Write-Host 'Checking for available updates:'
        $listArgs = @('outdated', '-r')
        $progress = 'Updating'
    }
    else {
        Write-Host 'Installed packages:'
        $listArgs = @('list', '-r')
        $progress = 'Removing'
    }
    Write-Host
    $r = Invoke-Native -FilePath 'choco.exe' -Arguments $listArgs
    $entries = @($r.Output -split "\r?\n" | Where-Object { $_ -match '\|' } | ForEach-Object {
            $f = $_ -split '\|'
            [pscustomobject]@{ Name = $f[0].Trim(); Current = $f[1]; Available = if ($f.Count -gt 2) { $f[2] } else { '' } }
        })
    if ($entries.Count -eq 0) {
        Write-Host 'Nothing found'
        Wait-Key
        return $false
    }
    foreach ($e in $entries) {
        if ($Mode -eq 'Update') { Write-Host ('{0}  {1} -> {2}' -f $e.Name, $e.Current, $e.Available) }
        else                    { Write-Host ('{0} {1}' -f $e.Name, $e.Current) }
    }
    Write-Host
    Write-Host ('-' * 80)
    Write-Host "Type ALL to $progress everything"
    Write-Host 'Or type the exact name(s) as shown above, separated by spaces'
    Write-Host 'Type 0 to go back'
    Write-Host ('-' * 80)
    $choice = (Read-Host '-->').Trim()
    if (-not $choice -or $choice -eq '0') { return $false }
    if ($choice -eq 'ALL') {
        $targets = @($entries | ForEach-Object { $_.Name })
        if ($Mode -eq 'Remove') { $targets = @($targets | Where-Object { $_ -notmatch 'chocolatey' }) }
    }
    else {
        $targets = [System.Collections.Generic.List[string]]::new()
        foreach ($typed in @($choice -split '[,\s]+' | Where-Object { $_ })) {
            $known = $entries | Where-Object { $_.Name -eq $typed } | Select-Object -First 1
            if (-not $known) { Write-Host "Unknown package: $typed" -ForegroundColor Yellow; continue }
            if (-not $targets.Contains($known.Name)) { $targets.Add($known.Name) }
        }
        $targets = @($targets)
    }
    if ($targets.Count -eq 0) {
        Write-Host
        Write-Host 'No valid packages selected'
        Wait-Key
        return $false
    }
    Write-Host
    Write-Host "$progress the following packages:"
    foreach ($t in $targets) { Write-Host "    - $t" }
    Write-Host
    if (-not (Read-YesNo 'Do you want to continue?')) { return $false }
    Write-Host
    if ($Mode -eq 'Update') { $chocoArgs = @('upgrade') + $targets + @('--ignorechecksum', '-y') }
    else                    { $chocoArgs = @('uninstall') + $targets + @('-y') }
    $null = Invoke-Choco -Arguments $chocoArgs
    return $true
}

function Invoke-ChocolateyMenu {
    if (-not (Confirm-Chocolatey)) { return }
    $packages = @(Read-PackageList -File (Join-Path $script:Root 'Files\Packages\PackageList.txt'))
    if ($packages.Count -eq 0) {
        Write-ErrorLine 'The package list is empty or could not be read'
        Wait-Key
        return
    }
    while ($true) {
        Show-PackageMenu -Packages $packages
        $choice = (Read-Host '--> Select option(s) and press [S] to Start').Trim()
        if (-not $choice) { continue }
        switch ($choice.ToUpper()) {
            '0' { return }
            'S' {
                if (Install-SelectedPackages -Packages $packages) {
                    Complete-Operation
                    foreach ($p in $packages) { $p.Selected = $false }
                }
            }
            'A' { foreach ($p in $packages) { $p.Selected = $true } }
            'D' { foreach ($p in $packages) { $p.Selected = $false } }
            'U' { if (Invoke-PackageAction -Mode Update) { Complete-Operation } }
            'R' { if (Invoke-PackageAction -Mode Remove) { Complete-Operation } }
            default { Switch-PackageSelection -Packages $packages -InputText $choice }
        }
    }
}

try {
    Invoke-ChocolateyMenu
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
