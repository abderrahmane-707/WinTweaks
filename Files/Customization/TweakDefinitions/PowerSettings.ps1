# Power Settings tweak definition
$script:Tweaks['PowerSettings'] = @{
    Label = 'Power Settings'
    ApplyLabel = "Add 'Powerful Settings' folder to the Desktop"
    RevertLabel = "Remove 'Powerful Settings' folder from the Desktop"
    ApplyScript  = { Invoke-PowerSettingsAdd }
    RevertScript = { Invoke-PowerSettingsRemove }
}
