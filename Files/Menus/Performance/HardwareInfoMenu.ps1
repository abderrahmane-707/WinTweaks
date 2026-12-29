# Hardware Info submenu
function Invoke-HardwareInfoMenu {
    $items = @(
        New-MenuItem 'CPU'         { Invoke-HardwareCPU }
        New-MenuItem 'GPU'         { Invoke-HardwareGPU }
        New-MenuItem 'Hard Disk'   { Invoke-HardwareHardDisk }
        New-MenuItem 'RAM'         { Invoke-HardwareRAM }
        New-MenuItem 'Motherboard' { Invoke-HardwareMotherboard }
        New-MenuItem 'Battery'     { Invoke-HardwareBattery }
    )
    Invoke-Menu -Title 'HW Info' -Items $items
}
