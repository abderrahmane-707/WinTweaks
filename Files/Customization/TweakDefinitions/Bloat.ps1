# Bloat Options tweak definition
$script:Tweaks['Bloat'] = @{
    Label = 'Bloat Options'; ApplyLabel = 'Disable unnecessary Windows features'; RevertLabel = 'Restore default Windows features'
    ApplyScript  = { Invoke-BloatDisable }
    RevertScript = { Invoke-BloatRestore }
}
