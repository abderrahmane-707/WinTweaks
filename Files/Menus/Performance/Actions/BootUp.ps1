# Boot Up action (apply or restore boot-up registry settings)
function Invoke-BootUpAction {
    Show-BinaryChoice `
        -Option1Label  'Apply boot-up tweaks' `
        -Option1Action {
            Invoke-RegProfile -Category 'Performance' -LogName 'BootTweaks' `
                -RelativePath 'Files\Performance\BootUp\BootTweaks.reg' `
                -Message 'Importing boot-up tweaks registry settings'
        } `
        -Option2Label 'Restore default boot-up settings' `
        -Option2Action {
            Invoke-RegProfile -Category 'Performance' -LogName 'DefaultBootSettings' `
                -RelativePath 'Files\Performance\BootUp\DefaultBootSettings.reg' `
                -Message 'Importing default boot-up registry settings'
        }
}
