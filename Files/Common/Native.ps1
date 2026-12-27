# Native command, registry and child-script helpers
function Invoke-Native {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$Arguments = @()
    )
    $ErrorActionPreference = 'Continue'
    $out = & $FilePath @Arguments 2>&1 | ForEach-Object { $_.ToString() }
    [pscustomobject]@{
        ExitCode = $LASTEXITCODE
        Output   = ($out -join "`r`n").Trim()
    }
}

function Invoke-NativeLogged {
    param(
        [string]$Message,
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$Arguments = @(),
        [Parameter(Mandatory)][string]$LogFile
    )
    if ($Message) { Write-Host $Message }
    $r = Invoke-Native -FilePath $FilePath -Arguments $Arguments
    if ($r.Output) { Write-Log $LogFile $r.Output }
    return $r
}

function Invoke-ConsoleTool {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$Arguments = @(),
        [string]$ArgumentString
    )
    $line = $ArgumentString
    if (-not $line) {
        $line = (@($Arguments) | ForEach-Object {
                if ($_ -eq '' -or $_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ }
            }) -join ' '
    }
    $startArgs = @{ FilePath = $FilePath; NoNewWindow = $true; Wait = $true; PassThru = $true }
    if ($line) { $startArgs.ArgumentList = $line }
    $proc = Start-Process @startArgs
    return $proc.ExitCode
}

function ConvertTo-QuotedArgument {
    # Quote one Windows command-line argument so spaces and embedded quotes survive
    param([AllowEmptyString()][string]$Value)
    if ($Value -eq '') { return '""' }
    if ($Value -notmatch '[\s"]') { return $Value }
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append('"')
    $backslashes = 0
    foreach ($ch in $Value.ToCharArray()) {
        if ($ch -eq '\') {
            $backslashes++
            continue
        }
        if ($ch -eq '"') {
            [void]$sb.Append('\', 2 * $backslashes + 1).Append('"')
            $backslashes = 0
            continue
        }
        if ($backslashes -gt 0) { [void]$sb.Append('\', $backslashes); $backslashes = 0 }
        [void]$sb.Append($ch)
    }
    if ($backslashes -gt 0) { [void]$sb.Append('\', 2 * $backslashes) }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function Invoke-ScriptFile {
    param(
        [Parameter(Mandatory)][string]$RelativePath,
        [string[]]$Arguments = @(),
        [int[]]$AllowedExitCodes = @(0)
    )
    $script:LastScriptExitCode = 1
    $path = Join-Path $script:Root "Files\$RelativePath"
    if (-not (Test-Path -LiteralPath $path)) {
        Write-ErrorLine "File not found: $path"
        return
    }
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (ConvertTo-QuotedArgument $path)) +
    @($Arguments | ForEach-Object { ConvertTo-QuotedArgument ([string]$_) })
    $exe  = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $proc = Start-Process -FilePath $exe -ArgumentList $argList -NoNewWindow -Wait -PassThru
    $script:LastScriptExitCode = $proc.ExitCode
    if ($script:LastScriptExitCode -notin $AllowedExitCodes) {
        Write-ErrorLine "Script failed: $RelativePath (exit code $($script:LastScriptExitCode))"
        Wait-Key
    }
}

function Import-RegFile {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$LogFile
    )
    if (-not (Test-Path -LiteralPath $Path)) {
        Write-ErrorLine "File not found: $Path"
        Write-Log $LogFile "[FAILED]: file not found: $Path"
        return $false
    }
    $r = Invoke-Native -FilePath 'reg.exe' -Arguments @('import', $Path)
    Write-Log $LogFile $r.Output
    if ($r.ExitCode -ne 0) {
        Write-ErrorLine "Registry import failed: $Path"
        return $false
    }
    return $true
}

function Invoke-RegProfile {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$LogName,
        [Parameter(Mandatory)][string]$RelativePath,
        [Parameter(Mandatory)][string]$Message
    )
    $log = New-LogSession -Category $Category -Name $LogName
    if (-not $log) { return }
    Write-Host
    Write-Host $Message
    $null = Import-RegFile -Path (Join-Path $script:Root $RelativePath) -LogFile $log
    Complete-Operation -LogFile $log
}

function Clear-DnsResolverCache {
    param([string]$LogFile)
    Write-Host 'Flushing DNS cache'
    try { Clear-DnsClientCache -ErrorAction Stop }
    catch {
        $r = Invoke-Native -FilePath 'ipconfig.exe' -Arguments @('/flushdns')
        if ($LogFile) { Write-Log $LogFile $r.Output }
    }
}

function Stop-Explorer {
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

function Start-Explorer {
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
        Start-Process -FilePath 'explorer.exe'
    }
}
