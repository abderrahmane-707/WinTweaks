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

function Read-NewLogText {
    # Return only the text appended to the log after the given byte position
    param([string]$Path, [long]$Offset)
    if (-not (Test-Path -LiteralPath $Path)) { return '' }
    $stream = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite')
    try {
        # A smaller file means the log was rotated, so read it from the start
        if ($stream.Length -ge $Offset) { $null = $stream.Seek($Offset, 'Begin') }
        return [IO.StreamReader]::new($stream).ReadToEnd()
    }
    finally { $stream.Dispose() }
}

function Invoke-ChocoWithRetry {
    # Run one package at a time so a checksum failure can be traced to its package
    param(
        [Parameter(Mandatory)][ValidateSet('install', 'upgrade', 'uninstall')][string]$Command,
        [Parameter(Mandatory)][string[]]$Name
    )
    $root = if ($env:ChocolateyInstall) { $env:ChocolateyInstall } else { Join-Path $env:ProgramData 'chocolatey' }
    $log  = Join-Path $root 'logs\chocolatey.log'
    # 1641 and 3010 mean success with a reboot; 1605 and 1614 mean already uninstalled
    $okCodes = @(0, 1641, 3010)
    if ($Command -eq 'uninstall') { $okCodes += 1605, 1614 }
    $succeeded = [System.Collections.Generic.List[string]]::new()
    $failed    = [System.Collections.Generic.List[string]]::new()

    foreach ($package in $Name) {
        $offset = if (Test-Path -LiteralPath $log) { (Get-Item -LiteralPath $log).Length } else { 0 }
        $code = Invoke-Choco -Arguments @($Command, $package, '-y')
        if ($code -notin $okCodes -and
            (Read-NewLogText -Path $log -Offset $offset) -match "Checksum for .+ did not meet") {
            Write-Host
            Write-Host "Checksum mismatch for $package. The file may be outdated, corrupted or tampered with." -ForegroundColor Yellow
            if (Read-YesNo "Retry $package with --ignorechecksum?") {
                # --force makes choco run the failed package again
                $code = Invoke-Choco -Arguments @($Command, $package, '--ignorechecksum', '--force', '-y')
            }
        }
        if ($code -in $okCodes) { $succeeded.Add($package) }
        else                    { $failed.Add("$package (exit code $code)") }
    }

    Write-Host
    Write-Host ('-' * 80)
    Write-Host "Succeeded: $($succeeded.Count)   Failed: $($failed.Count)"
    foreach ($item in $succeeded) { Write-Host "    + $item" -ForegroundColor Green }
    foreach ($item in $failed)    { Write-Host "    x $item" -ForegroundColor Red }
    Write-Host ('-' * 80)
    # Keep the failures on screen before the caller continues
    if ($failed.Count -gt 0) { Wait-Key }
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
    Write-Host '   [M] More'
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

function Show-PackageTable {
    # Numbered multi-select table: '*' marks the selected rows.
    # Returns $true when [S] is pressed and $false when [0] is pressed.
    param([Parameter(Mandatory)][object[]]$Items)
    while ($true) {
        Clear-Host
        $number = 0
        $Items | ForEach-Object {
            $number++
            $row = [ordered]@{ Sel = $(if ($_.Selected) { '*' } else { '' }); '#' = $number }
            foreach ($key in $_.Columns.Keys) { $row[$key] = $_.Columns[$key] }
            [pscustomobject]$row
        } | Format-Table -AutoSize | Out-Host
        Write-Host '[A] Select All   [D] Deselect All   [0] Back'
        Write-Host ' '
        $choice = "$(Read-Host '--> Select option(s) and press [S] to Start')".Trim()
        switch ($choice) {
            ''  { break }
            '0' { return $false }
            'S' { return $true }
            # Protected rows are skipped by Select All but can still be picked by number
            'A' { foreach ($item in $Items) { $item.Selected = -not $item.Protected } }
            'D' { foreach ($item in $Items) { $item.Selected = $false } }
            default { Switch-PackageSelection -Packages $Items -InputText $choice }
        }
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
    Invoke-ChocoWithRetry -Command install -Name $ids
    return $true
}

function Invoke-PackageAction {
    param([Parameter(Mandatory)][ValidateSet('Update', 'Remove')][string]$Mode)
    Clear-Host
    if ($Mode -eq 'Update') {
        Write-Host 'Checking for available updates...'
        $listArgs = @('outdated', '-r')
        $progress = 'Updating'
    }
    else {
        Write-Host 'Loading installed packages...'
        $listArgs = @('list', '-r')
        $progress = 'Removing'
    }
    $r = Invoke-Native -FilePath 'choco.exe' -Arguments $listArgs

    # Build one table row per "name|version[|latest]" line
    $entries = @($r.Output -split "\r?\n" | Where-Object { $_ -match '\|' } | ForEach-Object {
            $f    = $_ -split '\|'
            $name = $f[0].Trim()
            if ($Mode -eq 'Update') {
                $columns = [ordered]@{ Name = $name; Installed = $f[1]; Latest = $f[2] }
            }
            else {
                $columns = [ordered]@{ Name = $name; Version = $f[1] }
            }
            [pscustomobject]@{
                Name      = $name
                Columns   = $columns
                Selected  = $false
                # Keep Chocolatey itself out of "Select All" when removing
                Protected = ($Mode -eq 'Remove' -and $name -match 'chocolatey')
            }
        })
    if ($entries.Count -eq 0) {
        if ($Mode -eq 'Update') { Write-Host 'Everything is up to date.' -ForegroundColor Green }
        else                    { Write-Host 'No installed packages found' }
        Wait-Key
        return $false
    }

    if (-not (Show-PackageTable -Items $entries)) { return $false }

    $targets = @($entries | Where-Object { $_.Selected } | ForEach-Object { $_.Name })
    if ($targets.Count -eq 0) {
        Write-Host
        Write-Host 'No packages selected'
        Wait-Key
        return $false
    }
    Write-Host
    Write-Host "${progress}:" -ForegroundColor Yellow
    foreach ($t in $targets) { Write-Host "    - $t" }
    Write-Host
    if (-not (Read-YesNo 'Do you want to continue?')) { return $false }
    Write-Host
    if ($Mode -eq 'Update') { Invoke-ChocoWithRetry -Command upgrade -Name $targets }
    else                    { Invoke-ChocoWithRetry -Command uninstall -Name $targets }
    return $true
}

function Search-Package {
    Clear-Host
    while ($true) {
        $term = "$(Read-Host '--> Search for a package (0 to go back)')".Trim()
        if (-not $term -or $term -eq '0') { return $false }
        # Allow only package-name characters, so the input cannot be read as a choco option
        if ($term -match '^[A-Za-z0-9][A-Za-z0-9._+-]*$') { break }
        Write-Host 'Use one word: letters, digits, dot, dash, underscore or plus' -ForegroundColor Yellow
    }

    Write-Host 'Searching...'
    # Show the 50 most popular matches
    $searchArgs = @('search', $term, '--order-by-popularity', '--page=0', '--page-size=50', '-r')
    $r = Invoke-Native -FilePath 'choco.exe' -Arguments $searchArgs
    $entries = @($r.Output -split "\r?\n" | Where-Object { $_ -match '\|' } | ForEach-Object {
            $f    = $_ -split '\|'
            $name = $f[0].Trim()
            [pscustomobject]@{
                Name      = $name
                Columns   = [ordered]@{ Name = $name; Version = $f[1] }
                Selected  = $false
                Protected = $false
            }
        })
    if ($entries.Count -eq 0) {
        Write-Host 'No packages found'
        Wait-Key
        return $false
    }

    if (-not (Show-PackageTable -Items $entries)) { return $false }

    $targets = @($entries | Where-Object { $_.Selected } | ForEach-Object { $_.Name })
    if ($targets.Count -eq 0) {
        Write-Host
        Write-Host 'No packages selected'
        Wait-Key
        return $false
    }
    Write-Host
    Write-Host 'Installing:' -ForegroundColor Yellow
    foreach ($t in $targets) { Write-Host "    - $t" }
    Write-Host
    if (-not (Read-YesNo 'Do you want to continue?')) { return $false }
    Write-Host
    Invoke-ChocoWithRetry -Command install -Name $targets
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
            'M' { if (Search-Package) { Complete-Operation } }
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
