param (
    [Parameter(Position = 0)]
    [string]$FolderPath,
    
    [Parameter(Position = 1)]
    [string]$LogPath
)

. (Join-Path $PSScriptRoot '..\Common\Init.ps1')

$FolderPath = $FolderPath.TrimEnd('\')

# Output archive path
$ZipPath = "$FolderPath.zip"

# Check for the presence of a compressed file and prompt for deletion
if (Test-Path $ZipPath) {
    $ZipFileName = Split-Path $ZipPath -Leaf
    
    # Request confirmation for deletion
    choice /C YN /N /M "`n$ZipFileName already exists. Do you want to replace the existing archive? (Y/N): "
    
    if ($LASTEXITCODE -eq 2) {
        Write-ConsoleLog $LogPath "Keeping the existing archive. Compression cancelled"
        exit 0
    }
}

# Get source size
$FolderSize = Get-FolderSize -Path $FolderPath
$FormattedFolderSize = Format-Size -Bytes $FolderSize -Style FileSize

# Create ZIP archive
Write-ConsoleLog $LogPath "`nCompressing hive files"
try {
    Compress-Archive `
        -Path "$FolderPath\*" `
        -DestinationPath $ZipPath `
        -CompressionLevel Optimal `
        -Force `
        -ErrorAction Stop
}
catch {
    Write-ConsoleLog $LogPath "Compression failed - $_"
    exit 1
}

# Verify archive creation
if (Test-Path $ZipPath) {

    # Get archive size
    $ZipSize = (Get-Item $ZipPath).Length
    $FormattedZipSize = Format-Size -Bytes $ZipSize -Style FileSize

    # Make sure the archive is not empty/corrupt before deleting the source folder
    if ($ZipSize -le 0) {
        Write-ConsoleLog $LogPath "Archive '$ZipPath' was created but is empty. Keeping source folder and aborting"
        exit 1
    }

    # Remove temporary source folder
    Write-ConsoleLog $LogPath "Deleting $FolderPath"
    try {
        Remove-Item $FolderPath -Recurse -Force -ErrorAction Stop
    }
    catch {
        Write-ConsoleLog $LogPath "Failed to delete source folder '$FolderPath' - $_"
        exit 1
    }

    # Display summary
    Write-ConsoleLog $LogPath "`nSize Before compress: $FormattedFolderSize"
    Write-ConsoleLog $LogPath "Size After compress:  $FormattedZipSize"
    Write-ConsoleLog $LogPath "`nBackup saved in: $ZipPath"
}
else {
    Write-ConsoleLog $LogPath "Archive was not created"
    exit 1
}
