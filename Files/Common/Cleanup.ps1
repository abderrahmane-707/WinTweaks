# Browser and temporary-file cleanup helpers
$script:BrowserProcesses = 'chrome', 'brave', 'msedge', 'firefox'
$script:ChromiumBrowsers = @(
    @{ Name = 'Google Chrome';  Path = 'Google\Chrome\User Data' }
    @{ Name = 'Microsoft Edge'; Path = 'Microsoft\Edge\User Data' }
    @{ Name = 'Brave';          Path = 'BraveSoftware\Brave-Browser\User Data' }
)
$script:ChromiumCacheDirs = 'Cache', 'Code Cache', 'GPUCache', 'ShaderCache', 'Media Cache', 'Download Service'

function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return '{0:N2} GB' -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return '{0:N1} MB' -f ($Bytes / 1MB) }
    return '{0:N0} KB' -f ($Bytes / 1KB)
}

function Get-RunningBrowsers {
    @(Get-Process -Name $script:BrowserProcesses -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty Name -Unique)
}

function Stop-Browsers {
    Write-Host 'Closing browsers'
    Get-Process -Name $script:BrowserProcesses -ErrorAction SilentlyContinue |
        Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

function Get-FolderSize {
    param([Parameter(Mandatory)][string]$Path)
    $total = [long]0
    foreach ($file in Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue) {
        $total += $file.Length
    }
    return $total
}

function Clear-FolderContent {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return [long]0 }
    $before = Get-FolderSize -Path $Path
    Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    return [long]($before - (Get-FolderSize -Path $Path))
}

function Remove-FolderLogged {
    param(
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$Path,
        [string]$LogFile
    )
    if (-not (Test-Path -LiteralPath $Path)) { return }
    Write-Host $Message
    Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue -ErrorVariable failures
    foreach ($f in $failures) { Write-Report "[FAILED]: $($f.Exception.Message)" $LogFile }
}

function Remove-FileLogged {
    param(
        [Parameter(Mandatory)][string]$Message,
        [Parameter(Mandatory)][string]$Path,
        [string]$LogFile
    )
    if (-not (Get-ChildItem -Path $Path -Force -ErrorAction SilentlyContinue)) { return }
    Write-Host $Message
    Remove-Item -Path $Path -Force -ErrorAction SilentlyContinue -ErrorVariable failures
    foreach ($f in $failures) { Write-Report "[FAILED]: $($f.Exception.Message)" $LogFile }
}

function Clear-BrowserCache {
    $freed = [long]0
    foreach ($browser in $script:ChromiumBrowsers) {
        $root = Join-Path $env:LOCALAPPDATA $browser.Path
        if (-not (Test-Path -LiteralPath $root)) { continue }
        Write-Host "Cleaning $($browser.Name)"
        foreach ($profileDir in Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue) {
            foreach ($cacheDir in $script:ChromiumCacheDirs) {
                $freed += Clear-FolderContent -Path (Join-Path $profileDir.FullName $cacheDir)
            }
        }
    }
    if (Test-Path -LiteralPath (Join-Path $env:APPDATA 'Mozilla\Firefox')) {
        Write-Host 'Cleaning Mozilla Firefox'
        $profiles = Join-Path $env:LOCALAPPDATA 'Mozilla\Firefox\Profiles'
        if (Test-Path -LiteralPath $profiles) {
            foreach ($profileDir in Get-ChildItem -LiteralPath $profiles -Directory -Force -ErrorAction SilentlyContinue) {
                foreach ($cacheDir in 'cache2', 'thumbnails', 'jumpListCache', 'startupCache') {
                    $freed += Clear-FolderContent -Path (Join-Path $profileDir.FullName $cacheDir)
                }
            }
        }
        $freed += Clear-FolderContent -Path (Join-Path $env:APPDATA 'Mozilla\Firefox\Crash Reports')
    }
    return $freed
}

function Clear-SystemTraces {
    $freed = [long]0
    Write-Host 'Cleaning Temp and Prefetch folders'
    foreach ($path in $env:TEMP, (Join-Path $env:SystemRoot 'Temp'), (Join-Path $env:SystemRoot 'Prefetch')) {
        $freed += Clear-FolderContent -Path $path
    }
    $recent = Join-Path $env:APPDATA 'Microsoft\Windows\Recent'
    if (Get-ChildItem -Path (Join-Path $recent '*.lnk') -Force -ErrorAction SilentlyContinue) {
        Write-Host 'Clearing recent files'
        Remove-Item -Path (Join-Path $recent '*.lnk') -Force -ErrorAction SilentlyContinue
    }
    Write-Host 'Rebuilding thumbnail and icon cache'
    Stop-Explorer
    $explorerCache = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer'
    Get-ChildItem -LiteralPath $explorerCache -Force -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^(thumbcache|iconcache).*\.db$' } |
        Remove-Item -Force -ErrorAction SilentlyContinue
    Start-Explorer
    $history = Join-Path $env:APPDATA 'Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt'
    try { $history = (Get-PSReadLineOption).HistorySavePath }
    catch { Write-Verbose "PSReadLine history path is not available: $($_.Exception.Message)" }
    if ($history -and (Test-Path -LiteralPath $history)) {
        Write-Host 'Clearing PowerShell command history'
        Remove-Item -LiteralPath $history -Force -ErrorAction SilentlyContinue
    }
    Write-Host 'Emptying Recycle Bin'
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    return $freed
}
