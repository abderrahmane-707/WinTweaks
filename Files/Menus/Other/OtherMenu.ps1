# Other menu
function Invoke-OtherMenu {
    $items = @(
        New-MenuItem 'Run Chris Titus Tool' { Invoke-ChrisTitusTool }
        New-MenuItem 'Delete Script Data' { Invoke-DeleteScriptData }
    )
    Invoke-Menu -Title 'Other' -Items $items
}
