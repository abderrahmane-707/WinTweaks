# Run Chris Titus Tool action
function Invoke-ChrisTitusTool {
    Clear-Host
    Write-Host 'Running Chris Titus tool'
    $exe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $null = Invoke-ConsoleTool -FilePath $exe -Arguments @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', 'iwr -useb https://christitus.com/win | iex')
    Complete-Operation
}
