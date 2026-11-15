@echo off
setlocal EnableExtensions EnableDelayedExpansion
title WinTweaks

:: Check for administrator privileges
fltmc >nul 2>&1
if errorlevel 1 (
    echo This script must be run with Administrator privileges
    pause
    exit /b 1
)

:: Go to script's directory
pushd "%~dp0" || (echo [ERROR] Cannot access the script folder & pause & exit /b 1)

:MAIN_MENU
cls
echo.
echo                                                           \\^^!//
echo                                                           (o o)
echo                        -------------------------------oOOo-(_)-oOOo-------------------------------
echo.
echo                            [1] Performance                                        [2] Security
echo.
echo                            [3] Network                                            [4] Packages
echo.
echo                            [5] Customization                                      [6] System
echo.
echo                            [7] Tools                                              [8] Other
echo.
echo                                                          [0] Exit
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto PERFORMANCE_MENU
if "!choice!"=="2" goto PRIVACY_SECURITY_MENU
if "!choice!"=="3" goto NETWORK_MENU
if "!choice!"=="4" goto PACKAGES_MENU
if "!choice!"=="5" goto CUSTOMIZATION_MENU
if "!choice!"=="6" goto SYSTEM_MENU
if "!choice!"=="7" goto TOOLS_MENU
if "!choice!"=="8" goto OTHER_MENU
if "!choice!"=="0" (popd & exit /b)

call :INVALID "(0-8)" & goto MAIN_MENU


