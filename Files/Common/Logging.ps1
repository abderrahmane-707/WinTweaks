# Logging and data filesystem helpers
function New-LogSession {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$Name
    )
    try {
        Confirm-DataRoot
        $dir = Join-Path $script:DataRoot $Category
        $null = New-Item -ItemType Directory -Path $dir -Force
        $path = Join-Path $dir "$Name.log"
        "Start at $(Get-Date -Format 'HH:mm:ss dd/MM/yyyy')`r`n" | Set-Content -LiteralPath $path -Encoding UTF8
        return $path
    }
    catch {
        Write-ErrorLine "Failed to create log file: $($_.Exception.Message)"
        Wait-Key
        return $null
    }
}

function Write-Log {
    param(
        [Parameter(Mandatory)][string]$LogFile,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Message
    )
    Add-Content -LiteralPath $LogFile -Value $Message -Encoding UTF8
}

function Write-Report {
    param(
        [Parameter(Mandatory)][AllowEmptyString()][string]$Text,
        [string]$LogFile
    )
    if ($LogFile) { Write-Log $LogFile $Text } else { Write-Host $Text }
}

function Write-ConsoleLog {
    # Preserve the legacy logger behavior used by info/report scripts:
    # show the line on screen and append it to the log file
    param(
        [Parameter(Mandatory)][string]$LogFile,
        [Parameter(Mandatory)][AllowEmptyString()][string]$Message
    )
    Write-Host $Message
    Write-Log $LogFile $Message
}

function New-TargetFile {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$Name
    )
    try {
        Confirm-DataRoot
        $dir = Join-Path $script:DataRoot $Category
        $null = New-Item -ItemType Directory -Path $dir -Force
        $path = Join-Path $dir $Name
        if (Test-Path -LiteralPath $path) {
            Write-Host
            Write-Host "${path}: Already exists"
            if (-not (Read-YesNo 'Do you want to delete the existing file and start fresh?')) {
                return $null
            }
            Remove-Item -LiteralPath $path -Force
        }
        return $path
    }
    catch {
        Write-ErrorLine "Failed to prepare file: $($_.Exception.Message)"
        Wait-Key
        return $null
    }
}

function New-TargetFolder {
    param(
        [Parameter(Mandatory)][string]$Category,
        [Parameter(Mandatory)][string]$Name
    )
    $path = Join-Path (Join-Path $script:DataRoot $Category) $Name
    Confirm-DataRoot
    if (Test-Path -LiteralPath $path) {
        Write-Host
        Write-Host "${path}: Already exists"
        if (-not (Read-YesNo 'Do you want to delete the existing backup folder and start fresh?')) { return $null }
        Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $path) {
            Write-Host
            Write-ErrorLine "Failed to delete existing folder: $path"
            Wait-Key
            return $null
        }
    }
    try { $null = New-Item -ItemType Directory -Path $path -Force -ErrorAction Stop }
    catch {
        Write-Host
        Write-ErrorLine "Failed to create: $path"
        Wait-Key
        return $null
    }
    return $path
}

function Initialize-DataRoot {
    try {
        $null = New-Item -ItemType Directory -Path $script:DataRoot -Force -ErrorAction Stop
        $acl = Get-Acl -LiteralPath $script:DataRoot
        $acl.SetAccessRuleProtection($true, $false)
        foreach ($sid in 'S-1-5-32-544', 'S-1-5-18') {
            $identity = New-Object System.Security.Principal.SecurityIdentifier($sid)
            $rule = New-Object System.Security.AccessControl.FileSystemAccessRule(
                $identity, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')
            $acl.AddAccessRule($rule)
        }
        Set-Acl -LiteralPath $script:DataRoot -AclObject $acl -ErrorAction Stop
    }
    catch {
        Write-Host "[WARNING] Could not restrict access to $($script:DataRoot): $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

function Confirm-DataRoot {
    if (-not (Test-Path -LiteralPath $script:DataRoot)) { Initialize-DataRoot }
}
