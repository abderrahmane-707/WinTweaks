# Disable classic Windows Photo Viewer
function Invoke-ClassicPhotoViewerDisable {
    Invoke-RegFiles -LogName 'DisableClassicPhotoViewer' -Message 'Importing registry settings' `
        -RelativePaths 'Files\Customization\ClassicPhotoViewer\RemoveClassicPhotoViewer.reg'
}
