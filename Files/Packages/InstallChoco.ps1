# Load shared functions
. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

try {
    $uri = 'https://community.chocolatey.org/install.ps1'
    $installer = Join-Path ([IO.Path]::GetTempPath()) ("chocolatey-install-" + [guid]::NewGuid().ToString('N') + '.ps1')
    try {
        # Chocolatey requires TLS 1.2 on older Windows versions
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Write-Output 'Downloading Chocolatey installer...'
        Invoke-WebRequest -Uri $uri -OutFile $installer -UseBasicParsing -ErrorAction Stop
        if ((Get-Item -LiteralPath $installer -ErrorAction Stop).Length -eq 0) {
            throw "Downloaded installer is empty: $uri"
        }
        & $installer
    }
    finally {
        Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue
    }

    # Refresh environment variables for the current session
    $chocoInstall = $env:ChocolateyInstall
    if (-not $chocoInstall) { $chocoInstall = [Environment]::GetEnvironmentVariable('ChocolateyInstall', 'Machine') }
    if (-not $chocoInstall) { $chocoInstall = [Environment]::GetEnvironmentVariable('ChocolateyInstall', 'User') }
    if ($chocoInstall) {
        $env:ChocolateyInstall = $chocoInstall
        $module = Join-Path $chocoInstall 'helpers\chocolateyInstaller.psm1'
        if (Test-Path -LiteralPath $module) {
            Import-Module -Name $module -ErrorAction Stop
            if (Get-Command -Name 'Update-SessionEnvironment' -ErrorAction SilentlyContinue) {
                Update-SessionEnvironment
            }
        }
    }
}
catch {
    # Keep the error visible before returning to the menu
    Write-ErrorLine $_.Exception.Message
    Wait-Key
    exit 1
}
