# Enable classic Windows Photo Viewer
function Invoke-ClassicPhotoViewerEnable {
    Invoke-RegFiles -LogName 'EnableClassicPhotoViewer' -Message 'Importing registry settings' `
        -RelativePaths 'Files\Customization\ClassicPhotoViewer\RestoreClassicPhotoViewer.reg'
}
