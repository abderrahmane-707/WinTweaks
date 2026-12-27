# Console UI helpers
function Wait-Key {
    param([string]$Message = 'Press any key to continue...')
    Write-Host $Message
    try   { $null = [Console]::ReadKey($true) }
    catch { $null = Read-Host }
}

function Read-YesNo {
    param([Parameter(Mandatory)][string]$Prompt)
    Write-Host -NoNewline "$Prompt [Y/N]: "
    while ($true) {
        try   { $key = [Console]::ReadKey($true).KeyChar.ToString().ToUpper() }
        catch {
            $answer = Read-Host
            if ($null -eq $answer) { return $false }   # No interactive input available
            $key = ((($answer.Trim()) + ' ').ToUpper())[0].ToString()
        }
        if ($key -eq 'Y') { Write-Host 'Y'; return $true }
        if ($key -eq 'N') { Write-Host 'N'; return $false }
    }
}

function Confirm-Action {
    param([Parameter(Mandatory)][string]$Warning)
    Clear-Host
    Write-Host $Warning -ForegroundColor Yellow
    return (Read-YesNo 'Continue anyway?')
}

function Write-ErrorLine {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

function Complete-Operation {
    param([string]$LogFile)
    Write-Host
    if ($LogFile) { Write-Host "More details in: $LogFile" }
    Write-Host
    Write-Host 'The operation is done.'
    Wait-Key
}

function Request-Restart {
    Write-Host
    if (Read-YesNo 'Do you want to restart your computer?') {
        Write-Host 'Your computer will restart in 5 seconds'
        $null = Invoke-Native -FilePath 'shutdown.exe' -Arguments @('/r', '/t', '5')
        Start-Sleep -Seconds 3
    }
}
