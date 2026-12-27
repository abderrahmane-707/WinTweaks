param(
    [Parameter(Mandatory)]
    [ValidateSet('Drive', 'Pick', 'All')]
    [string]$Source
)

# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

$script:ChkdskModes = @(
    @{ Label = 'Read-only check (no changes, may show false errors on a mounted volume)'; Args = @();                            NtfsOnly = $false }
    @{ Label = 'Online scan  /scan   (NTFS only, accurate, no dismount)  RECOMMENDED';     Args = @('/scan');                    NtfsOnly = $true }
    @{ Label = 'Check and repair errors  /f';                                              Args = @('/f');                       NtfsOnly = $false }
    @{ Label = 'Deep scan  /r   (repair + surface scan for bad sectors, slow)';            Args = @('/r');                       NtfsOnly = $false }
    @{ Label = 'Online scan + spot fix  /scan /spotfix   (NTFS only, quick targeted repair)'; Args = @('/scan', '/spotfix');       NtfsOnly = $true }
    @{ Label = 'Fast online scan  /scan /perf   (NTFS only, uses more resources)';         Args = @('/scan', '/perf');           NtfsOnly = $true }
    @{ Label = 'Force dismount and repair  /x   (use when volume is busy)';                Args = @('/x');                       NtfsOnly = $false }
    @{ Label = 'Scan + queue offline fixes  /scan /forceofflinefix   (NTFS only)';         Args = @('/scan', '/forceofflinefix'); NtfsOnly = $true }
)

function Get-DiskVolumeLines {
    param([Parameter(Mandatory)][ValidateSet('-Drive', '-Pick', '-All')][string]$Mode)
    $path = Join-Path $script:Root 'Files\Tools\DiskVolumes.ps1'
    if (-not (Test-Path -LiteralPath $path)) {
        Write-ErrorLine "File not found: $path"
        return @()
    }
    $exe  = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $flags = @('-NoProfile', '-ExecutionPolicy', 'Bypass')
    if ($Mode -eq '-All') { $flags = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass') }
    $lines = & $exe @flags -File $path $Mode
    @($lines | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
}

function Split-VolumeLine {
    param([Parameter(Mandatory)][string]$Line)
    $parts = $Line -split '\|', 2
    @{ Target = $parts[0].Trim(); FileSystem = $(if ($parts.Count -gt 1) { $parts[1].Trim() } else { '' }) }
}

function Select-DiskVolume {
    param([Parameter(Mandatory)][ValidateSet('Drive', 'Pick')][string]$Mode)
    while ($true) {
        Clear-Host
        if ($Mode -eq 'Pick') { Write-Host 'Listing all detected volumes, including hidden / unlettered partitions' }
        $selection = $null
        foreach ($line in Get-DiskVolumeLines -Mode "-$Mode") { $selection = Split-VolumeLine -Line $line }
        if ($selection -and $selection.Target -eq '0') { return $null }
        if ($selection -and $selection.Target) { return $selection }
        Write-Host
        Write-Host $(if ($Mode -eq 'Drive') { 'Invalid drive letter' } else { 'No valid selection' })
        Wait-Key
    }
}

function Select-ChkdskMode {
    param([Parameter(Mandatory)][hashtable]$Selection)
    while ($true) {
        Clear-Host
        if ($Selection.Target -eq 'ALL') { Write-Host 'Target: ALL volumes' }
        else { Write-Host "Target: $($Selection.Target)     File system: $($Selection.FileSystem)" }
        Write-Host
        for ($i = 0; $i -lt $script:ChkdskModes.Count; $i++) {
            Write-Host (' [{0}] {1}' -f ($i + 1), $script:ChkdskModes[$i].Label)
        }
        Write-Host ' [0] Back'
        Write-Host
        $choice = (Read-Host 'Select an option').Trim()
        if ($choice -eq '0') { return $null }
        if ($choice -match '^\d{1,2}$' -and [int]$choice -ge 1 -and [int]$choice -le $script:ChkdskModes.Count) {
            return $script:ChkdskModes[[int]$choice - 1]
        }
        Write-Host
        Write-ErrorLine "Invalid selection. Please choose a valid option between (0-$($script:ChkdskModes.Count))"
        Wait-Key
    }
}

function Invoke-ChkdskVolume {
    param(
        [Parameter(Mandatory)][string]$Target,
        [string]$FileSystem,
        [Parameter(Mandatory)][hashtable]$Mode,
        [switch]$Quiet
    )
    $chkArgs = @($Mode.Args)
    if ($Mode.NtfsOnly -and $FileSystem -ne 'NTFS') {
        if (-not $Quiet) { Write-Host "$($chkArgs -join ' ') supports NTFS only - falling back to read-only check" }
        $chkArgs = @()
    }
    Write-Host
    Write-Host ("chkdsk $Target $($chkArgs -join ' ')").TrimEnd()
    $code = Invoke-ConsoleTool -FilePath 'chkdsk.exe' -Arguments (@($Target) + $chkArgs)
    switch ($code) {
        0 { Write-Host 'Result: no errors found' }
        1 { Write-Host 'Result: errors were found and fixed' }
        2 { Write-Host 'Result: cleanup performed, or errors exist and /f was not used' }
        3 { Write-Host 'Result: could not check the disk, or errors could not be fixed' }
    }
    return $code
}

function Invoke-ChkdskFlow {
    param([Parameter(Mandatory)][ValidateSet('Drive', 'Pick', 'All')][string]$Source)
    if ($Source -eq 'All') {
        $selection = @{ Target = 'ALL'; FileSystem = '' }
    }
    else {
        $selection = Select-DiskVolume -Mode $Source
        if (-not $selection) { return }
    }
    $mode = Select-ChkdskMode -Selection $selection
    if (-not $mode) { return }
    if ($selection.Target -eq 'ALL') {
        foreach ($line in Get-DiskVolumeLines -Mode '-All') {
            $volume = Split-VolumeLine -Line $line
            if ($volume.FileSystem -eq 'RAW') {
                Write-Host
                Write-Host "Skipping $($volume.Target) - no recognizable file system"
                continue
            }
            $null = Invoke-ChkdskVolume -Target $volume.Target -FileSystem $volume.FileSystem -Mode $mode -Quiet
        }
    }
    else {
        $null = Invoke-ChkdskVolume -Target $selection.Target -FileSystem $selection.FileSystem -Mode $mode
    }
    Complete-Operation
}

try {
    Invoke-ChkdskFlow -Source $Source
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