:PERFORMANCE_MENU
cls
echo.
echo.
echo                        ------------------------------- Performance -------------------------------
echo.
echo                          [1] Services                                         [2] Scheduled Tasks
echo.
echo                          [3] Boot Up                                          [4] Clean Up
echo.
echo                          [5] Power Plan                                       [6] Hardware Info
echo.
echo                                                         [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto SERVICES_MENU
if "!choice!"=="2" (
    set "SM_APPLY=TASKS_DISABLE"
    set "SM_REVERT=TASKS_ENABLE"
    set "SM_APPLY_LABEL=Disable unnecessary scheduled tasks"
    set "SM_REVERT_LABEL=Enable previously disabled scheduled tasks"
    set "SM_BACK=PERFORMANCE_MENU"
    goto SUB_MENU
)
if "!choice!"=="3" (
    set "SM_APPLY=BOOT_APPLY"
    set "SM_REVERT=BOOT_RESTORE"
    set "SM_APPLY_LABEL=Apply boot-up tweaks"
    set "SM_REVERT_LABEL=Restore default boot-up settings"
    set "SM_BACK=PERFORMANCE_MENU"
    goto SUB_MENU
)
if "!choice!"=="4" goto CLEAN_UP
if "!choice!"=="5" goto POWER_PLAN_MENU
if "!choice!"=="6" goto HW_INFO_MENU
if "!choice!"=="0" goto MAIN_MENU

call :INVALID "(0-6)" & goto PERFORMANCE_MENU

:SERVICES_MENU
cls
echo.
echo.
echo                        -------------------------------- Services ---------------------------------
echo.
echo                          [1] Services Tweaks                                [2] Services Tweaks (Safe)
echo.
echo                          [3] Default Services                               [4] Export Services
echo.
echo                                                          [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" (
    set "FILE=Files\Performance\ServicesTweaks.txt"
    set "MSG=Tweaking Windows services"
    set "LOG=ServicesTweaks"
    goto SET_SERVICES
)
if "!choice!"=="2" (
    set "FILE=Files\Performance\SafeServicesTweaks.txt"
    set "MSG=Tweaking Windows services in safe mode"
    set "LOG=SafeServicesTweaks"
    goto SET_SERVICES
)
if "!choice!"=="3" (
    set "FILE=Files\Performance\DefaultServices.txt"
    set "MSG=Restoring Windows services to default startup"
    set "LOG=DefaultServices"
    goto SET_SERVICES
)
if "!choice!"=="4" goto EXPORT_SERVICES
if "!choice!"=="0" goto PERFORMANCE_MENU

call :INVALID "(0-4)" & goto SERVICES_MENU

:SET_SERVICES
call :PATH_DIR "Performance" "%LOG%" || goto SERVICES_MENU
echo.
echo %MSG%
for /f "usebackq tokens=1,2 delims=," %%A in ("%FILE%") do (
    set "SERVICE_NAME=%%A"
    set "SERVICE_STATUS=%%B"

    sc config "!SERVICE_NAME!" start= !SERVICE_STATUS! >nul 2>&1
    if !errorlevel! equ 0 (
        echo [SUCCESS]: !SERVICE_NAME! _ !SERVICE_STATUS! >> "%LOG_FILE%"
    ) else if !errorlevel! equ 1060 (
        echo [NOT FOUND]: !SERVICE_NAME! >> "%LOG_FILE%"
    ) else (
        echo [FAILED]: !SERVICE_NAME! _ !SERVICE_STATUS! >> "%LOG_FILE%"
    )
)
call :LOG & goto SERVICES_MENU

:EXPORT_SERVICES
call :CREATE_FILE "Performance" "ServiceStartupStatus.log"
if errorlevel 1 (
    echo.
    echo The operation was cancelled
    pause
    goto SERVICES_MENU
)

echo.
echo Exporting service startup status
powershell -Command "Get-Service | Sort-Object Name | ForEach-Object { Write-Output ($_.Name + ',' + $_.StartType) }" >> "%TARGET_FILE%" 2>&1

echo.
echo Service startup status file saved in: %TARGET_FILE%
call :GO & goto SERVICES_MENU

:TASKS_DISABLE
call :PATH_DIR "Performance" "DisableScheduledTasks" || goto PERFORMANCE_MENU
echo.
echo Disabling unnecessary scheduled tasks
call :SET_TASKS "disable" "Files\Performance\TasksList.txt"
call :LOG & goto PERFORMANCE_MENU

:TASKS_ENABLE
call :PATH_DIR "Performance" "EnableScheduledTasks" || goto PERFORMANCE_MENU
echo.
echo Enabling previously disabled scheduled tasks
call :SET_TASKS "enable" "Files\Performance\TasksList.txt"
call :LOG & goto PERFORMANCE_MENU

:BOOT_APPLY
call :PATH_DIR "Performance" "BootTweaks" || goto PERFORMANCE_MENU
echo.
echo Importing boot-up tweaks registry settings
reg import "Files\Performance\BootTweaks.reg" >> "%LOG_FILE%" 2>&1

call :LOG & goto PERFORMANCE_MENU

:BOOT_RESTORE
call :PATH_DIR "Performance" "DefaultBootSettings" || goto PERFORMANCE_MENU
echo.
echo Importing default boot-up registry settings
reg import "Files\Performance\DefaultBootSettings.reg" >> "%LOG_FILE%" 2>&1

call :LOG & goto PERFORMANCE_MENU

:CLEAN_UP
cls
call :RUNNING_BROWSERS
if "!BROWSERS_OPEN!"=="1" (
    call :CHOICE "Close browsers to clean them?"
    echo.
    if errorlevel 2 (
        echo Skipping browser cleanup
    ) else (
        call :CLOSE_BROWSERS
    )
)

call :CLEAN_BROWSER_CACHES
call :CLEANING_FUNCTION
call :GO & goto PERFORMANCE_MENU

:POWER_PLAN_MENU
cls
echo.
echo.
echo                        ------------------------------- Power Plan --------------------------------
echo.
echo                           [1] Ultimate Performance                          [2] High Performance
echo.
echo                           [3] Balanced                                      [4] Power Saver
echo.
echo                           [5] Active Plan                                   [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" (
    set "SM_APPLY=ULTIMATE_PLAN_ADD"
    set "SM_REVERT=ULTIMATE_PLAN_REMOVE"
    set "SM_APPLY_LABEL=Add Ultimate Performance plan"
    set "SM_REVERT_LABEL=Remove Ultimate Performance plan"
    set "SM_BACK=POWER_PLAN_MENU"
    goto SUB_MENU
)
if "!choice!"=="2" (call :SET_POWER_PLAN "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c" "High Performance" & goto POWER_PLAN_MENU)
if "!choice!"=="3" (call :SET_POWER_PLAN "381b4222-f694-41f0-9685-ff5bb260df2e" "Balanced"         & goto POWER_PLAN_MENU)
if "!choice!"=="4" (call :SET_POWER_PLAN "a1841308-3541-4fab-bc81-f71556f20b4a" "Power Saver"       & goto POWER_PLAN_MENU)
if "!choice!"=="5" goto ACTIVE_PLAN
if "!choice!"=="0" goto PERFORMANCE_MENU

call :INVALID "(0-5)" & goto POWER_PLAN_MENU

:ULTIMATE_PLAN_ADD
call :RUN_PS1 "Performance\AddUltimatePerformance.ps1"
call :GO & goto POWER_PLAN_MENU

:ULTIMATE_PLAN_REMOVE
call :RUN_PS1 "Performance\RemoveUltimatePerformance.ps1"
call :GO & goto POWER_PLAN_MENU

:ACTIVE_PLAN
cls
call :RUN_PS1 "Performance\ActivePlan.ps1"
call :GO & goto POWER_PLAN_MENU

:HW_INFO_MENU
cls
echo.
echo.
echo                        --------------------------------- HW Info ---------------------------------
echo.
echo                           [1] CPU                                                    [2] GPU
echo.
echo                           [3] Hard Disk                                              [4] RAM
echo.
echo                           [5] Motherboard                                            [6] Battery
echo.
echo                                                         [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" (call :INFO_SCRIPT "Performance" "CPUInfo"         & goto HW_INFO_MENU)
if "!choice!"=="2" (call :INFO_SCRIPT "Performance" "GPUInfo"         & goto HW_INFO_MENU)
if "!choice!"=="3" (call :INFO_SCRIPT "Performance" "HardDiskInfo"    & goto HW_INFO_MENU)
if "!choice!"=="4" (call :INFO_SCRIPT "Performance" "MemoryInfo"      & goto HW_INFO_MENU)
if "!choice!"=="5" (call :INFO_SCRIPT "Performance" "MotherboardInfo" & goto HW_INFO_MENU)
if "!choice!"=="6" goto BATTERY_INFO
if "!choice!"=="0" goto PERFORMANCE_MENU

call :INVALID "(0-6)" & goto HW_INFO_MENU

:BATTERY_INFO
call :MKDIR_PROMPT "%PROGRAMDATA%\WinTweaks\Performance" || goto HW_INFO_MENU
set "BATTERY_REPORT=%MKDIR_DIR%\BatteryReport.html"

cls
echo Creating battery report
powercfg /batteryreport /output "%BATTERY_REPORT%"
if %errorlevel% equ 0 (
    echo.
    call :CHOICE "Do you want to open the battery report in your default HTML viewer?"
    if !errorlevel! equ 1 start "" "%BATTERY_REPORT%"
)
call :GO & goto HW_INFO_MENU


:PRIVACY_SECURITY_MENU
cls
echo.
echo.
echo                        --------------------------- Privacy and Security --------------------------
echo.
echo                          [1] Windows Telemetry                               [2] Privacy Cleanup
echo.
echo                          [3] Windows Updates                                 [4] Enhance Security
echo.
echo                          [5] Group Policies                                  [6] Security Info
echo.
echo                                                         [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" (
    set "SM_APPLY=TELEMETRY_DISABLE"
    set "SM_REVERT=TELEMETRY_RESTORE"
    set "SM_APPLY_LABEL=Disable Windows telemetry"
    set "SM_REVERT_LABEL=Restore default Windows telemetry"
    set "SM_BACK=PRIVACY_SECURITY_MENU"
    goto SUB_MENU
)
if "!choice!"=="2" goto PRIVACY_CLEANUP
if "!choice!"=="3" goto WINDOWS_UPDATES_MENU
if "!choice!"=="4" (
    set "SM_APPLY=SECURITY_ENHANCE"
    set "SM_REVERT=SECURITY_RESTORE"
    set "SM_APPLY_LABEL=Enhance system security"
    set "SM_REVERT_LABEL=Restore default system security"
    set "SM_BACK=PRIVACY_SECURITY_MENU"
    goto SUB_MENU
)
if "!choice!"=="5" (
    set "SM_APPLY=POLICIES_REMOVE"
    set "SM_REVERT=POLICIES_RESTORE"
    set "SM_APPLY_LABEL=Remove all policy settings"
    set "SM_REVERT_LABEL=Restore all policy settings (from backup files)"
    set "SM_BACK=PRIVACY_SECURITY_MENU"
    goto SUB_MENU
)
if "!choice!"=="6" (call :INFO_SCRIPT "Security" "SecurityInfo" & goto PRIVACY_SECURITY_MENU)
if "!choice!"=="0" goto MAIN_MENU

call :INVALID "(0-6)" & goto PRIVACY_SECURITY_MENU

:TELEMETRY_DISABLE
call :PATH_DIR "Security" "DisableTelemetry" || goto PRIVACY_SECURITY_MENU
call :CREATE_FILE "Security" "HostsOriginal"
if errorlevel 1 (
    echo.
    echo The operation was cancelled
    pause
    goto PRIVACY_SECURITY_MENU
)

set "HOSTS_PATH=%SYSTEMROOT%\System32\drivers\etc\hosts"

echo.
echo Disabling Windows telemetry via registry
reg import "Files\Security\DisableTelemetry.reg" >> "%LOG_FILE%" 2>&1

echo Disabling Windows telemetry services
call :SC_EACH disabled "DiagTrack" "dmwappushsvc" "WerSvc" >> "%LOG_FILE%" 2>&1

echo Backing up original Hosts file
copy /y "%HOSTS_PATH%" "%TARGET_FILE%" >> "%LOG_FILE%" 2>&1

echo Blocking Windows telemetry and trash domains
for /f "usebackq delims=" %%L in ("Files\Security\TrackingDomains.txt") do (
    findstr /X /L /C:"%%L" "%HOSTS_PATH%" >nul
    if !errorlevel! neq 0 (
        >>"%HOSTS_PATH%" echo %%L
    )
)

echo Flushing DNS cache
ipconfig /flushdns >> "%LOG_FILE%" 2>&1
call :LOG & goto PRIVACY_SECURITY_MENU

:TELEMETRY_RESTORE
call :PATH_DIR "Security" "DefaultTelemetry" || goto PRIVACY_SECURITY_MENU

set "HOSTS_PATH=%SYSTEMROOT%\System32\drivers\etc\hosts"
set "TEMP_FILE=%TEMP%\HostsClean.txt"

echo.
echo Restoring default telemetry registry settings
reg import "Files\Security\DefaultTelemetry.reg" >> "%LOG_FILE%" 2>&1

echo Setting telemetry services to manual startup
call :SC_EACH demand "DiagTrack" "dmwappushsvc" "WerSvc" >> "%LOG_FILE%" 2>&1

echo Removing telemetry and trash domain entries from the Hosts file
findstr /V /X /L /G:"Files\Security\TrackingDomains.txt" "%HOSTS_PATH%" > "%TEMP_FILE%"
copy /y "%TEMP_FILE%" "%HOSTS_PATH%" >> "%LOG_FILE%" 2>&1
del "%TEMP_FILE%" >nul 2>&1

echo Flushing DNS cache
ipconfig /flushdns >> "%LOG_FILE%" 2>&1
call :LOG & goto PRIVACY_SECURITY_MENU

:PRIVACY_CLEANUP
call :CONFIRM "WARNING: This will PERMANENTLY DELETE browser data, logs, and privacy-related information"
if errorlevel 2 goto PRIVACY_SECURITY_MENU

echo.
call :RUNNING_BROWSERS
if "!BROWSERS_OPEN!"=="1" (
    call :CLOSE_BROWSERS
)

call :FOR_EACH_CHROMIUM :DELETE_CHROMIUM_DATA
call :DELETE_FOLDERS "Cleaning Firefox roaming user data" "%APPDATA%\Mozilla\Firefox"
call :DELETE_FOLDERS "Cleaning Firefox local user data" "%LOCALAPPDATA%\Mozilla\Firefox"

echo Cleaning registry entries
reg import "Files\Security\PrivacyCleanup.reg" >nul 2>&1

echo Stopping services
call :NET_EACH stop "BITS" "wuauserv" "DiagTrack"

:: Transfer ownership to the Administrators group (SID S-1-5-32-544, language independent) and grant full privileges
echo Cleaning system log files
for %%F in ("%SYSTEMROOT%\Logs" "%SYSTEMROOT%\System32\LogFiles") do (
    if exist "%%~F" (
        takeown /f "%%~F" /a /r /d y >nul 2>&1
        icacls "%%~F" /grant *S-1-5-32-544:F /t /c /q >nul 2>&1
        del /f /q /s /a "%%~F\*" >nul 2>&1

        for /d %%D in ("%%~F\*") do (
            rd /s /q "%%~D" >nul 2>&1
        )
    )
)

echo Starting services
call :NET_EACH start "BITS" "wuauserv" "DiagTrack"

echo Cleaning all Windows Event Logs
for /f "tokens=*" %%L in ('wevtutil el 2^>nul') do (
    wevtutil clear-log "%%L" >nul 2>&1
)

echo Deleting NTFS Change Journal (USN Journal)
fsutil usn deletejournal /D %SystemDrive% >nul 2>&1

echo Clearing clipboard content
echo. | clip >nul

echo Flushing DNS cache
ipconfig /flushdns >nul 2>&1

echo Running Disk Cleanup
cleanmgr.exe /d "%SYSTEMDRIVE%" /VERYLOWDISK

call :CLEANING_FUNCTION
call :GO & goto PRIVACY_SECURITY_MENU

:WINDOWS_UPDATES_MENU
cls
echo.
echo.
echo                        ------------------------------ Windows Updates ----------------------------
echo.
echo                           [1] Disable Updates                               [2] Enable Updates
echo.
echo                           [3] Reset / Repair Updates                        [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto UPDATES_DISABLE
if "!choice!"=="2" goto UPDATES_ENABLE
if "!choice!"=="3" goto UPDATES_RESET
if "!choice!"=="0" goto PRIVACY_SECURITY_MENU

call :INVALID "(0-3)" & goto WINDOWS_UPDATES_MENU

:UPDATES_DISABLE
call :PATH_DIR "Security" "DisableUpdates" || goto WINDOWS_UPDATES_MENU

echo.
echo Disabling Windows Updates via registry
reg import "Files\Security\DisableUpdates.reg" >> "%LOG_FILE%" 2>&1

echo Disabling Windows Update services
call :SC_EACH disabled "BITS" "UsoSvc" "wuauserv" >> "%LOG_FILE%" 2>&1

echo Stopping Windows Update services
call :NET_EACH stop "BITS" "UsoSvc" "wuauserv" >> "%LOG_FILE%" 2>&1

call :DELETE_FOLDERS "Deleting SoftwareDistribution folder" "%SYSTEMROOT%\SoftwareDistribution" "%LOG_FILE%"
call :DELETE_FILES "Deleting Windows Update log file" "%SYSTEMROOT%\WindowsUpdate.log" "%LOG_FILE%"
call :LOG & goto WINDOWS_UPDATES_MENU

:UPDATES_ENABLE
call :PATH_DIR "Security" "DefaultUpdates" || goto WINDOWS_UPDATES_MENU

echo.
echo Restoring default Windows Update registry settings
reg import "Files\Security\DefaultUpdates.reg" >> "%LOG_FILE%" 2>&1

echo Restoring Windows Update services to default startup
call :SC_CONFIGURE "UsoSvc" "delayed-auto" >> "%LOG_FILE%" 2>&1
call :SC_EACH demand "BITS" "wuauserv" >> "%LOG_FILE%" 2>&1

call :LOG & goto WINDOWS_UPDATES_MENU

:UPDATES_RESET
call :CONFIRM "WARNING: This will purge all Windows Update data and reset security policies"
if errorlevel 2 goto WINDOWS_UPDATES_MENU

call :PATH_DIR "Security" "ResetUpdates" || goto WINDOWS_UPDATES_MENU

echo.
echo Resetting Windows Update registry keys to default
reg import "Files\Security\ResetUpdates.reg" >> "%LOG_FILE%" 2>&1

echo Stopping Windows Update services
call :NET_EACH stop "BITS" "CryptSvc" "DoSvc" "UsoSvc" "WaaSMedicSvc" "wuauserv" "WinHttpAutoProxySvc" >> "%LOG_FILE%" 2>&1

call :DELETE_FOLDERS "Deleting SoftwareDistribution folder" "%SYSTEMROOT%\SoftwareDistribution" "%LOG_FILE%"
call :DELETE_FOLDERS "Deleting Catroot2 folder" "%SYSTEMROOT%\System32\catroot2" "%LOG_FILE%"
call :DELETE_FILES "Clearing BITS queue manager data files" "%ALLUSERSPROFILE%\Microsoft\Network\Downloader\qmgr*.dat" "%LOG_FILE%"
call :DELETE_FILES "Deleting Windows Update log file" "%SYSTEMROOT%\WindowsUpdate.log" "%LOG_FILE%"

echo Resetting security descriptors for BITS and wuauserv services
sc sdset bits D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWLOCRRC;;;AU)(A;;CCLCSWRPWPDTLOCRRC;;;PU) >> "%LOG_FILE%" 2>&1
sc sdset wuauserv D:(A;;CCLCSWRPWPDTLOCRRC;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWLOCRRC;;;AU)(A;;CCLCSWRPWPDTLOCRRC;;;PU) >> "%LOG_FILE%" 2>&1

echo Re-registering critical system libraries
for %%D in (atl.dll urlmon.dll mshtml.dll shdocvw.dll browseui.dll jscript.dll vbscript.dll scrrun.dll msxml.dll msxml3.dll msxml6.dll actxprxy.dll softpub.dll wintrust.dll dssenh.dll rsaenh.dll gpkcsp.dll sccbase.dll slbcsp.dll cryptdlg.dll oleaut32.dll ole32.dll shell32.dll initpki.dll wuapi.dll wuaueng.dll wups.dll wups2.dll qmgr.dll qmgrprxy.dll wucltux.dll muweb.dll) do (
    if exist "%windir%\System32\%%D" regsvr32 /s "%windir%\System32\%%D" >> "%LOG_FILE%" 2>&1
)

echo Applying default security policy baseline
secedit /configure /cfg "%SYSTEMROOT%\inf\defltbase.inf" /db "%TEMP%\defltbase.sdb" /verbose >> "%LOG_FILE%" 2>&1

echo Clearing all BITS download jobs
bitsadmin /reset /allusers >> "%LOG_FILE%" 2>&1

echo Restoring Windows Update services to default startup
call :SC_CONFIGURE "CryptSvc" "auto" >> "%LOG_FILE%" 2>&1
call :SC_EACH delayed-auto "UsoSvc" "DoSvc" >> "%LOG_FILE%" 2>&1
call :SC_EACH demand "BITS" "WaaSMedicSvc" "wuauserv" "WinHttpAutoProxySvc" >> "%LOG_FILE%" 2>&1

echo Resetting TCP/IP stack, Winsock, and proxies
netsh int ip reset >> "%LOG_FILE%" 2>&1
netsh winsock reset >> "%LOG_FILE%" 2>&1
netsh winhttp reset proxy >> "%LOG_FILE%" 2>&1

echo Flushing DNS cache
ipconfig /flushdns >> "%LOG_FILE%" 2>&1

echo Releasing IP addresses
ipconfig /release >> "%LOG_FILE%" 2>&1

echo Renewing IP addresses
ipconfig /renew >> "%LOG_FILE%" 2>&1

echo Registering DNS name
ipconfig /registerdns >> "%LOG_FILE%" 2>&1

call :RESTART
call :LOG & goto WINDOWS_UPDATES_MENU

:SECURITY_ENHANCE
call :PATH_DIR "Security" "EnhanceSecurity" || goto PRIVACY_SECURITY_MENU

echo.
echo Applying security hardening registry settings
reg import "Files\Security\EnhanceSecurity.reg" >> "%LOG_FILE%" 2>&1

echo Disabling unsafe Windows features
call :RUN_PS1 "Security\DisableUnsafeFeature.ps1" "%LOG_FILE%"

echo Disabling unsafe Windows services
call :NET_EACH stop "mrxsmb10" "RemoteRegistry" "SNMP" "SNMPTRAP" >> "%LOG_FILE%" 2>&1
call :SC_EACH disabled "mrxsmb10" "RemoteRegistry" "SNMP" "SNMPTRAP" >> "%LOG_FILE%" 2>&1

echo Removing temporary default user account
net user defaultuser0 /delete >> "%LOG_FILE%" 2>&1

call :LOG & goto PRIVACY_SECURITY_MENU

:SECURITY_RESTORE
echo.
echo Restoring default Windows security registry settings
reg import "Files\Security\DefaultSecurity.reg"

call :GO & goto PRIVACY_SECURITY_MENU

:POLICIES_REMOVE
call :CONFIRM "WARNING: This will RESET all Group Policy settings to system defaults"
if errorlevel 2 goto PRIVACY_SECURITY_MENU

call :CREATE_FOLDER "Security" "GroupPolicyBackup"
if errorlevel 1 goto PRIVACY_SECURITY_MENU

call :PATH_DIR "Security" "RemoveAllPolicies" || goto PRIVACY_SECURITY_MENU

set "GP_DIR=%WinDir%\System32\GroupPolicy"
set "GPU_DIR=%WinDir%\System32\GroupPolicyUsers"

set "GP_KEY=HKLM\Software\Policies"
set "GPU_KEY=HKCU\Software\Policies"

set "INF_FILE=%SYSTEMROOT%\inf\defltbase.inf"
set "SEC_BACKUP=%TARGET_FOLDER%\SecurityBackup.inf"

set "DEFLTBASE_INF=1"
set "SEC_POL_SUCCESS=1"

echo.
call :BACKUP_POLICY_KEY "%GP_KEY%" "%TARGET_FOLDER%\HKLM_Policies_Backup.reg" "HKLM"
call :BACKUP_POLICY_KEY "%GPU_KEY%" "%TARGET_FOLDER%\HKCU_Policies_Backup.reg" "HKCU"

if exist "%INF_FILE%" (
    set "DEFLTBASE_INF=0"
    echo Backing up current security policies
    secedit /export /cfg "%SEC_BACKUP%" >> "%LOG_FILE%" 2>&1
    if errorlevel 1 (
        set "SEC_POL_SUCCESS=0"
        echo [ERROR] Failed to back up: %INF_FILE%
        echo Skipping baseline security reset
        echo.
    )
)

call :MOVE_FOLDER "%GP_DIR%" "%TARGET_FOLDER%\GroupPolicy" "Moving and backing up GroupPolicy folder" "move"
call :MOVE_FOLDER "%GPU_DIR%" "%TARGET_FOLDER%\GroupPolicyUsers" "Moving and backing up GroupPolicyUsers folder" "move"

call :DELETE_POLICY_KEY "%GP_KEY%" "HKLM"
call :DELETE_POLICY_KEY "%GPU_KEY%" "HKCU"

if "!DEFLTBASE_INF!"=="0" if "!SEC_POL_SUCCESS!"=="1" (
    echo Applying default security policy baseline
    secedit /configure /cfg "%INF_FILE%" /db "%TEMP%\defltbase.sdb" /verbose >> "%LOG_FILE%" 2>&1
    if errorlevel 1 (
        echo [ERROR] Failed to apply default security policy baseline
    )
)

echo.
echo Applying Group Policy update
gpupdate /force >nul 2>&1

echo Backup files saved in: %TARGET_FOLDER%
call :LOG & goto PRIVACY_SECURITY_MENU

:POLICIES_RESTORE
call :CONFIRM "WARNING: Restoring previous Group Policy settings will overwrite current changes"
if errorlevel 2 goto PRIVACY_SECURITY_MENU

call :PATH_DIR "Security" "RestoreAllPolicies" || goto PRIVACY_SECURITY_MENU

set "TARGET_FOLDER=%MKDIR_DIR%\GroupPolicyBackup"

set "GP_DIR=%WinDir%\System32\GroupPolicy"
set "GPU_DIR=%WinDir%\System32\GroupPolicyUsers"

set "BACKUP_GP=%TARGET_FOLDER%\GroupPolicy"
set "BACKUP_GPU=%TARGET_FOLDER%\GroupPolicyUsers"

set "HKLM_POL_BACKUP=%TARGET_FOLDER%\HKLM_Policies_Backup.reg"
set "HKCU_POL_BACKUP=%TARGET_FOLDER%\HKCU_Policies_Backup.reg"
set "SEC_BACKUP=%TARGET_FOLDER%\SecurityBackup.inf"

for %%F in (
    "%BACKUP_GP%"
    "%BACKUP_GPU%"
    "%HKLM_POL_BACKUP%"
    "%HKCU_POL_BACKUP%"
    "%SEC_BACKUP%"
) do (
    if exist "%%~F" goto :FOUND_POLICIES_BACKUP
)

echo No backup files found to restore
call :LOG & goto PRIVACY_SECURITY_MENU

:FOUND_POLICIES_BACKUP
call :MOVE_FOLDER "%BACKUP_GP%" "%GP_DIR%" "Restoring GroupPolicy folder" "restore"
call :MOVE_FOLDER "%BACKUP_GPU%" "%GPU_DIR%" "Restoring GroupPolicyUsers folder" "restore"

call :IMPORT_REG_BACKUP "%HKLM_POL_BACKUP%" "Restoring HKLM Policies registry keys"
call :IMPORT_REG_BACKUP "%HKCU_POL_BACKUP%" "Restoring HKCU Policies registry keys"

if exist "%SEC_BACKUP%" (
    echo Restoring security policy baseline
    secedit /configure /cfg "%SEC_BACKUP%" /db "%TEMP%\defltbase.sdb" /verbose >> "%LOG_FILE%" 2>&1
    if errorlevel 1 (
        echo [ERROR] Failed to restore: %SEC_BACKUP%
    )
)

gpupdate /force >nul 2>&1
call :GO & goto PRIVACY_SECURITY_MENU


:NETWORK_MENU
cls
echo.
echo.
echo                        --------------------------------- Network ---------------------------------
echo.
echo                          [1] Reset Network                                   [2] Wi-Fi Passwords
echo.
echo                          [3] Change DNS                                      [4] Network Info
echo.
echo                                                         [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto NETWORK_RESET
if "!choice!"=="2" goto WIFI_PASSWORDS
if "!choice!"=="3" goto DNS_MENU
if "!choice!"=="4" (call :INFO_SCRIPT "Network" "NetworkInfo" & goto NETWORK_MENU)
if "!choice!"=="0" goto MAIN_MENU

call :INVALID "(0-4)" & goto NETWORK_MENU

:NETWORK_RESET
call :CONFIRM "WARNING: This will RESET ALL network configurations"
if errorlevel 2 goto NETWORK_MENU

call :PATH_DIR "Network" "NetworkReset" || goto NETWORK_MENU

echo.
echo Flushing DNS and caches
ipconfig /flushdns >> "%LOG_FILE%" 2>&1
nbtstat -RR >> "%LOG_FILE%" 2>&1
arp -d * >> "%LOG_FILE%" 2>&1

echo Stopping network services
call :NET_EACH stop "dot3svc" "netman" "WlanSvc" "WwanSvc" >> "%LOG_FILE%" 2>&1

echo Resetting TCP/IP stack, Winsock, and proxies
netsh int ip reset >> "%LOG_FILE%" 2>&1
netsh winsock reset >> "%LOG_FILE%" 2>&1
netsh winhttp reset proxy >> "%LOG_FILE%" 2>&1
netsh interface ipv6 reset >> "%LOG_FILE%" 2>&1
netsh interface portproxy reset >> "%LOG_FILE%" 2>&1
netsh advfirewall reset >> "%LOG_FILE%" 2>&1
netsh branchcache reset >> "%LOG_FILE%" 2>&1

echo Cleaning IPv6 neighbor and destination cache
netsh interface ipv6 delete neighbors >> "%LOG_FILE%" 2>&1
netsh interface ipv6 delete destinationcache >> "%LOG_FILE%" 2>&1

echo Restoring network services to default startup
call :SC_EACH auto "Dhcp" "dnscache" "nlasvc" "WlanSvc" >> "%LOG_FILE%" 2>&1
call :SC_EACH demand "dot3svc" "netman" "netprofm" "WwanSvc" >> "%LOG_FILE%" 2>&1

echo Starting network services
call :NET_EACH start "dot3svc" "netman" "WlanSvc" "WwanSvc" >> "%LOG_FILE%" 2>&1

:: Wait for services to stabilize before restarting the adapters
timeout /t 3 /nobreak >nul

echo Restarting active network adapters
call :RUN_PS1 "Network\RestartInterfaces.ps1" "%LOG_FILE%"

call :LOG & goto NETWORK_MENU

:DNS_MENU
cls
echo.
echo.
echo                        ------------------------------- DNS Server --------------------------------
echo.
echo                           [1] Google Public                                      [2] Cloudflare
echo.
echo                           [3] Cloudflare Family                                  [4] AdGuard
echo.
echo                           [5] Clean Browsing                                     [6] Quad9
echo.
echo                           [7] OpenDNS                                            [8] Default
echo.
echo                           [9] DNS Server Test                                    [10] DNS Status
echo.
echo                                                         [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" (
    set "DNS_NAME=Google Public DNS"
    set "DNS_IPv4_1=8.8.8.8"
    set "DNS_IPv4_2=8.8.4.4"
    set "DNS_IPv6_1=2001:4860:4860::8888"
    set "DNS_IPv6_2=2001:4860:4860::8844"
    goto SET_DNS
)
if "!choice!"=="2" (
    set "DNS_NAME=Cloudflare DNS"
    set "DNS_IPv4_1=1.1.1.1"
    set "DNS_IPv4_2=1.0.0.1"
    set "DNS_IPv6_1=2606:4700:4700::1111"
    set "DNS_IPv6_2=2606:4700:4700::1001"
    goto SET_DNS
)
if "!choice!"=="3" (
    set "DNS_NAME=Cloudflare Family DNS"
    set "DNS_IPv4_1=1.1.1.3"
    set "DNS_IPv4_2=1.0.0.3"
    set "DNS_IPv6_1=2606:4700:4700::1113"
    set "DNS_IPv6_2=2606:4700:4700::1003"
    goto SET_DNS
)
if "!choice!"=="4" (
    set "DNS_NAME=AdGuard DNS"
    set "DNS_IPv4_1=94.140.14.14"
    set "DNS_IPv4_2=94.140.15.15"
    set "DNS_IPv6_1=2a10:50c0::ad1:ff"
    set "DNS_IPv6_2=2a10:50c0::ad2:ff"
    goto SET_DNS
)
if "!choice!"=="5" (
    set "DNS_NAME=Clean Browsing DNS"
    set "DNS_IPv4_1=185.228.168.168"
    set "DNS_IPv4_2=185.228.169.168"
    set "DNS_IPv6_1=2a0d:2a00:1::"
    set "DNS_IPv6_2=2a0d:2a00:2::"
    goto SET_DNS
)
if "!choice!"=="6" (
    set "DNS_NAME=Quad9 DNS"
    set "DNS_IPv4_1=9.9.9.9"
    set "DNS_IPv4_2=149.112.112.112"
    set "DNS_IPv6_1=2620:fe::fe"
    set "DNS_IPv6_2=2620:fe::9"
    goto SET_DNS
)
if "!choice!"=="7" (
    set "DNS_NAME=OpenDNS"
    set "DNS_IPv4_1=208.67.222.222"
    set "DNS_IPv4_2=208.67.220.220"
    set "DNS_IPv6_1=2620:119:35::35"
    set "DNS_IPv6_2=2620:119:53::53"
    goto SET_DNS
)
if "!choice!"=="8" goto SET_DHCP
if "!choice!"=="9" goto DNS_SERVER_TEST
if "!choice!"=="10" goto DNS_STATUS
if "!choice!"=="0" goto NETWORK_MENU

call :INVALID "(0-10)" & goto DNS_MENU

:SET_DNS
call :PATH_DIR "Network" "DNS" || goto DNS_MENU
echo.
echo Setting %DNS_NAME% on all connected interfaces
call :RUN_PS1 "Network\SetDNS.ps1" ^
    -DnsIPv4Primary "%DNS_IPv4_1%" ^
    -DnsIPv4Secondary "%DNS_IPv4_2%" ^
    -DnsIPv6Primary "%DNS_IPv6_1%" ^
    -DnsIPv6Secondary "%DNS_IPv6_2%"

call :LOG & goto DNS_MENU

:SET_DHCP
cls
call :RUN_PS1 "Network\SetDHCP.ps1"
call :GO & goto DNS_MENU

:DNS_SERVER_TEST
cls
call :RUN_PS1 "Network\DNSTest.ps1"
call :GO & goto DNS_MENU

:DNS_STATUS
cls
call :RUN_PS1 "Network\DNSStatus.ps1"
call :GO & goto DNS_MENU

:WIFI_PASSWORDS
call :CREATE_FILE "Network" "Wi-Fi_Passwords.log"
if errorlevel 1 (
    echo.
    echo The operation was cancelled
    pause
    goto NETWORK_MENU
)

cls
call :RUN_PS1 "Network\WifiPassword.ps1" "%TARGET_FILE%"
echo.
echo Wi-Fi passwords file saved in: %TARGET_FILE%
call :GO & goto NETWORK_MENU


:PACKAGES_MENU
cls
echo.
echo.
echo                        -------------------------------- Packages ---------------------------------
echo.
echo                         [1] Chocolatey                                        [2] Remove ALL MS Apps
echo.
echo                         [3] Packages Info                                     [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto CHOCO_INITIAL
if "!choice!"=="2" goto REMOVE_MS
if "!choice!"=="3" (call :INFO_SCRIPT "Packages" "ProgramsInfo" & goto PACKAGES_MENU)
if "!choice!"=="0" goto MAIN_MENU

call :INVALID "(0-3)" & goto PACKAGES_MENU

:CHOCO_INITIAL
call :WHERE_CHOCO
if errorlevel 1 goto PACKAGES_MENU

:: Initialize
set "ON=(YES)"
set "OFF=(NO)"
set "PKG_FILE=Files\Packages\PackageList.txt"

call :INIT_PACKAGES
if errorlevel 1 (
    pause
    goto PACKAGES_MENU
)
call :TOGGLE_ALL OFF

:CHOCO_MENU
cls
echo.
echo                                                 \\^^!//
echo                                                 (o o)
echo              -------------------------------oOOo-(_)-oOOo-------------------------------
echo                                       Chocolatey Package Manager
echo              ---------------------------------------------------------------------------
echo.
call :RENDER_COLUMNS

echo.
echo    [U] Update Packages
echo    [R] Remove Packages
echo.
echo              ---------------------------------------------------------------------------
echo.
echo                    [A] Select All            [D] Deselect All            [0] Back
echo.

echo Tip: You can select multiple items, e.g. 1,3,5 or 1-5 or 1-3,7,10-12
set "choice="
set /p "choice=--> Select option(s) and press [S] to Start: "

if not defined choice goto CHOCO_MENU
if "!choice!"=="0" goto PACKAGES_MENU
if /i "!choice!"=="S" goto RUN_PACKAGES
if /i "!choice!"=="A" (call :TOGGLE_ALL ON  & goto CHOCO_MENU)
if /i "!choice!"=="D" (call :TOGGLE_ALL OFF & goto CHOCO_MENU)
if /i "!choice!"=="U" goto UPDATE_MENU
if /i "!choice!"=="R" goto REMOVE_MENU

call :MULTI_INPUT
goto CHOCO_MENU

:RUN_PACKAGES
set "sel="
for /L %%i in (1,1,%MAX_PKG%) do (
    if "!OPT%%i!"=="!ON!" (
        for /f "tokens=1 delims=|" %%A in ("!ITEM%%i!") do (
            if not defined sel (
                set "sel=%%A"
            ) else (
                set "sel=!sel! %%A"
            )
        )
    )
)
set "toInstall=!sel!"

call :INSTALL_PKG_LIST
if errorlevel 1 (
    pause
    goto CHOCO_MENU
)

call :GO
call :TOGGLE_ALL OFF
goto CHOCO_MENU

:UPDATE_MENU
call :LIST_MENU "update" "Checking for available updates:" "outdated" "upgrade"
if errorlevel 1 goto CHOCO_MENU
call :GO & goto CHOCO_MENU

:REMOVE_MENU
call :LIST_MENU "remove" "Installed packages:" "list" "uninstall"
if errorlevel 1 goto CHOCO_MENU
call :GO & goto CHOCO_MENU

:REMOVE_MS
call :CONFIRM "WARNING: This will remove ALL Microsoft Store apps"
if errorlevel 2 goto PACKAGES_MENU

call :RUN_PS1 "Packages\Remove_All_MS.ps1"
call :GO & goto PACKAGES_MENU


:CUSTOMIZATION_MENU
cls
echo.
echo.
echo                        ------------------------------ Customization ------------------------------
echo.
echo                           [1] File Explorer                                    [2] Theme
echo.
echo                           [3] Notification                                     [4] Shortcut Arrow
echo.
echo                           [5] Num Lock                                         [6] UTC Time
echo.
echo                           [7] Power Settings                                   [8] Bloat Options
echo.
echo                           [9] Classic Photo Viewer                             [10] Context Menu
echo.
echo                                                          [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto FILE_EXPLORER_MENU
if "!choice!"=="2" (
    set "SM_APPLY=THEME_DARK"
    set "SM_REVERT=THEME_LIGHT"
    set "SM_APPLY_LABEL=Enable dark mode"
    set "SM_REVERT_LABEL=Enable light mode"
    set "SM_BACK=CUSTOMIZATION_MENU"
    goto SUB_MENU
)
if "!choice!"=="3" (
    set "SM_APPLY=NOTIFY_DISABLE"
    set "SM_REVERT=NOTIFY_ENABLE"
    set "SM_APPLY_LABEL=Disable notification center"
    set "SM_REVERT_LABEL=Enable notification center"
    set "SM_BACK=CUSTOMIZATION_MENU"
    goto SUB_MENU
)
if "!choice!"=="4" (
    set "SM_APPLY=SHORTCUT_ARROW_HIDE"
    set "SM_REVERT=SHORTCUT_ARROW_SHOW"
    set "SM_APPLY_LABEL=Hide shortcut arrow"
    set "SM_REVERT_LABEL=Show shortcut arrow"
    set "SM_BACK=CUSTOMIZATION_MENU"
    goto SUB_MENU
)
if "!choice!"=="5" (
    set "SM_APPLY=NUMLOCK_OFF"
    set "SM_REVERT=NUMLOCK_ON"
    set "SM_APPLY_LABEL=Disable Num Lock at sign-in"
    set "SM_REVERT_LABEL=Enable Num Lock at sign-in"
    set "SM_BACK=CUSTOMIZATION_MENU"
    goto SUB_MENU
)
if "!choice!"=="6" (
    set "SM_APPLY=TIME_UTC"
    set "SM_REVERT=TIME_LOCAL"
    set "SM_APPLY_LABEL=Set hardware clock to UTC"
    set "SM_REVERT_LABEL=Set hardware clock to local time"
    set "SM_BACK=CUSTOMIZATION_MENU"
    goto SUB_MENU
)
if "!choice!"=="7" (
    set "SM_APPLY=POWER_SETTINGS_ADD"
    set "SM_REVERT=POWER_SETTINGS_REMOVE"
    set "SM_APPLY_LABEL=Add 'Powerful Settings' folder to the Desktop"
    set "SM_REVERT_LABEL=Remove 'Powerful Settings' folder from the Desktop"
    set "SM_BACK=CUSTOMIZATION_MENU"
    goto SUB_MENU
)
if "!choice!"=="8" (
    set "SM_APPLY=BLOAT_DISABLE"
    set "SM_REVERT=BLOAT_RESTORE"
    set "SM_APPLY_LABEL=Disable unnecessary Windows features"
    set "SM_REVERT_LABEL=Restore default Windows features"
    set "SM_BACK=CUSTOMIZATION_MENU"
    goto SUB_MENU
)
if "!choice!"=="9" (
    set "SM_APPLY=PHOTO_VIEWER_ENABLE"
    set "SM_REVERT=PHOTO_VIEWER_DISABLE"
    set "SM_APPLY_LABEL=Enable classic Windows Photo Viewer"
    set "SM_REVERT_LABEL=Disable classic Windows Photo Viewer"
    set "SM_BACK=CUSTOMIZATION_MENU"
    goto SUB_MENU
)
if "!choice!"=="10" goto CONTEXT_MENU
if "!choice!"=="0" goto MAIN_MENU

call :INVALID "(0-10)" & goto CUSTOMIZATION_MENU

:FILE_EXPLORER_MENU
cls
echo.
echo.
echo                        ------------------------------ File Explorer ------------------------------
echo.
echo                          [1] File Extensions                                  [2] Hidden Files
echo.
echo                          [3] Recent Files                                     [4] Launch Location
echo.
echo                          [5] 3D Objects                                       [6] Refresh Explorer
echo.
echo                                                          [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" (
    set "SM_APPLY=EXTENSIONS_SHOW"
    set "SM_REVERT=EXTENSIONS_HIDE"
    set "SM_APPLY_LABEL=Show file extensions"
    set "SM_REVERT_LABEL=Hide file extensions"
    set "SM_BACK=FILE_EXPLORER_MENU"
    goto SUB_MENU
)
if "!choice!"=="2" (
    set "SM_APPLY=HIDDEN_SHOW"
    set "SM_REVERT=HIDDEN_HIDE"
    set "SM_APPLY_LABEL=Show hidden files"
    set "SM_REVERT_LABEL=Hide hidden files"
    set "SM_BACK=FILE_EXPLORER_MENU"
    goto SUB_MENU
)
if "!choice!"=="3" (
    set "SM_APPLY=RECENT_HIDE"
    set "SM_REVERT=RECENT_SHOW"
    set "SM_APPLY_LABEL=Hide recent files"
    set "SM_REVERT_LABEL=Show recent files"
    set "SM_BACK=FILE_EXPLORER_MENU"
    goto SUB_MENU
)
if "!choice!"=="4" (
    set "SM_APPLY=EXPLORER_OPEN_THIS_PC"
    set "SM_REVERT=EXPLORER_OPEN_QUICK_ACCESS"
    set "SM_APPLY_LABEL=Open File Explorer on: This PC"
    set "SM_REVERT_LABEL=Open File Explorer on: Quick Access"
    set "SM_BACK=FILE_EXPLORER_MENU"
    goto SUB_MENU
)
if "!choice!"=="5" (
    set "SM_APPLY=3D_HIDE"
    set "SM_REVERT=3D_SHOW"
    set "SM_APPLY_LABEL=Hide 3D Objects folder"
    set "SM_REVERT_LABEL=Show 3D Objects folder"
    set "SM_BACK=FILE_EXPLORER_MENU"
    goto SUB_MENU
)
if "!choice!"=="6" goto REFRESH_EXPLORER
if "!choice!"=="0" goto CUSTOMIZATION_MENU

call :INVALID "(0-6)" & goto FILE_EXPLORER_MENU

:EXTENSIONS_SHOW
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v HideFileExt /t REG_DWORD /d 0 /f >nul 2>&1
call :GO & goto FILE_EXPLORER_MENU

:EXTENSIONS_HIDE
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v HideFileExt /t REG_DWORD /d 1 /f >nul 2>&1
call :GO & goto FILE_EXPLORER_MENU

:HIDDEN_SHOW
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v Hidden /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v ShowSuperHidden /t REG_DWORD /d 1 /f >nul 2>&1
call :GO & goto FILE_EXPLORER_MENU

:HIDDEN_HIDE
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v Hidden /t REG_DWORD /d 2 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v ShowSuperHidden /t REG_DWORD /d 0 /f >nul 2>&1
call :GO & goto FILE_EXPLORER_MENU

:RECENT_HIDE
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer" /v ShowRecent /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer" /v ShowFrequent /t REG_DWORD /d 0 /f >nul 2>&1
goto EXPLORER_OPEN_THIS_PC

:RECENT_SHOW
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer" /v ShowRecent /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer" /v ShowFrequent /t REG_DWORD /d 1 /f >nul 2>&1
goto EXPLORER_OPEN_QUICK_ACCESS

:EXPLORER_OPEN_THIS_PC
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v LaunchTo /t REG_DWORD /d 1 /f >nul 2>&1
call :GO & goto FILE_EXPLORER_MENU

:EXPLORER_OPEN_QUICK_ACCESS
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" /v LaunchTo /t REG_DWORD /d 2 /f >nul 2>&1
call :GO & goto FILE_EXPLORER_MENU

:3D_HIDE
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag" /v ThisPCPolicy /t REG_SZ /d Hide /f >nul 2>&1
reg add "HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag" /v ThisPCPolicy /t REG_SZ /d Hide /f >nul 2>&1
call :GO & goto FILE_EXPLORER_MENU

:3D_SHOW
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag" /v ThisPCPolicy /t REG_SZ /d Show /f >nul 2>&1
reg add "HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Explorer\FolderDescriptions\{31C0DD25-9439-4F12-BF41-7FF4EDA38722}\PropertyBag" /v ThisPCPolicy /t REG_SZ /d Show /f >nul 2>&1
call :GO & goto FILE_EXPLORER_MENU

:REFRESH_EXPLORER
echo.
echo Restarting File Explorer
taskkill /f /im explorer.exe >nul 2>&1
timeout /t 2 /nobreak >nul
start "" explorer.exe
call :GO & goto FILE_EXPLORER_MENU

:THEME_DARK
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v AppsUseLightTheme /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v SystemUsesLightTheme /t REG_DWORD /d 0 /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:THEME_LIGHT
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v AppsUseLightTheme /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" /v SystemUsesLightTheme /t REG_DWORD /d 1 /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:NOTIFY_DISABLE
echo.
echo Disabling notification services
call :SC_EACH disabled "WpnService" "WpnUserService" >nul 2>&1

echo Disabling notifications via registry
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer" /v DisableNotificationCenter /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\PushNotifications" /v ToastEnabled /t REG_DWORD /d 0 /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:NOTIFY_ENABLE
echo.
echo Enabling notification services
call :SC_EACH auto "WpnService" "WpnUserService" >nul 2>&1

echo Enabling notifications via registry
reg delete "HKLM\Software\Policies\Microsoft\Windows\Explorer" /v DisableNotificationCenter /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\PushNotifications" /v ToastEnabled /t REG_DWORD /d 1 /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:SHORTCUT_ARROW_HIDE
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons" /v 29 /t REG_EXPAND_SZ /d "%SystemRoot%\System32\imageres.dll,197" /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer" /v link /t REG_BINARY /d 00000000 /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:SHORTCUT_ARROW_SHOW
reg delete "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons" /v 29 /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer" /v link /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:NUMLOCK_OFF
reg add "HKCU\Control Panel\Keyboard" /v InitialKeyboardIndicators /t REG_SZ /d 0 /f >nul 2>&1
reg add "HKU\.DEFAULT\Control Panel\Keyboard" /v InitialKeyboardIndicators /t REG_SZ /d 2147483648 /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:NUMLOCK_ON
reg add "HKCU\Control Panel\Keyboard" /v InitialKeyboardIndicators /t REG_SZ /d 2 /f >nul 2>&1
reg add "HKU\.DEFAULT\Control Panel\Keyboard" /v InitialKeyboardIndicators /t REG_SZ /d 2147483650 /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:TIME_UTC
reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:TIME_LOCAL
reg delete "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /f >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:POWER_SETTINGS_ADD
call :MKDIR_PROMPT "%USERPROFILE%\Desktop\Powerful Settings.{ED7BA470-8E54-465E-825C-99712043E01C}" || goto CUSTOMIZATION_MENU
call :GO & goto CUSTOMIZATION_MENU

:POWER_SETTINGS_REMOVE
rd /s /q "%USERPROFILE%\Desktop\Powerful Settings.{ED7BA470-8E54-465E-825C-99712043E01C}" >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:BLOAT_DISABLE
reg import "Files\Customization\DisableTrash.reg" >nul 2>&1
reg import "Files\Security\DisableTelemetry.reg" >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:BLOAT_RESTORE
reg import "Files\Customization\DefaultTrash.reg" >nul 2>&1
reg import "Files\Security\DefaultTelemetry.reg" >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:PHOTO_VIEWER_ENABLE
reg import "Files\Customization\RestoreClassicPhotoViewer.reg" >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:PHOTO_VIEWER_DISABLE
reg import "Files\Customization\RemoveClassicPhotoViewer.reg" >nul 2>&1
call :GO & goto CUSTOMIZATION_MENU

:CONTEXT_MENU
cls
echo.
echo.
echo                        ------------------------------- Context Menu ------------------------------
echo.
echo                          [1] Command Prompt                                 [2] Command Prompt As Admin
echo.
echo                          [3] Restart Explorer                               [4] Kill Frozen
echo.
echo                                                          [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" (
    set "SM_APPLY=CMD_CONTEXT_ADD"
    set "SM_REVERT=CMD_CONTEXT_REMOVE"
    set "SM_APPLY_LABEL=Add 'Open CMD Here' to the context menu"
    set "SM_REVERT_LABEL=Remove 'Open CMD Here' from the context menu"
    set "SM_BACK=CONTEXT_MENU"
    goto SUB_MENU
)
if "!choice!"=="2" (
    set "SM_APPLY=CMD_ADMIN_CONTEXT_ADD"
    set "SM_REVERT=CMD_ADMIN_CONTEXT_REMOVE"
    set "SM_APPLY_LABEL=Add 'Open CMD Here (Admin)' to the context menu"
    set "SM_REVERT_LABEL=Remove 'Open CMD Here (Admin)' from the context menu"
    set "SM_BACK=CONTEXT_MENU"
    goto SUB_MENU
)
if "!choice!"=="3" (
    set "SM_APPLY=RESTART_EXPLORER_ADD"
    set "SM_REVERT=RESTART_EXPLORER_REMOVE"
    set "SM_APPLY_LABEL=Add 'Restart Explorer' to the context menu"
    set "SM_REVERT_LABEL=Remove 'Restart Explorer' from the context menu"
    set "SM_BACK=CONTEXT_MENU"
    goto SUB_MENU
)
if "!choice!"=="4" (
    set "SM_APPLY=KILL_FROZEN_ADD"
    set "SM_REVERT=KILL_FROZEN_REMOVE"
    set "SM_APPLY_LABEL=Add 'Kill frozen process' to the context menu"
    set "SM_REVERT_LABEL=Remove 'Kill frozen process' from the context menu"
    set "SM_BACK=CONTEXT_MENU"
    goto SUB_MENU
)
if "!choice!"=="0" goto CUSTOMIZATION_MENU

call :INVALID "(0-4)" & goto CONTEXT_MENU

:CMD_CONTEXT_ADD
reg add "HKCU\Software\Classes\Directory\shell\OpenCmdHere" /ve /d "Open CMD Here" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\shell\OpenCmdHere" /v "Icon" /d "cmd.exe" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\shell\OpenCmdHere\command" /ve /d "cmd.exe /k pushd \"%%V\"" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\Background\shell\OpenCmdHere" /ve /d "Open CMD Here" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\Background\shell\OpenCmdHere" /v "Icon" /d "cmd.exe" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\Background\shell\OpenCmdHere\command" /ve /d "cmd.exe /k pushd \"%%V\"" /f >nul 2>&1
call :GO & goto CONTEXT_MENU

:CMD_CONTEXT_REMOVE
reg delete "HKCU\Software\Classes\Directory\shell\OpenCmdHere" /f >nul 2>&1
reg delete "HKCU\Software\Classes\Directory\Background\shell\OpenCmdHere" /f >nul 2>&1
call :GO & goto CONTEXT_MENU

:CMD_ADMIN_CONTEXT_ADD
:: The key name "runas" makes Explorer elevate the command automatically (UAC prompt)
reg add "HKCU\Software\Classes\Directory\shell\runas" /ve /d "Open CMD Here (Admin)" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\shell\runas" /v "Icon" /d "cmd.exe,0" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\shell\runas" /v "HasLUAShield" /t REG_SZ /d "" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\shell\runas\command" /ve /d "cmd.exe /s /k pushd \"%%V\"" /f >nul 2>&1

reg add "HKCU\Software\Classes\Directory\Background\shell\runas" /ve /d "Open CMD Here (Admin)" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\Background\shell\runas" /v "Icon" /d "cmd.exe,0" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\Background\shell\runas" /v "HasLUAShield" /t REG_SZ /d "" /f >nul 2>&1
reg add "HKCU\Software\Classes\Directory\Background\shell\runas\command" /ve /d "cmd.exe /s /k pushd \"%%V\"" /f >nul 2>&1
call :GO & goto CONTEXT_MENU

:CMD_ADMIN_CONTEXT_REMOVE
reg delete "HKCU\Software\Classes\Directory\shell\runas" /f >nul 2>&1
reg delete "HKCU\Software\Classes\Directory\Background\shell\runas" /f >nul 2>&1
:: Remove keys created by the previous version
reg delete "HKCU\Software\Classes\Directory\shell\OpenCmdHereAdmin" /f >nul 2>&1
reg delete "HKCU\Software\Classes\Directory\Background\shell\OpenCmdHereAdmin" /f >nul 2>&1
call :GO & goto CONTEXT_MENU

:RESTART_EXPLORER_ADD
reg add "HKCU\Software\Classes\DesktopBackground\Shell\RestartExplorer" /ve /d "Restart Explorer" /f >nul 2>&1
reg add "HKCU\Software\Classes\DesktopBackground\Shell\RestartExplorer" /v "Icon" /d "explorer.exe,0" /f >nul 2>&1
reg add "HKCU\Software\Classes\DesktopBackground\Shell\RestartExplorer\command" /ve /d "cmd.exe /c taskkill /F /IM explorer.exe >nul 2>&1 & start explorer.exe" /f >nul 2>&1
call :GO & goto CONTEXT_MENU

:RESTART_EXPLORER_REMOVE
reg delete "HKCU\Software\Classes\DesktopBackground\Shell\RestartExplorer" /f >nul 2>&1
call :GO & goto CONTEXT_MENU

:KILL_FROZEN_ADD
reg add "HKCU\Software\Classes\DesktopBackground\Shell\KillNotResponding" /v "MUIVerb" /d "Kill frozen process" /f >nul 2>&1
reg add "HKCU\Software\Classes\DesktopBackground\Shell\KillNotResponding" /v "Icon" /d "taskmgr.exe,0" /f >nul 2>&1
reg add "HKCU\Software\Classes\DesktopBackground\Shell\KillNotResponding\Command" /ve /d "cmd.exe /C taskkill.exe /F /FI \"status eq NOT RESPONDING\"" /f >nul 2>&1
call :GO & goto CONTEXT_MENU

:KILL_FROZEN_REMOVE
reg delete "HKCU\Software\Classes\DesktopBackground\Shell\KillNotResponding" /f >nul 2>&1
call :GO & goto CONTEXT_MENU


:SYSTEM_MENU
cls
echo.
echo.
echo                        --------------------------------- System ----------------------------------
echo.
echo                          [1] Restore Point                                   [2] Registry Backup
echo.
echo                          [3] Activation                                      [4] System Info
echo.
echo                                                         [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto RESTORE_POINT
if "!choice!"=="2" goto REGISTRY_BACKUP
if "!choice!"=="3" goto ACTIVATION_MENU
if "!choice!"=="4" (call :INFO_SCRIPT "System" "SystemInfo" & goto SYSTEM_MENU)
if "!choice!"=="0" goto MAIN_MENU

call :INVALID "(0-4)" & goto SYSTEM_MENU

:RESTORE_POINT
cls
echo Creating a system restore point
powershell -Command "Checkpoint-Computer -Description 'WinTweaks Restore Point' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop"
if %errorlevel% equ 0 (
    call :GO & goto SYSTEM_MENU
)

call :PATH_DIR "System" "RestorePoint" || goto SYSTEM_MENU
echo.
echo Creating a restore point failed. Attempting to fix system dependencies
echo Enabling System Restore on the C: drive
powershell -Command "Enable-ComputerRestore -Drive 'C:\'" >> "%LOG_FILE%" 2>&1

echo Enabling System Restore via registry
reg import "Files\System\EnableRestorePoint.reg" >> "%LOG_FILE%" 2>&1

echo Stopping restore point services
call :NET_EACH stop "VSS" "swprv" >> "%LOG_FILE%" 2>&1

echo Re-registering VSS-related system libraries
for %%D in (ole32.dll oleaut32.dll vss_ps.dll stdprov.dll vssui.dll) do (
    if exist "%windir%\System32\%%D" regsvr32 /s "%windir%\System32\%%D" >> "%LOG_FILE%" 2>&1
)

for %%D in (swprv.dll eventcls.dll) do (
    if exist "%windir%\System32\%%D" regsvr32 /s "%windir%\System32\%%D" >> "%LOG_FILE%" 2>&1
)

echo Registering VSS service
vssvc /register >> "%LOG_FILE%" 2>&1

echo Starting restore point services
call :SC_EACH demand "VSS" "swprv" >> "%LOG_FILE%" 2>&1
call :NET_EACH start "VSS" "swprv" >> "%LOG_FILE%" 2>&1
call :SC_EACH auto "RpcSs" "CryptSvc" "EventLog" "EventSystem" "Schedule" >> "%LOG_FILE%" 2>&1
call :NET_EACH start "RpcSs" "CryptSvc" "EventLog" "EventSystem" "Schedule" >> "%LOG_FILE%" 2>&1

echo Checking VSS writers status
vssadmin list writers >> "%LOG_FILE%" 2>&1

echo Attempting to create the system restore point again
powershell -Command "Checkpoint-Computer -Description 'WinTweaks Restore Point' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop" >> "%LOG_FILE%" 2>&1
if %errorlevel% equ 0 (
    echo System restore point created successfully
) else (
    echo Creating the system restore point failed after troubleshooting
)
call :LOG & goto SYSTEM_MENU

:REGISTRY_BACKUP
cls
call :CREATE_FOLDER "System" "FullRegistryBackup"
if errorlevel 1 goto SYSTEM_MENU

call :PATH_DIR "System" "FullRegistryBackup" || goto SYSTEM_MENU

set "SUCCESS_COUNT=0"
echo Creating full registry backup
for %%A in (
    "HKLM\SYSTEM,SYSTEM"
    "HKLM\SOFTWARE,SOFTWARE"
    "HKLM\SAM,SAM"
    "HKLM\SECURITY,SECURITY"
    "HKU\.DEFAULT,DEFAULT"
    "HKCU,NTUSER"
    "HKCU\Software\Classes,UsrClass"
) do (
    for /f "tokens=1,2 delims=," %%B in ("%%~A") do (
        echo  Exporting: %%B
        reg save "%%B" "%TARGET_FOLDER%\%%C.hive" /y >>"%LOG_FILE%" 2>&1
        if !errorlevel! equ 0 set /a SUCCESS_COUNT+=1
    )
)

if exist "%TARGET_FOLDER%\*.hive" (
    echo.
    echo Backup process finished. Total success: !SUCCESS_COUNT!/7
    call :CHOICE "Compress folder?"
    if errorlevel 2 (
        echo.
        echo Backup saved in: %TARGET_FOLDER%
    ) else (
        call :RUN_PS1 "System\CompressHiveFiles.ps1" "%TARGET_FOLDER%" "%LOG_FILE%"
    )
) else (
    echo No hive files were created. Backup failed
)
call :LOG & goto SYSTEM_MENU

:ACTIVATION_MENU
cls
echo.
echo.
echo                        -------------------------------- Activation -------------------------------
echo.
echo                          [1] Windows And Office                             [2] Activation Status
echo.
echo                                                          [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto RUN_ACTIVATION
if "!choice!"=="2" goto CHECK_ACTIVATION
if "!choice!"=="0" goto SYSTEM_MENU

call :INVALID "(0-2)" & goto ACTIVATION_MENU

:RUN_ACTIVATION
cls
echo Launching Microsoft Activation Script (MAS) to activate Windows and Office
echo The script will open in a new window. Follow the on-screen instructions
powershell -NoP -EP Bypass -c "irm https://get.activated.win | iex"
call :GO & goto ACTIVATION_MENU

:CHECK_ACTIVATION
cls
call :RUN_PS1 "System\ActivationStatus.ps1"
call :GO & goto ACTIVATION_MENU


:TOOLS_MENU
cls
echo.
echo.
echo                        ---------------------------------- Tools ----------------------------------
echo.
echo                          [1] SFC Scan                                            [2] DISM Tools
echo.
echo                          [3] Defragment Drive                                    [4] Check Disk
echo.
echo                          [5] Memory Diagnostic                                   [6] Disk Cleanup
echo.
echo                                                          [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto SFC_SCAN
if "!choice!"=="2" goto DISM_MENU
if "!choice!"=="3" goto DEFRAG
if "!choice!"=="4" goto CHKDSK_MENU
if "!choice!"=="5" goto MEMORY_DIAG
if "!choice!"=="6" goto CLEAN_MGR
if "!choice!"=="0" goto MAIN_MENU

call :INVALID "(0-6)" & goto TOOLS_MENU

:SFC_SCAN
cls
echo Running SFC scan
sfc /scannow
call :GO & goto TOOLS_MENU

:DISM_MENU
cls
echo.
echo.
echo                        ------------------------------- DISM Tools --------------------------------
echo.
echo                           [1] Fast Check                                     [2] Deep Check
echo.
echo                           [3] Fix Corruption                                 [4] Component Cleanup
echo.
echo                                                         [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto DISM_CHECK_HEALTH
if "!choice!"=="2" goto DISM_SCAN_HEALTH
if "!choice!"=="3" goto DISM_RESTORE_HEALTH
if "!choice!"=="4" goto DISM_COMPONENT_CLEANUP
if "!choice!"=="0" goto TOOLS_MENU

call :INVALID "(0-4)" & goto DISM_MENU

:DISM_CHECK_HEALTH
cls
echo Performing quick health check of the Windows image
dism /Online /Cleanup-Image /CheckHealth
call :GO & goto DISM_MENU

:DISM_SCAN_HEALTH
cls
echo Performing deep scan of the Windows image
dism /Online /Cleanup-Image /ScanHealth
call :GO & goto DISM_MENU

:DISM_RESTORE_HEALTH
cls
echo Use Windows Update servers to download clean repair files?
call :CHOICE "(Select 'N' to specify a local install.wim/esd path)"
if errorlevel 2 (
    set "SRC="
    set "IDX="
    echo.
    set /p "SRC=Enter path to install.wim/install.esd: "

    if not exist "!SRC!" (
        echo.
        echo [ERROR] File not found: !SRC!
        call :GO & goto DISM_MENU
    )

    :: Determining the type based on the extension
    set "SRC_TYPE=WIM"
    if /i "!SRC:~-4!"==".esd" set "SRC_TYPE=ESD"

    :: View available indexes
    echo.
    dism /Get-WimInfo /WimFile:"!SRC!" | findstr /i "Index Name"

    echo.
    set /p "IDX=Enter the Index matching your Windows edition: "

    dism /Online /Cleanup-Image /RestoreHealth /Source:!SRC_TYPE!:"!SRC!":!IDX! /LimitAccess
) else (
    dism /Online /Cleanup-Image /RestoreHealth
)
call :GO & goto DISM_MENU

:DISM_COMPONENT_CLEANUP
call :CONFIRM "WARNING: This will permanently remove rollback capability for Windows Updates"
if errorlevel 2 goto DISM_MENU

echo.
echo Cleaning Windows components
dism /Online /Cleanup-Image /StartComponentCleanup /ResetBase
call :GO & goto DISM_MENU

:DEFRAG
start "" dfrgui.exe
goto TOOLS_MENU

:CHKDSK_MENU
cls
echo.
echo.
echo                        --------------------------- Disk Diagnostics ------------------------------
echo.
echo                            [1] Scan a drive letter                    [2] Scan a hidden volume
echo.
echo                            [3] Full Disk Scan                         [4] SMART Report
echo.
echo                                                        [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto DRIVE_LETTER
if "!choice!"=="2" goto HIDDEN_VOLUMES
if "!choice!"=="3" goto FULL_SCAN
if "!choice!"=="4" goto SMART_RUN
if "!choice!"=="0" goto TOOLS_MENU

call :INVALID "(0-4)" & goto CHKDSK_MENU

:DRIVE_LETTER
cls
call :PICK_VOLUME -Drive

if "%VOL_TARGET%"=="0" goto CHKDSK_MENU
if not defined VOL_TARGET (
    echo.
    echo Invalid drive letter
    pause
    goto DRIVE_LETTER
)
goto CHOOSE_MODE

:HIDDEN_VOLUMES
cls
echo Listing all detected volumes, including hidden / unlettered partitions
call :PICK_VOLUME -Pick

if "%VOL_TARGET%"=="0" goto CHKDSK_MENU
if not defined VOL_TARGET (
    echo.
    echo No valid selection
    pause
    goto HIDDEN_VOLUMES
)
goto CHOOSE_MODE

:FULL_SCAN
set "VOL_TARGET=ALL"
set "VOL_FS="
goto CHOOSE_MODE

:CHOOSE_MODE
cls
if /i "%VOL_TARGET%"=="ALL" (
    echo Target: ALL volumes
) else (
    echo Target: %VOL_TARGET%     File system: %VOL_FS%
)
echo.
echo  [1] Read-only check (no changes, may show false errors on a mounted volume)
echo  [2] Online scan  /scan   (NTFS only, accurate, no dismount)  RECOMMENDED
echo  [3] Check and repair errors  /f
echo  [4] Deep scan  /r   (repair + surface scan for bad sectors, slow)
echo  [5] Online scan + spot fix  /scan /spotfix   (NTFS only, quick targeted repair)
echo  [6] Fast online scan  /scan /perf   (NTFS only, uses more resources)
echo  [7] Force dismount and repair  /x   (use when volume is busy)
echo  [8] Scan + queue offline fixes  /scan /forceofflinefix   (NTFS only)
echo  [0] Back

set "MODE_ARGS="
set "NTFS_ONLY="
call :PROMPT
if "!choice!"=="0" goto CHKDSK_MENU
if "!choice!"=="1" goto MODE_RUN
if "!choice!"=="2" (set "MODE_ARGS=/scan"                  & set "NTFS_ONLY=1" & goto MODE_RUN)
if "!choice!"=="3" (set "MODE_ARGS=/f"                                         & goto MODE_RUN)
if "!choice!"=="4" (set "MODE_ARGS=/r"                                         & goto MODE_RUN)
if "!choice!"=="5" (set "MODE_ARGS=/scan /spotfix"         & set "NTFS_ONLY=1" & goto MODE_RUN)
if "!choice!"=="6" (set "MODE_ARGS=/scan /perf"            & set "NTFS_ONLY=1" & goto MODE_RUN)
if "!choice!"=="7" (set "MODE_ARGS=/x"                                         & goto MODE_RUN)
if "!choice!"=="8" (set "MODE_ARGS=/scan /forceofflinefix" & set "NTFS_ONLY=1" & goto MODE_RUN)

call :INVALID "(0-8)" & goto CHOOSE_MODE

:MODE_RUN
if /i "%VOL_TARGET%"=="ALL" goto MODE_RUN_ALL
if defined NTFS_ONLY if /i not "%VOL_FS%"=="NTFS" (
    echo %MODE_ARGS% supports NTFS only - falling back to read-only check
    set "MODE_ARGS="
)
call :RUN_CHKDSK "%VOL_TARGET%" %MODE_ARGS%
call :GO & goto CHKDSK_MENU

:MODE_RUN_ALL
for /f "tokens=1,2 delims=|" %%a in ('powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "Files\Tools\DiskVolumes.ps1" -All') do (
    call :RUN_ONE "%%a" "%%b"
)
call :GO & goto CHKDSK_MENU

:SMART_RUN
cls
call :RUN_PS1 "Tools\DiskSmart.ps1"
call :GO & goto CHKDSK_MENU

:MEMORY_DIAG
start "" mdsched.exe
goto TOOLS_MENU

:CLEAN_MGR
cleanmgr.exe /d "%SYSTEMDRIVE%" /VERYLOWDISK
goto TOOLS_MENU


:OTHER_MENU
cls
echo.
echo.
echo                        ---------------------------------- Other ----------------------------------
echo.
echo                           [1] Run Chris Titus Tool                          [2] Delete Script Data
echo.
echo                                                          [0] Back
echo.
echo                        ---------------------------------------------------------------------------
call :PROMPT
if "!choice!"=="1" goto CTT
if "!choice!"=="2" goto DELETE_SCRIPT_DATA
if "!choice!"=="0" goto MAIN_MENU

call :INVALID "(0-2)" & goto OTHER_MENU

:CTT
cls
echo Running Chris Titus tool
powershell -NoProfile -ExecutionPolicy Bypass -Command "iwr -useb https://christitus.com/win | iex"
call :GO & goto OTHER_MENU

:DELETE_SCRIPT_DATA
cls
call :RUN_PS1 "Other\DeleteScriptData.ps1" "%PROGRAMDATA%\WinTweaks"
call :GO & goto OTHER_MENU


:: -------------------------------------------------------------<FUNCTIONS>-------------------------------------------------------------
:PROMPT
echo. & set "choice=" & set /p choice="Select an option: "
exit /b

:: Builds a two-option menu from the SM_* variables set by the caller
:SUB_MENU
cls
echo.
echo.
echo      [1] %SM_APPLY_LABEL%
echo.
echo      [2] %SM_REVERT_LABEL%
echo.
echo      [0] Back
call :PROMPT
if "!choice!"=="1" goto %SM_APPLY%
if "!choice!"=="2" goto %SM_REVERT%
if "!choice!"=="0" goto %SM_BACK%

call :INVALID "(0-2)" & goto SUB_MENU

:CHOICE
choice /C YN /N /M "%~1 [Y/N]: "
exit /b

:CONFIRM
cls
echo %~1
call :CHOICE "Continue anyway?"
exit /b

:INVALID
echo.
echo [ERROR] Invalid selection. Please choose a valid option between %~1
pause
exit /b

:LOG
echo.
echo More details in: %LOG_FILE%
echo.
echo The operation is done.
pause
exit /b

:GO
echo.
echo The operation is done.
pause
exit /b

:RESTART
echo.
call :CHOICE "Do you want to restart your computer?"
if !errorlevel! equ 1 (
    echo Your computer will restart in 5 seconds
    shutdown /r /t 5
    timeout /t 3 >nul
    exit /b
)
exit /b

:MKDIR_PROMPT
:: Usage: call :MKDIR_PROMPT "<dir>"   (sets MKDIR_DIR, returns 1 on failure)
set "MKDIR_DIR=%~1"
if exist "!MKDIR_DIR!" exit /b 0

mkdir "!MKDIR_DIR!" >nul 2>&1
if errorlevel 1 (
    echo.
    echo [ERROR] Failed to create: !MKDIR_DIR!
    pause
    exit /b 1
)
exit /b 0

:PATH_DIR
:: Define the base directory within PROGRAMDATA for organizational consistency
call :MKDIR_PROMPT "%PROGRAMDATA%\WinTweaks\%~1" || exit /b 1

:: Set the full path for the current log file
set "LOG_FILE=%MKDIR_DIR%\%~2.log"

:: Initialize the log file with a fresh timestamp header for every session
(echo Start at %time% %date% & echo.) > "%LOG_FILE%" 2>&1
if errorlevel 1 (
    echo.
    echo [ERROR] Failed to create log file: %LOG_FILE%
    pause
    exit /b 1
)
exit /b 0

:CREATE_FILE
call :MKDIR_PROMPT "%PROGRAMDATA%\WinTweaks\%~1" || exit /b 1

set "TARGET_FILE=%PROGRAMDATA%\WinTweaks\%~1\%~2"
if exist "%TARGET_FILE%" (
    echo.
    echo %TARGET_FILE%: Already exists
    call :CHOICE "Do you want to delete the existing file and start fresh?"
    if errorlevel 2 exit /b 2

    del /f /q "%TARGET_FILE%" >nul 2>&1
)

if exist "%TARGET_FILE%" (
    echo.
    echo [ERROR] Failed to delete existing file: %TARGET_FILE%
    pause
    exit /b 1
)
exit /b 0

:CREATE_FOLDER
set "TARGET_FOLDER=%PROGRAMDATA%\WinTweaks\%~1\%~2"
if exist "%TARGET_FOLDER%" (
    echo.
    echo %TARGET_FOLDER%: Already exists
    call :CHOICE "Do you want to delete the existing backup folder and start fresh?"
    if errorlevel 2 exit /b 2

    rd /s /q "%TARGET_FOLDER%" >nul 2>&1
)

if exist "%TARGET_FOLDER%" (
    echo.
    echo [ERROR] Failed to delete existing folder: %TARGET_FOLDER%
    pause
    exit /b 1
)
call :MKDIR_PROMPT "%TARGET_FOLDER%" || exit /b 1
exit /b 0

:MOVE_FOLDER
:: Usage: call :MOVE_FOLDER "<source>" "<destination>" "<message>" "<verb used in the error text>"
if not exist "%~1" exit /b 0
echo %~3
robocopy "%~1" "%~2" /E /COPYALL /MOVE /R:0 /W:0 >> "%LOG_FILE%" 2>&1
if !errorlevel! geq 8 (
    echo [ERROR] Failed to %~4: %~1
    exit /b 1
)
exit /b 0

:BACKUP_POLICY_KEY
:: Usage: call :BACKUP_POLICY_KEY "<key>" "<backup file>" "<HKLM|HKCU>"
:: Sets <HKLM|HKCU>_DELETE=1 only when the key exists and its backup succeeded
set "%~3_DELETE=0"
reg query "%~1" >nul 2>&1
if errorlevel 1 exit /b 0

echo Backing up %~3 Policies registry key
reg export "%~1" "%~2" >> "%LOG_FILE%" 2>&1
if errorlevel 1 (
    echo [ERROR] Failed to back up: %~1
    echo Skipping deletion for this key
    echo.
    exit /b 1
)
set "%~3_DELETE=1"
exit /b 0

:DELETE_POLICY_KEY
:: Usage: call :DELETE_POLICY_KEY "<key>" "<HKLM|HKCU>"
if not "!%~2_DELETE!"=="1" exit /b 0
echo Deleting %~2 Policies registry key
reg delete "%~1" /f >> "%LOG_FILE%" 2>&1
if errorlevel 1 echo [ERROR] Failed to delete: %~1
exit /b 0

:IMPORT_REG_BACKUP
:: Usage: call :IMPORT_REG_BACKUP "<reg file>" "<message>"
if not exist "%~1" exit /b 0
echo %~2
reg import "%~1" >> "%LOG_FILE%" 2>&1
if errorlevel 1 echo [ERROR] Failed to restore: %~1
exit /b 0

:DELETE_FILES
if exist "%~2" (
    echo %~1
    if "%~3"=="" (
        del /f /q "%~2" >nul 2>&1
    ) else (
        del /f /q "%~2" >> "%~3" 2>&1
    )
)
exit /b

:DELETE_FOLDERS
if exist "%~2" (
    echo %~1
    if "%~3"=="" (
        rd /s /q "%~2" >nul 2>&1
    ) else (
        rd /s /q "%~2" >> "%~3" 2>&1
    )
)
exit /b

:RUN_PS1
:: Usage: call :RUN_PS1 "<path under Files\>.ps1" [up to 8 arguments]
set "PS1_FILE=%~1"
shift
powershell -NoProfile -ExecutionPolicy Bypass -File "Files\%PS1_FILE%" %1 %2 %3 %4 %5 %6 %7 %8
exit /b

:INFO_SCRIPT
call :PATH_DIR "%~1" "%~2" || exit /b 1
cls
call :RUN_PS1 "%~1\%~2.ps1" "%LOG_FILE%"
call :LOG
exit /b 0

:SET_TASKS
for /f "usebackq delims=" %%A in ("%~2") do (
    set "TASK_NAME=%%A"
    set "TASK_ACTION=%~1"

    schtasks /query /tn "!TASK_NAME!" >nul 2>&1
    if !errorlevel! neq 0 (
        echo [NOT FOUND]: !TASK_NAME! >> "%LOG_FILE%"
    ) else (
        schtasks /change /tn "!TASK_NAME!" /!TASK_ACTION! >nul 2>&1
        if !errorlevel! equ 0 (
            echo [SUCCESS]: !TASK_NAME! _ !TASK_ACTION! >> "%LOG_FILE%"
        ) else (
            echo [FAILED]: !TASK_NAME! _ !TASK_ACTION! >> "%LOG_FILE%"
        )
    )
)
exit /b

:SET_POWER_PLAN
echo.
echo Activating %~2 power plan
powercfg /setactive %~1 >nul
call :GO
exit /b

:NET_CONTROL
:: Usage: call :NET_CONTROL "<service>" "<start|stop>"
:: Existence is checked via the sc exit code (1060), not by parsing localized text
sc query "%~1" >nul 2>&1
if !errorlevel! equ 1060 (
    echo [NOT FOUND]: %~1
    exit /b 1
)

if /i "%~2"=="stop" (
    sc query "%~1" | findstr /i "STOPPED" >nul
    if !errorlevel! equ 0 (
        echo [ALREADY STOPPED]: %~1
    ) else (
        net stop "%~1" >nul 2>&1
        if !errorlevel! equ 0 (
            echo [SUCCESS]: %~1 _ %~2
        ) else (
            echo [FAILED]: %~1 _ %~2
        )
    )
) else if /i "%~2"=="start" (
    sc query "%~1" | findstr /i "RUNNING" >nul
    if !errorlevel! equ 0 (
        echo [ALREADY RUNNING]: %~1
    ) else (
        net start "%~1" >nul 2>&1
        if !errorlevel! equ 0 (
            echo [SUCCESS]: %~1 _ %~2
        ) else (
            echo [FAILED]: %~1 _ %~2
        )
    )
)
exit /b 0

:SC_CONFIGURE
sc config %~1 start= %~2 >nul 2>&1
if !errorlevel! equ 0 (
    echo [SUCCESS]: %~1 _ %~2
) else if !errorlevel! equ 1060 (
    echo [NOT FOUND]: %~1
) else (
    echo [FAILED]: %~1 _ %~2
)
exit /b

:SC_EACH
:: Usage: call :SC_EACH <startup type> "service1" "service2" ...
set "SC_MODE=%~1"
shift
:SC_EACH_LOOP
if "%~1"=="" exit /b 0
call :SC_CONFIGURE "%~1" "%SC_MODE%"
shift
goto SC_EACH_LOOP

:NET_EACH
:: Usage: call :NET_EACH <start|stop> "service1" "service2" ...
set "NET_MODE=%~1"
shift
:NET_EACH_LOOP
if "%~1"=="" exit /b 0
call :NET_CONTROL "%~1" "%NET_MODE%"
shift
goto NET_EACH_LOOP

:RUNNING_BROWSERS
:: List of browser processes to check
set "BROWSERS=chrome.exe brave.exe msedge.exe firefox.exe"
set "BROWSERS_OPEN=0"

for %%A in (%BROWSERS%) do (
    tasklist /FI "IMAGENAME eq %%A" 2>nul | find /I "%%A" >nul
    if not errorlevel 1 (
        echo %%A is currently running
        set "BROWSERS_OPEN=1"
    )
)
exit /b

:CLOSE_BROWSERS
echo Closing browsers
for %%B in (%BROWSERS%) do taskkill /IM "%%B" /F /T >nul 2>&1
timeout /t 2 >nul
exit /b

:FOR_EACH_CHROMIUM
:: Usage: call :FOR_EACH_CHROMIUM :CALLBACK_LABEL
:: The callback receives: <profile root relative to %LOCALAPPDATA%> <display name>
call %~1 "Google\Chrome\User Data" "Google Chrome"
call %~1 "Microsoft\Edge\User Data" "Microsoft Edge"
call %~1 "BraveSoftware\Brave-Browser\User Data" "Brave"
exit /b

:CLEAN_CHROMIUM_CACHE
if not exist "%LOCALAPPDATA%\%~1" exit /b 0
echo Cleaning %~2
for /d %%P in ("%LOCALAPPDATA%\%~1\*") do (
    for %%D in (Cache "Code Cache" GPUCache ShaderCache "Media Cache" "Download Service") do (
        call :CLEAN_DIR "%%P\%%~D"
    )
)
exit /b 0

:DELETE_CHROMIUM_DATA
call :DELETE_FOLDERS "Cleaning %~2 data" "%LOCALAPPDATA%\%~1"
exit /b 0

:: The empty helper folder lives OUTSIDE the folders being cleaned (robocopy /MIR source)
:EMPTY_CREATE
set "EMPTY=%PROGRAMDATA%\WinTweaks\__empty_%RANDOM%"
md "%EMPTY%" >nul 2>&1
if not exist "%EMPTY%" (
    echo.
    echo [ERROR] Failed to create the temporary cleaning folder: %EMPTY%
    pause
    exit /b 1
)
exit /b 0

:EMPTY_REMOVE
if defined EMPTY rd /s /q "%EMPTY%" >nul 2>&1
set "EMPTY="
exit /b 0

:CLEAN_BROWSER_CACHES
call :EMPTY_CREATE || exit /b 1

call :FOR_EACH_CHROMIUM :CLEAN_CHROMIUM_CACHE

:: Mozilla Firefox
if exist "%APPDATA%\Mozilla\Firefox" (
    echo Cleaning Mozilla Firefox
    if exist "%LOCALAPPDATA%\Mozilla\Firefox\Profiles" (
        for /d %%P in ("%LOCALAPPDATA%\Mozilla\Firefox\Profiles\*") do (
            for %%D in (cache2 thumbnails jumpListCache startupCache) do (
                call :CLEAN_DIR "%%P\%%~D"
            )
        )
    )
    call :CLEAN_DIR "%APPDATA%\Mozilla\Firefox\Crash Reports"
)

call :EMPTY_REMOVE
exit /b

:CLEAN_DIR
if exist "%~1" robocopy "%EMPTY%" "%~1" /MIR /R:0 /W:0 /NFL /NDL /NJH /NJS /NC /NS /NP >nul 2>&1
exit /b

:CLEANING_FUNCTION
call :EMPTY_CREATE || exit /b 1

echo Cleaning Temp and Prefetch folders
for %%F in ("%TEMP%" "%SYSTEMROOT%\TEMP" "%SYSTEMROOT%\Prefetch") do (
    call :CLEAN_DIR "%%~F"
)
call :EMPTY_REMOVE

:: Clear the "Recent Items" list shown in File Explorer
call :DELETE_FILES "Clearing recent files" "%APPDATA%\Microsoft\Windows\Recent\*.lnk"

:: Rebuild icon and thumbnail cache
echo Rebuilding thumbnail and icon cache
taskkill /F /IM explorer.exe >nul 2>&1
timeout /t 2 /nobreak >nul
del /f /q /a "%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache*.db" >nul 2>&1
del /f /q /a "%LOCALAPPDATA%\Microsoft\Windows\Explorer\iconcache*.db" >nul 2>&1
start explorer.exe >nul 2>&1

:: Delete PowerShell command history
call :DELETE_FILES "Clearing PowerShell command history" "%APPDATA%\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt"

:: Force empty the Recycle Bin for all drives
echo Emptying Recycle Bin
powershell -Command "Clear-RecycleBin -Force -ErrorAction SilentlyContinue"
exit /b

:INIT_PACKAGES
set "PKG_COUNT=0"

for /f "usebackq eol=# tokens=1,2 delims=|" %%A in ("!PKG_FILE!") do (
    if not "%%A"=="" (
        set /a "PKG_COUNT+=1"
        set "ITEM!PKG_COUNT!=%%A|%%B"
    )
)

set "MAX_PKG=%PKG_COUNT%"
exit /b 0

:WHERE_CHOCO
where choco >nul 2>&1 && exit /b 0

cls
call :CHOICE "choco not found in PATH. Do you want to install the Chocolatey package manager?"
if errorlevel 2 exit /b 1

echo.
echo Installing Chocolatey
call :RUN_PS1 "Packages\InstallChoco.ps1"
call "%ALLUSERSPROFILE%\chocolatey\bin\RefreshEnv.cmd" >nul

where choco >nul 2>&1
if errorlevel 1 (
    echo.
    echo Chocolatey installation failed or choco was not found in PATH
    pause
    exit /b 1
)
exit /b 0

:INSTALL_PKG_LIST
if not defined toInstall (
    echo.
    echo No packages selected
    exit /b 1
)

cls
echo Selected packages:
for %%P in (!toInstall!) do echo     - %%P

echo.
call :CHOICE "Do you want to continue?"
if errorlevel 2 (
    echo.
    echo The operation was cancelled
    exit /b 2
)

echo.
call choco install !toInstall! --ignorechecksum -y
exit /b 0

:LIST_MENU
cls
set "tmp_list=%temp%\choco_list_%~1.txt"

echo %~2
echo.
choco %~3 -r > "%tmp_list%" 2>nul

for %%Z in ("%tmp_list%") do if %%~zZ equ 0 (
    echo Nothing found
    del "%tmp_list%" >nul 2>&1
    pause
    exit /b 1
)

if /i "%~3"=="outdated" (
    for /f "usebackq tokens=1-3 delims=|" %%A in ("%tmp_list%") do echo %%A  %%B -^> %%C
) else (
    for /f "usebackq tokens=1,2 delims=|" %%A in ("%tmp_list%") do echo %%A %%B
)

call :PRINT_ACTION_PROMPT "%~1"

set "choice="
set /p "choice=--> "
if not defined choice (
    del "%tmp_list%" >nul 2>&1
    exit /b 1
)
if "!choice!"=="0" (
    del "%tmp_list%" >nul 2>&1
    exit /b 2
)

call :PKG_BULK_ACTION "%~4" "%tmp_list%"
set "ret=!errorlevel!"
del "%tmp_list%" >nul 2>&1
exit /b %ret%

:PKG_BULK_ACTION
set "action=%~1"
set "list_file=%~2"
set "targets=!choice:,= !"

if /i "!action!"=="upgrade" (
    set "verb=Updating"
) else (
    set "verb=Removing"
)

if /i "!choice!"=="ALL" (
    set "targets="
    for /f "usebackq tokens=1,2 delims=|" %%A in ("!list_file!") do (
        set "skip=0"
        if /i not "!action!"=="upgrade" (
            echo %%A | findstr /i /c:"chocolatey" >nul 2>&1
            if !errorlevel! equ 0 set "skip=1"
        )
        if "!skip!"=="0" set "targets=!targets! %%A"
    )
)

echo.
echo !verb! the following packages:
for %%P in (!targets!) do echo     - %%P

echo.
call :CHOICE "Do you want to continue?"
if errorlevel 2 exit /b 2

echo.
if /i "!action!"=="upgrade" (
    call choco !action! !targets! --ignorechecksum -y
) else (
    call choco !action! !targets! -y
)
exit /b 0

:PRINT_ACTION_PROMPT
echo.
echo --------------------------------------------------------------------------------
echo Type ALL to %~1 everything
echo Or type the exact name(s) as shown above, separated by spaces
echo Type 0 to go back
echo --------------------------------------------------------------------------------
exit /b

:RENDER_COLUMNS
set /a "ROWS=(MAX_PKG+2)/3"
for /L %%r in (1,1,!ROWS!) do (
    set "line="
    for %%x in (1 2 3) do (
        set /a "idx=%%r+ROWS*(%%x-1)"
        set "cell=                          "
        if !idx! leq !MAX_PKG! (
            for %%V in (ITEM!idx!) do for %%W in (OPT!idx!) do (
                for /f "tokens=1,2 delims=|" %%A in ("!%%V!") do (
                    set "cell=  [!idx!] %%B"
                    if "!%%W!"=="!ON!" set "cell=* [!idx!] %%B"
                )
            )
        )
        set "cell=!cell!                          "
        set "cell=!cell:~0,25!"
        set "line=!line!!cell!"
    )
    echo                  !line!
)
exit /b

:TOGGLE_ALL
set "val=!OFF!"
if /i "%~1"=="ON" set "val=!ON!"
for /L %%i in (1,1,%MAX_PKG%) do set "OPT%%i=!val!"
exit /b

:MULTI_INPUT
set "invalid="
set "tokens=!choice:,= !"

for %%G in (!tokens!) do (
    set "tok=%%G"
    set "matched=0"
    set "noHyphen=!tok:-=!"

    if not "!tok!"=="!noHyphen!" (
        set "rangeStart="
        set "rangeEnd="
        for /f "tokens=1,2 delims=-" %%X in ("!tok!") do (
            set "rangeStart=%%X"
            set "rangeEnd=%%Y"
        )
        set "isNum1=1"
        for /f "delims=0123456789" %%C in ("!rangeStart!") do set "isNum1=0"
        set "isNum2=1"
        for /f "delims=0123456789" %%C in ("!rangeEnd!") do set "isNum2=0"

        if defined rangeStart if defined rangeEnd if "!isNum1!!isNum2!"=="11" (
            if !rangeStart! geq 1 if !rangeEnd! leq !MAX_PKG! if !rangeStart! leq !rangeEnd! (
                for /L %%N in (!rangeStart!,1,!rangeEnd!) do (
                    if "!OPT%%N!"=="!ON!" (
                        set "OPT%%N=!OFF!"
                    ) else (
                        set "OPT%%N=!ON!"
                    )
                )
                set "matched=1"
            )
        )
    ) else (
        set "isNum=1"
        for /f "delims=0123456789" %%C in ("!tok!") do set "isNum=0"
        if "!isNum!"=="1" if defined tok (
            if !tok! geq 1 if !tok! leq !MAX_PKG! (
                for %%N in (!tok!) do (
                    if "!OPT%%N!"=="!ON!" (
                        set "OPT%%N=!OFF!"
                    ) else (
                        set "OPT%%N=!ON!"
                    )
                )
                set "matched=1"
            )
        )
    )

    if "!matched!"=="0" set "invalid=!invalid! !tok!"
)

if defined invalid (
    echo.
    echo Invalid or out-of-range input:!invalid!
    pause
)
exit /b

:PICK_VOLUME
:: Usage: call :PICK_VOLUME <-Drive|-Pick>   (sets VOL_TARGET and VOL_FS)
set "VOL_TARGET="
set "VOL_FS="
for /f "tokens=1,2 delims=|" %%a in ('powershell -NoProfile -ExecutionPolicy Bypass -File "Files\Tools\DiskVolumes.ps1" %~1') do (
    set "VOL_TARGET=%%a"
    set "VOL_FS=%%b"
)
exit /b

:RUN_ONE
set "R_TARGET=%~1"
set "R_FS=%~2"
set "R_ARGS=%MODE_ARGS%"
if /i "%R_FS%"=="RAW" (
    echo.
    echo Skipping %R_TARGET% - no recognizable file system
    exit /b 0
)
if defined NTFS_ONLY if /i not "%R_FS%"=="NTFS" set "R_ARGS="
call :RUN_CHKDSK "%R_TARGET%" %R_ARGS%
exit /b

:RUN_CHKDSK
set "RC_TARGET=%~1"
shift
echo.
echo chkdsk %RC_TARGET% %1 %2
chkdsk "%RC_TARGET%" %1 %2
set "RC=%errorlevel%"
if "%RC%"=="0" echo Result: no errors found
if "%RC%"=="1" echo Result: errors were found and fixed
if "%RC%"=="2" echo Result: cleanup performed, or errors exist and /f was not used
if "%RC%"=="3" echo Result: could not check the disk, or errors could not be fixed
exit /b %RC%
