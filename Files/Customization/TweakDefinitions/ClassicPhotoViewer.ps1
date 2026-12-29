# Classic Photo Viewer tweak definition
$script:Tweaks['PhotoViewer'] = @{
    Label = 'Classic Photo Viewer'; ApplyLabel = 'Enable classic Windows Photo Viewer'; RevertLabel = 'Disable classic Windows Photo Viewer'
    ApplyScript  = { Invoke-ClassicPhotoViewerEnable }
    RevertScript = { Invoke-ClassicPhotoViewerDisable }
}
