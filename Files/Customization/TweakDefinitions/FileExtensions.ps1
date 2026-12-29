# File Extensions tweak definition
$script:Tweaks['Extensions'] = @{
    Label = 'File Extensions'; ApplyLabel = 'Show file extensions'; RevertLabel = 'Hide file extensions'
    ApplyFiles  = @('Files\Customization\FileExtensions\ShowFileExtensions.reg')
    RevertFiles = @('Files\Customization\FileExtensions\HideFileExtensions.reg')
}
