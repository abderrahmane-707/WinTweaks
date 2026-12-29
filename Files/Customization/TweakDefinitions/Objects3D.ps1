# 3D Objects tweak definition
$script:Tweaks['Objects3D'] = @{
    Label = '3D Objects'; ApplyLabel = 'Hide 3D Objects folder'; RevertLabel = 'Show 3D Objects folder'
    ApplyFiles  = @('Files\Customization\3DObjects\Hide3DObjects.reg')
    RevertFiles = @('Files\Customization\3DObjects\Show3DObjects.reg')
}
