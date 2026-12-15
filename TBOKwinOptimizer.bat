:: Requirements - Windows 10 or Windows 11 with Windows PowerShell 5.1
:: Hello - if youre reading this its because you don't just blindly apply scripts "willy nilly"
:: You want to know the meat and potatoes of what its doing - NO "TRUST ME BRO" LOGIC
:: I respect that, and honestly, it's the only way you should run a script you didn't make
:: This script is a combination of my 25 plus years of IT experience with Windows as an IT admin
:: While it is nothing slick or polished - it gets down to the essentials that I believe
:: should be the standard in a Windows Install to function properly without the excess nobody but MS asked for
:: I've taken the steps to painfully document each section - please read them
::
:: The main issue I had with debloat and optimization scripts is that most of them did not
:: make hardware aware changes to the applicable items, they just blindly applied settings that
:: don't always benefit each pc, then they disable items that can actually help your pc run better because
:: they didnt take the time to learn how they work, and they actually don't address the root cause.
:: The second issue I had is Microsoft has moved many settings to be a per-user item, yet they dont end up applying the
:: settings to all users of a pc, including future users, and without breaking any useful features.
::
:: The aim for this is to have a simple script you can either directly run on a pc or push to a machine
:: on the network and have it automatically Optimize the system without you touching anything
:: No GUI, no decision, just every good change that makes Windows run better applied with logic.
:: If you don't understand something here, just ask, my DM's and comments on social media are open
:: You can always connect with me through the links in my bio page.
:: If you have an issue or want to request a feature, please request it on GitHub, and .log files are appreciated for issues.
:: If you want to learn more about each command, use what I use learn.microsoft.com
:: Microsoft did a pretty good job of documenting most of these settings, except MMAgent and some gaming tweaks
:: Tweaks that are community derived were tested to verify they work, and are labeled as such.
:: 
:: You can now run this script using the following switches for a menuless run:
::  /OPTIMIZE - runs the main optimize routine and debloat
::    with opt-in Options
::    /allowforceclose - opt in to AutoEndTasks, which may force-close apps at shutdown
::      (without it, Optimize removes AutoEndTasks; Tools option 6 toggles it per user)
::    /resetexplorerviews - opt in to resetting per-user Explorer folder views
::  /CLEANUP - Agressive but safe disk cleanup using my BeardSweeper script
::  /GAMING - apply windows performance gaming tweaks
::  /WINGET - full auto software update using WinGet
::  /AUDIT - DRY-RUN performs a read-only workstation performance and configuration audit
::  /RESTART - restarts the computer after all requested noninteractive operations complete successfully
::  /NEWLOG - starts a new log file for the workstation being run on, if not it will reuse existing
:: REMOTE LAN PC USE
::  /REMOTE %COMPUTERNAME% - copies TBOK to the remote workstation and executes the requested
::    noninteractive operations there, retrieves logs to the local script directory,
::    and processes /RESTART only if successful after artifact retrieval completes
::  /REMOTELIST FILENAME.txt - runs the requested operations on each computer listed in FILE,
::    3 computers at a time by default. Set TBOK_REMOTEJOBS to change the number.
::    One computer hostname per line. Blank lines and # are ignored.
:: Runtime policy: read-only inventory may run in parallel; registry, service, task, AppX removal, servicing, and undo remain serialized.
::    Example:
::    TBOKwinOptimizer-Vx-x-x.bat /OPTIMIZE /CLEANUP /RESTART /REMOTELIST computers.txt
::    Target pc Requirements for /remote and /Remotelist:
::    The destination must accept WS-Management remoting connections
::    The source account you run the script with must have administrative rights on the remote computer
:: NEW IN VERSION 1.8.0
::  /UNDO - RESTORE ORIGINAL PRE-TBOK STATE
::    Previous versions relied on system restore and registry backups, registry backups are now replaced.
::    Before TBOK changes a supported system setting, it captures that setting's
::    original state, then uses those records to generate a computer-specific Undo
::    package under: %ProgramData%\TBOK\Undo\Original
::    The generated Undo script is stored as TBOK-Undo-Original.cmd and follows the script logical operating order.
::    When Undo is requested, the package is validated and run directly. It restores
::    settings using the same Windows methods TBOK used to change them,
::    including registry values, services, scheduled tasks, BCD settings, power
::    configuration, pagefile settings, supported MMAgent features, and other
::    captured Optimize or Gaming settings.
::
::    The first state captured for each setting is preserved. Running /OPTIMIZE or
::    /GAMING multiple times does not replace the original pre-TBOK value. If both
::    operations are run at different times, the Undo package is rebuilt from the
::    cumulative original-state records and restores changes captured from both.
::    This means multiple runs won't overwrite the original values captured
::    Before Undo runs, TBOK validates the package's computer identity, MachineGuid,
::    ACL, committed status, and SHA-256 hash. The package is restricted to SYSTEM
::    and the built-in local Administrators group. Undo results are logged, and a
::    restart is offered only after the generated restoration procedure completes.
::    /UNDO can be run locally, through /REMOTE, or through /REMOTELIST. Remote Undo
::    always uses the target computer's local Undo package. It never uses recovery
::    data captured from the controller or another computer.
::
::    *IMPORTANT:
::    /UNDO restores supported configuration changes made by /OPTIMIZE and /GAMING.
::    It does not recreate files deleted by /CLEANUP, downgrade applications updated
::    by /WINGET, or reverse DISM component servicing. AppX packages removed by Debloat
::    are reinstalled through WinGet during Undo Optimize and Undo All when the PC is online.
::    Windows System Restore remains available as an additional recovery
::    option when broader system rollback is required.
::    Can I just say that this section was a PITA to create. That is all.

::turn off echoing all commands
@ECHO OFF
:: Set a high-contrast console color scheme.
color f0

::enable holding variables during script,explicitely enable command extensions, disable variable expansions
setlocal EnableExtensions DisableDelayedExpansion

:: Capture the script's full path and directory while delayed expansion is
:: disabled. Reuse these values after delayed expansion is enabled so a literal ! in the script path is not removed by CMD.
set "TBOK_SCRIPT_PATH=%~f0"
set "TBOK_SCRIPT_DIR=%~dp0"

::add ANSI color support
for /f %%A in ('echo prompt $E^| cmd') do set "ESC=%%A"
::resets color to black background white text
set "CLR_RESET=%ESC%[30;107m"
::Blue
set "CLR_TITLE=%ESC%[34m"
::Black
set "CLR_MENU=%ESC%[30m"
::Blue
set "CLR_OPTION=%ESC%[34m"
::Green
set "CLR_INFO=%ESC%[32m"
::Red
set "CLR_WARN=%ESC%[31m"
::Purple
set "CLR_STATUS=%ESC%[35m"
::individual colors
set "CLR_RED=%ESC%[91m"
set "CLR_GREEN=%ESC%[92m"
set "CLR_YELLOW=%ESC%[38;2;205;85;0m"
set "CLR_BLUE=%ESC%[94m"
set "CLR_CYAN=%ESC%[96m"
set "CLR_WHITE=%ESC%[97m"

::Script release version and release date
:ScriptVersion
set "VERSION=1.8.0"
set "VERDATE=12-11-2026"

::TBOK-UPDATE-START::
:: Compare against the actual BAT asset in the latest official GitHub Release.
if defined TBOK_SKIP_AUTO_UPDATE goto :AutoUpdateComplete
cls
echo Checking the TBOKwinOptimizer.bat asset in the latest official GitHub Release...
set "TBOK_UPDATE_RESULT=%TEMP%\TBOK-Update-%RANDOM%-%RANDOM%.exit"
call :CheckForUpdates
if errorlevel 10 (
    for /f "usebackq delims=" %%R in ("%TBOK_UPDATE_RESULT%") do (
        del /q "%TBOK_UPDATE_RESULT%" >nul 2>&1
        exit /b %%R
    )
    del /q "%TBOK_UPDATE_RESULT%" >nul 2>&1
    exit /b 1
)
if exist "%TBOK_UPDATE_RESULT%" del /q "%TBOK_UPDATE_RESULT%" >nul 2>&1
set "TBOK_UPDATE_RESULT="

:AutoUpdateComplete
::TBOK-UPDATE-END::
:Elevation
:: Automatically check for and obtain administrative elevation, retain working directory, allow special characters in path names
echo Checking for Admin permissions using fltmc, No changes are being made at this time.

"%SystemRoot%\System32\fltmc.exe" >nul 2>&1
if not errorlevel 1 goto :GotPrivileges
if defined TBOK_REMOTE_EXECUTION (
    echo ERROR: The remote TBOK process does not have an administrative token.
    echo ERROR: Interactive UAC elevation is unavailable during remote execution.
    exit /b 5
)

::verify that powershell has not been removed
if not exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" (
    
    echo ERROR: Windows PowerShell is unavailable.
    echo TBOK requires Windows PowerShell 5.1 or later.
    
    pause
    exit /b 1
)

echo Requesting administrative elevation...

set "ELEVATE_SCRIPT=%TBOK_SCRIPT_PATH%"
set "ELEVATE_WORKDIR=%SystemRoot%\System32"
set "ELEVATE_ARGUMENTS=%*"

:: An argument-free launch is the interactive menu experience. The unelevated launcher exits after starting the elevated window.
::
:: A launch containing command-line arguments waits for completion so RMM,remote execution, deployment tools, and wrapper scripts receive the elevated TBOK process's actual exit code.
if "%~1"=="" (
    set "ELEVATE_WAIT_FOR_RESULT=0"
) else (
    set "ELEVATE_WAIT_FOR_RESULT=1"
)

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $quote=[char]34;" ^
    "    $batchCommand=$quote+$env:ELEVATE_SCRIPT+$quote;" ^
    "    if($env:ELEVATE_ARGUMENTS){" ^
    "        $batchCommand+=' '+$env:ELEVATE_ARGUMENTS;" ^
    "    };" ^
    "    $cmdArguments='/d /c '+$quote+$batchCommand+$quote;" ^
    "    $startParameters=@{" ^
    "        FilePath=$env:ComSpec;" ^
    "        Verb='RunAs';" ^
    "        WorkingDirectory=$env:ELEVATE_WORKDIR;" ^
    "        ArgumentList=$cmdArguments;" ^
    "        ErrorAction='Stop'" ^
    "    };" ^
    "    if($env:ELEVATE_WAIT_FOR_RESULT -eq '1'){" ^
    "        $process=Start-Process @startParameters -Wait -PassThru;" ^
    "        exit [int]$process.ExitCode;" ^
    "    }else{" ^
    "        Start-Process @startParameters | Out-Null;" ^
    "        exit 0;" ^
    "    };" ^
    "} catch {" ^
    "    Write-Error ('Elevation launch failed: '+$_.Exception.Message);" ^
    "    exit 1;" ^
    "}"

set "ELEVATE_RC=%ERRORLEVEL%"

set "ELEVATE_SCRIPT="
set "ELEVATE_WORKDIR="
set "ELEVATE_ARGUMENTS="
set "ELEVATE_WAIT_FOR_RESULT="

if not "%ELEVATE_RC%"=="0" (
    
    echo ERROR: Administrative elevation could not be completed.
    echo Elevation returned exit code %ELEVATE_RC%.
    
)

exit /b %ELEVATE_RC%

:GotPrivileges
cls
:: Establish a known-valid local working directory after elevation.
:: The script and output paths remain absolute through TBOK_SCRIPT_PATH
:: and TBOK_SCRIPT_DIR, so this does not change their locations.
cd /d "%SystemRoot%\System32" >nul 2>&1
if errorlevel 1 (
    echo ERROR: TBOK could not establish a valid System32 working directory.
    exit /b 1
)
TITLE TBOK Windows Performance Optimizer Version %version% %verdate%
ECHO Script elevated successfully


::ECHO Checking PowerShell Requirements
call :CheckPowerShellRequirements

if errorlevel 1 (
    
    echo ERROR: TBOK requires Windows PowerShell 5.1 or later.
    echo ERROR: One or more required Windows PowerShell capabilities are unavailable.
    
    pause
    exit /b 1
)

if "%~1"=="" (
    ECHO Analyzing System to create optimized plan, please wait...
    call :ShowAnalysisProgress 0 "Starting system analysis"
    call :ShowAnalysisProgress 1 "Confirming administrative context"
    call :ShowAnalysisProgress 2 "Validating execution environment"
    call :ShowAnalysisProgress 3 "Checking Windows PowerShell capabilities"
    call :ShowAnalysisProgress 4 "Preparing hardware discovery"
)

goto :TBOK-MAIN

:DetectNpu
:: Fix20: TBOK_HAS_NPU=1 when Windows lists a neural processor in Device Manager
:: (device class ComputeAccelerator). Copilot+ features require one.
set "TBOK_HAS_NPU=0"
set "TBOK_NPU_NAME="
for /f "tokens=1,* delims=|" %%A in ('powershell.exe -NoLogo -NoProfile -NonInteractive -Command "try{$n=@(Get-CimInstance Win32_PnPEntity -ErrorAction Stop|Where-Object{$_.PNPClass -eq 'ComputeAccelerator'});if($n.Count){'1|'+$n[0].Name}else{'0|none'}}catch{'0|query failed'}" 2^>nul') do (
    set "TBOK_HAS_NPU=%%A"
    set "TBOK_NPU_NAME=%%B"
)
if not "!TBOK_HAS_NPU!"=="1" set "TBOK_HAS_NPU=0"
call :LOG Neural processor: !TBOK_NPU_NAME!
exit /b 0

:ResolveSettingGates
:: Fix15: Windows build and installed Office versions for build- and product-specific settings.
:: TBOK_OS_BUILD stays 0 when unknown, which keeps the earlier always-apply behavior.
set "TBOK_OS_BUILD=0"
for /f "tokens=2,*" %%A in ('%SystemRoot%\System32\reg.exe query "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuildNumber 2^>nul') do if /I "%%A"=="REG_SZ" set "TBOK_OS_BUILD=%%B"
for /f "delims=0123456789" %%A in ("%TBOK_OS_BUILD%") do set "TBOK_OS_BUILD=0"
set "TBOK_OFFICE15="
set "TBOK_OFFICE16="
for %%K in ("HKLM\SOFTWARE\Microsoft\Office" "HKLM\SOFTWARE\WOW6432Node\Microsoft\Office") do (
    "%SystemRoot%\System32\reg.exe" query "%%~K\15.0\Common\InstallRoot" /v Path >nul 2>&1 && set "TBOK_OFFICE15=1"
    "%SystemRoot%\System32\reg.exe" query "%%~K\16.0\Common\InstallRoot" /v Path >nul 2>&1 && set "TBOK_OFFICE16=1"
)
"%SystemRoot%\System32\reg.exe" query "HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration" >nul 2>&1 && set "TBOK_OFFICE16=1"
set "TBOK_OFFICE_VERSIONS="
if defined TBOK_OFFICE15 set "TBOK_OFFICE_VERSIONS=15.0"
if defined TBOK_OFFICE16 set "TBOK_OFFICE_VERSIONS=%TBOK_OFFICE_VERSIONS% 16.0"
exit /b 0

:ApplyDxUserGlobalSettings
:: Fix17: Settings > Display > Graphics options stored per user in the
:: DirectXUserGlobalSettings string. Turns on each entry listed in TBOK_DX_TOKENS:
::   VRROptimizeEnable       - Variable refresh rate for games, Windows 10 1903 and later.
::                             Used only with a VRR-capable display and driver.
::   SwapEffectUpgradeEnable - Optimizations for windowed games, Windows 11 22H2 and later.
:: Other entries in the string, such as Auto HDR and GPU preference, are kept.
:: Usage: set TBOK_DX_TOKENS, then call :ApplyDxUserGlobalSettings "HKU\SID or mounted profile root"
setlocal EnableExtensions EnableDelayedExpansion
set "DX_KEY=%~1\Software\Microsoft\DirectX\UserGpuPreferences"
set "DX_CUR="
for /f "tokens=1,2,*" %%A in ('%SystemRoot%\System32\reg.exe query "!DX_KEY!" /v DirectXUserGlobalSettings 2^>nul') do if /I "%%A"=="DirectXUserGlobalSettings" set "DX_CUR=%%C"
set "DX_MISSING="
for %%K in (%TBOK_DX_TOKENS%) do (
    set "DX_HAS="
    if defined DX_CUR for %%T in ("!DX_CUR:;=" "!") do if /I "%%~T"=="%%K=1" set "DX_HAS=1"
    if not defined DX_HAS set "DX_MISSING=1"
)
set "DX_NEW="
if defined DX_MISSING (
    if defined DX_CUR for %%T in ("!DX_CUR:;=" "!") do if not "%%~T"=="" (
        set "DX_T=%%~T"
        set "DX_DROP="
        for /f "tokens=1 delims==" %%N in ("%%~T") do for %%K in (%TBOK_DX_TOKENS%) do if /I "%%N"=="%%K" set "DX_DROP=1"
        if not defined DX_DROP set "DX_NEW=!DX_NEW!!DX_T!;"
    )
    for %%K in (%TBOK_DX_TOKENS%) do set "DX_NEW=!DX_NEW!%%K=1;"
) else (
    set "DX_NEW=!DX_CUR!"
)
endlocal & set "TBOK_DX_KEY=%DX_KEY%" & set "TBOK_DX_NEW=%DX_NEW%"
call :SetRegistryValue "%TBOK_DX_KEY%" "DirectXUserGlobalSettings" "REG_SZ" "%TBOK_DX_NEW%" "Graphics settings - VRR and windowed games - for %~1"
set "TBOK_DX_RC=%ERRORLEVEL%"
set "TBOK_DX_KEY="
set "TBOK_DX_NEW="
exit /b %TBOK_DX_RC%

:AuditDxUserGlobalSettings
:: Fix17: Audit check for each entry in TBOK_DX_TOKENS for the current user.
set "AW_CUR="
for /f "tokens=1,2,*" %%A in ('%SystemRoot%\System32\reg.exe query "HKCU\Software\Microsoft\DirectX\UserGpuPreferences" /v DirectXUserGlobalSettings 2^>nul') do if /I "%%A"=="DirectXUserGlobalSettings" set "AW_CUR=%%C"
for %%K in (%TBOK_DX_TOKENS%) do call :AuditDxToken "%%K"
set "AW_CUR="
exit /b 0

:AuditDxToken
setlocal EnableExtensions EnableDelayedExpansion
set "AW_ON="
if defined AW_CUR for %%T in ("!AW_CUR:;=" "!") do if /I "%%~T"=="%~1=1" set "AW_ON=1"
endlocal & set "AW_ON=%AW_ON%"
set "AW_DESC=%~1"
if /I "%~1"=="SwapEffectUpgradeEnable" set "AW_DESC=Optimizations for windowed games"
if /I "%~1"=="VRROptimizeEnable" set "AW_DESC=Variable refresh rate for games"
if defined AW_ON (call :AuditRecordPass "%AW_DESC% is on.") else (call :AuditRecordChange "%AW_DESC%" "Off or not configured" "On" "OPTIMIZE" "Graphics")
set "AW_ON="
set "AW_DESC="
exit /b 0

:TestPowerModeAvailable
:: Fix17: Returns 0 when Settings > Power mode exists and applies on this PC:
:: Windows 10 1709 or later, an Intel or AMD processor, and the Balanced plan active.
if not defined TBOK_OS_BUILD call :ResolveSettingGates
if %TBOK_OS_BUILD% LSS 16299 exit /b 1
if /I "%PROCESSOR_ARCHITECTURE%"=="ARM64" exit /b 2
if /I "%PROCESSOR_ARCHITEW6432%"=="ARM64" exit /b 2
call :ClassifyActivePowerPlan
if not "%TBOK_PM_PLAN%"=="BALANCED" exit /b 3
exit /b 0

:ClassifyActivePowerPlan
:: Fix18: TBOK_PM_ACTIVE = active plan GUID. TBOK_PM_PLAN = BALANCED, BUILTIN
:: (Windows High performance, Power saver or Ultimate Performance), or OTHER
:: (manufacturer or custom plan, which TBOK does not replace).
set "TBOK_PM_ACTIVE="
set "TBOK_PM_PLAN=OTHER"
for /f "tokens=4" %%G in ('%SystemRoot%\System32\powercfg.exe /getactivescheme 2^>nul') do if not defined TBOK_PM_ACTIVE set "TBOK_PM_ACTIVE=%%G"
if /I "%TBOK_PM_ACTIVE%"=="381b4222-f694-41f0-9685-ff5bb260df2e" set "TBOK_PM_PLAN=BALANCED"
if /I "%TBOK_PM_ACTIVE%"=="8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c" set "TBOK_PM_PLAN=BUILTIN"
if /I "%TBOK_PM_ACTIVE%"=="a1841308-3541-4fab-bc81-f71556f20b4a" set "TBOK_PM_PLAN=BUILTIN"
if /I "%TBOK_PM_ACTIVE%"=="e9a42b02-d5df-448d-aa00-03f14749eb61" set "TBOK_PM_PLAN=BUILTIN"
exit /b 0

:CaptureBalancedPowerSetting
:: Fix18: saves Balanced's original AC and DC values for one setting before
:: TBOK copies the user's value into it, so Undo Gaming can put them back.
:: Usage: call :CaptureBalancedPowerSetting "SubgroupGUID" "SettingGUID"
REM Fix20: Windows blocks registry writes under Power\User\PowerSchemes, so the
REM original values are saved to gaming-power.original and Undo restores them with powercfg.
set "TBOK_BP_AC="
set "TBOK_BP_DC="
call :CapturePowerSettingValues "381b4222-f694-41f0-9685-ff5bb260df2e" "%~1" "%~2" "TBOK_BP"
if not defined TBOK_BP_AC if not defined TBOK_BP_DC (call :LOG ERROR: Balanced plan value %~2 could not be read.&exit /b 1)
if defined TBOK_BP_AC call :SaveGamingPowerOriginal "BAL.%~1.%~2.AC" "%TBOK_BP_AC%"
if defined TBOK_BP_DC call :SaveGamingPowerOriginal "BAL.%~1.%~2.DC" "%TBOK_BP_DC%"
set "TBOK_BP_AC="
set "TBOK_BP_DC="
exit /b 0

:SwitchLaptopToBalanced
:: Fix18: power mode only works with Balanced. Switches from a Windows built-in
:: plan to Balanced, keeping the user's display, sleep, lock-screen and lid
:: settings. Manufacturer and custom plans are never replaced.
:: Returns 0 when Balanced is active afterwards, 1 on failure, 2 when skipped.
call :ClassifyActivePowerPlan
if "%TBOK_PM_PLAN%"=="BALANCED" exit /b 0
if "%TBOK_PM_PLAN%"=="OTHER" (
    call :Status "      Power mode skipped: a manufacturer or custom power plan is active and was kept."
    call :LOG NOTICE: Active power plan %TBOK_PM_ACTIVE% is not a Windows built-in plan. It was kept, so plugged-in power mode was not changed.
    exit /b 2
)
"%SystemRoot%\System32\powercfg.exe" /query 381b4222-f694-41f0-9685-ff5bb260df2e >nul 2>&1
if errorlevel 1 (
    call :Status "      Power mode skipped: the Balanced power plan is not present on this PC."
    call :LOG NOTICE: The Balanced power plan was not found, so the active plan was kept.
    exit /b 2
)
call :Status "      Switching to the Balanced power plan so power mode applies..."
call :CaptureGamingPowerPreferences
if errorlevel 1 exit /b 1
call :CaptureBalancedPowerSetting "7516b95f-f776-4464-8c53-06167f40cc99" "3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e"
if errorlevel 1 exit /b 1
call :CaptureBalancedPowerSetting "7516b95f-f776-4464-8c53-06167f40cc99" "8ec4b3a5-6868-48c2-be75-4f3044be88a7"
if errorlevel 1 exit /b 1
call :CaptureBalancedPowerSetting "238c9fa8-0aad-41ed-83f4-97be242c8f20" "29f6c1db-86da-48c5-9fdb-f2b67b1f44da"
if errorlevel 1 exit /b 1
call :CaptureBalancedPowerSetting "4f971e89-eebd-4455-a8de-9e59040e7347" "5ca83367-6e45-459f-a27b-476b1d01c936"
if errorlevel 1 exit /b 1
set "TBOK_POWER_TARGET_NAME=Balanced"
call :ApplyPreservedGamingPowerPreferences "381b4222-f694-41f0-9685-ff5bb260df2e"
if errorlevel 1 exit /b 1
"%SystemRoot%\System32\powercfg.exe" /setactive 381b4222-f694-41f0-9685-ff5bb260df2e >>"%LOGFILE%" 2>&1
if errorlevel 1 (call :LOG ERROR: The Balanced power plan could not be activated.&exit /b 1)
call :LOG Balanced power plan activated with the user's display, sleep, lock-screen and lid settings. Undo Gaming restores the previous plan.
exit /b 0

:ConfigureLaptopPowerMode
:: Fix17: Settings > System > Power > Power mode, Plugged in = Best performance.
:: Battery power mode is left unchanged. Fix20: set only while plugged in; a
:: failure is a warning, so Gaming still succeeds and /RESTART still runs.
call :TestPowerModeAvailable
set "PM_RC=%ERRORLEVEL%"
if "%PM_RC%"=="1" (call :LOG Power mode is not available before Windows 10 version 1709 - skipped.&set "PM_RC="&exit /b 0)
if "%PM_RC%"=="2" (call :LOG Power mode is not available on Arm64 processors - skipped.&set "PM_RC="&exit /b 0)
set "PM_SW=0"
if "%PM_RC%"=="3" (
    call :SwitchLaptopToBalanced
    set "PM_SW=!ERRORLEVEL!"
)
set "PM_RC="
if "%PM_SW%"=="1" (set "PM_SW="&exit /b 1)
if "%PM_SW%"=="2" (set "PM_SW="&exit /b 0)
set "PM_SW="
call :Status "      Setting plugged-in power mode to Best performance..."
REM Fix20: Windows blocks registry writes under Power\User\PowerSchemes even for
REM administrators, so power mode is set through the Windows power API, the same
REM way the Settings app does. The original mode is saved first for Undo Gaming.
call :SaveGamingPowerOverlayOriginal
set "TBOK_PM_MODE=APPLY"
call :RunPowerModePayload >>"%LOGFILE%" 2>&1
set "PM_APPLY_RC=!ERRORLEVEL!"
set "TBOK_PM_MODE="
if "!PM_APPLY_RC!"=="3" (
    call :Status "      Power mode skipped: the PC is on battery. Run Gaming while plugged in to set it."
    set "PM_APPLY_RC="
    exit /b 0
)
if not "!PM_APPLY_RC!"=="0" (
    call :LOG WARNING: Plugged-in power mode could not be set automatically. Set Best performance in Settings, System, Power.
    set "PM_APPLY_RC="
    exit /b 0
)
set "PM_APPLY_RC="
call :Status "      Plugged-in power mode is Best performance."
exit /b 0

:SaveGamingPowerOverlayOriginal
:: Fix20: saves the original plugged-in power mode once, for Undo Gaming.
set "PM_ORIG=NONE"
for /f "tokens=1,2,*" %%A in ('%SystemRoot%\System32\reg.exe query "HKLM\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes" /v ActiveOverlayAcPowerScheme 2^>nul') do if /I "%%A"=="ActiveOverlayAcPowerScheme" set "PM_ORIG=%%C"
call :SaveGamingPowerOriginal "OVERLAY_AC" "%PM_ORIG%"
set "PM_ORIG="
exit /b 0

:SaveGamingPowerOriginal
:: Fix20: Usage: call :SaveGamingPowerOriginal "NAME" "VALUE". The first saved value is kept.
setlocal EnableExtensions DisableDelayedExpansion
set "GP_FILE=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\gaming-power.original"
if not exist "%ProgramData%\TBOK\Rollback\Baseline\OriginalState" mkdir "%ProgramData%\TBOK\Rollback\Baseline\OriginalState" >nul 2>&1
if exist "%GP_FILE%" "%SystemRoot%\System32\findstr.exe" /B /I /L /C:"%~1=" "%GP_FILE%" >nul 2>&1 && (endlocal&exit /b 0)
>>"%GP_FILE%" echo(%~1=%~2
endlocal&exit /b 0

:RunPowerModePayload
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$prefix='::TBOK-POWERMODE-PS::';$payload=foreach($line in [IO.File]::ReadLines($env:TBOK_SCRIPT_PATH)){if($line.StartsWith($prefix,[StringComparison]::Ordinal)){$line.Substring($prefix.Length)}};if(-not$payload){throw'Embedded TBOK-POWERMODE-PS payload was not found.'};& ([ScriptBlock]::Create(($payload-join[Environment]::NewLine)));if($null-eq$global:LASTEXITCODE){exit 0}else{exit [int]$global:LASTEXITCODE}"
exit /b

:RestoreGamingPowerMode
:: Fix20: restores Balanced plan values and the plugged-in power mode that
:: laptop Gaming changed, using powercfg and the Windows power API.
if /I not "%TBOK_UNDO_SCOPE%"=="ALL" if /I not "%TBOK_UNDO_SCOPE%"=="GAMING" exit /b 0
if not exist "%ProgramData%\TBOK\Rollback\Baseline\OriginalState\gaming-power.original" exit /b 0
call :Status "      Power mode and Balanced plan settings..."
set "TBOK_GP_FILE=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\gaming-power.original"
set "TBOK_PM_MODE=RESTORE"
call :RunPowerModePayload >>"%LOGFILE%" 2>&1
set "GP_RC=%ERRORLEVEL%"
set "TBOK_PM_MODE="
set "TBOK_GP_FILE="
if "%GP_RC%"=="3" call :Status "        NOTICE: The original plugged-in power mode was not restored. See the log."
if "%GP_RC%"=="1" (set "GP_RC="&call :Status "        FAILED - see the log for details."&exit /b 1)
set "GP_RC="
exit /b 0

:AuditLaptopPowerMode
call :TestPowerModeAvailable
set "PM_RC=%ERRORLEVEL%"
if "%PM_RC%"=="1" (set "PM_RC="&exit /b 0)
if "%PM_RC%"=="2" (set "PM_RC="&exit /b 0)
if "%PM_RC%"=="3" (
    set "PM_RC="
    if "%TBOK_PM_PLAN%"=="OTHER" (call :AuditRecordPass "A manufacturer or custom power plan is active and is kept, so power mode is not changed.") else (call :AuditRecordChange "Active power plan" "%TBOK_PM_ACTIVE%" "Balanced, with plugged-in power mode Best performance" "GAMING" "Power")
    exit /b 0
)
set "PM_RC="
set "PM_CUR="
for /f "tokens=1,2,*" %%A in ('%SystemRoot%\System32\reg.exe query "HKLM\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes" /v ActiveOverlayAcPowerScheme 2^>nul') do if /I "%%A"=="ActiveOverlayAcPowerScheme" set "PM_CUR=%%C"
if /I "%PM_CUR%"=="ded574b5-45a0-4f42-8737-46345c09c238" (call :AuditRecordPass "Plugged-in power mode is Best performance."&set "PM_CUR="&exit /b 0)
if not defined PM_CUR set "PM_CUR=Not configured"
call :AuditRecordChange "Plugged-in power mode" "%PM_CUR%" "Best performance" "GAMING" "Power"
set "PM_CUR="
exit /b 0

:ApplySettings
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG ========= Apply Tweaks to User Registry Hives and Default ==============
set "BASE=%~1"
if not defined TBOK_OS_BUILD call :ResolveSettingGates
if not defined TBOK_PROFILE_CAPTURE_ONLY call :Status "        - Explorer, taskbar and visual preferences..."
if not defined BASE (
    call :LOG ERROR: ApplySettings called with no registry hive.
    exit /b 2
)
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG *****************************************************************
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Applying User Registry settings to %BASE%
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG *****************************************************************
::***********************************************USER HKCU REGISTRY KEYS*******************************************

if defined TBOK_RESET_EXPLORERVIEWS (
    if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Resetting saved Explorer folder views and disabling folder type auto-discovery - /RESETEXPLORERVIEWS
    call :DeleteRegistryKeyIfPresent "%BASE%\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags" "Explorer Bags for %BASE%"
    call :DeleteRegistryKeyIfPresent "%BASE%\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\BagMRU" "Explorer BagMRU for %BASE%"
    call :EnsureRegistryKey "%BASE%\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell" "Explorer AllFolders Shell key for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell" "FolderType" "REG_SZ" "NotSpecified" "Explorer AllFolders FolderType for %BASE%"
) else (
    if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Explorer folder views are preserved. Use /RESETEXPLORERVIEWS to reset them.
)

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Preference- Default Explorer to open at "This PC" as default instead of the quick menu
::--1 - fastest load --2 is default quick access - and 3 is downloads
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "LaunchTo" "REG_DWORD" "1" "Explorer LaunchTo for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling allowing Windows apps to run in the background systemwide
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" "GlobalUserDisabled" "REG_DWORD" "1" "GlobalUserDisabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Enabling Game Mode always on which helps reduce background system resource usage
::Game Mode gives the foreground game priority access to CPU resources.
::AMD dual-CCD X3D processors rely on Game Mode and Game Bar game detection to prefer the 3D V-Cache CCD.
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\GameBar" "AutoGameModeEnabled" "REG_DWORD" "1" "AutoGameModeEnabled for %BASE%"
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Enabling variable refresh rate for games - Windows 10 1903 and later - and Optimizations for windowed games - Windows 11 22H2 and later - for %BASE%
set "TBOK_DX_TOKENS="
if %TBOK_OS_BUILD% GEQ 18362 set "TBOK_DX_TOKENS=VRROptimizeEnable"
if %TBOK_OS_BUILD% GEQ 22621 set "TBOK_DX_TOKENS=VRROptimizeEnable SwapEffectUpgradeEnable"
if defined TBOK_DX_TOKENS call :ApplyDxUserGlobalSettings "%BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Preference - enabling the taskbar End Task command
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings" "TaskbarEndTask" "REG_DWORD" "1" "TaskbarEndTask for %BASE%"

::AutoEndTasks=1 does not add a taskbar menu item. It makes Windows close applications
::that block sign-out or shutdown without showing the save prompt, discarding unsaved
::work. The taskbar End Task item is TaskbarEndTask, set earlier in this section.
::The value is removed so profiles changed by earlier TBOK versions return to the default.
::It is enabled only by the /ALLOWFORCECLOSE opt-in switch or Tools option 6.
if defined TBOK_ALLOWFORCECLOSE (
    call :LOG WARNING: AutoEndTasks is enabled by explicit /ALLOWFORCECLOSE request for %BASE%.
    call :SetRegistryValueQuiet "%BASE%\Control Panel\Desktop" "AutoEndTasks" "REG_SZ" "1" "AutoEndTasks for %BASE%"
) else (
    if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Removing AutoEndTasks so apps can prompt to save at sign-out and shutdown
    call :DeleteRegistryValueIfPresent "%BASE%\Control Panel\Desktop" "AutoEndTasks" "AutoEndTasks for %BASE%"
)

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Preference -Enabling show full right-click context menus in Windows 11
call :EnsureRegistryKey "%BASE%\SOFTWARE\CLASSES\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" "Classic context-menu InprocServer32 key for %BASE%"
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling bing search in start menu -keep the start menu local
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Search" "BingSearchEnabled" "REG_DWORD" "0" "BingSearchEnabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Enable allow Pinning more apps on the start menu for less wasted space -such a big start menu
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "Start_Layout" "REG_DWORD" "1" "Start_Layout Expanded Pinning for %BASE%"


if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Setting speed up menu show delay - Windows default is 400ms - why wait so long
call :SetRegistryValueQuiet "%BASE%\Control Panel\Desktop" "MenuShowDelay" "REG_SZ" "10" "MenuShowDelay 10ms for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling some gaudy resource consuming desktop visual effects -explorer
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Setting visual effects setting to custom
:: 3 is custom - default 0 - 1 best appearance - 2 best performance but takes windows look to 1990
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" "VisualFXSetting" "REG_DWORD" "3" "VisualFXSetting for %BASE%"

::disable taskbar animations
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarAnimations" "REG_DWORD" "0" "TaskbarAnimations for %BASE%"

::copilot icon in taskbar
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarAI" "REG_DWORD" "0" "TaskbarAI for %BASE%"

::Enable alpha blending selection
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ListviewAlphaSelect" "REG_DWORD" "1" "ListViewAlphaSelect for %BASE%"

::Enable list view shadows
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ListviewShadow" "REG_DWORD" "1" "ListViewShadow for %BASE%"

::Hide the Chat consumer Teams taskbar button - Windows 11 builds before 23H2 only
if %TBOK_OS_BUILD% GEQ 22000 if %TBOK_OS_BUILD% LSS 22631 call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarMn" "REG_DWORD" "0" "TaskbarMn for %BASE%"

::Enable dragging full windows instead of just the frame
call :SetRegistryValueQuiet "%BASE%\Control Panel\Desktop" "DragFullWindows" "REG_SZ" "1" "DragFullWindows for %BASE%"

::Set the minimum animation speed to 0 for disable
call :SetRegistryValueQuiet "%BASE%\Control Panel\Desktop\WindowMetrics" "MinAnimate" "REG_SZ" "0" "MinAnimate for %BASE%"

::Reducing the keyboard key-repeat delay to its shortest setting -KeyboardDelay 0 is about 250 ms-
call :SetRegistryValueQuiet "%BASE%\Control Panel\Keyboard" "KeyboardDelay" "REG_SZ" "0" "KeyboardDelay for %BASE%"

::Disable Windows Aero Peek
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\DWM" "EnableAeroPeek" "REG_DWORD" "0" "DisableAeroPeek for %BASE%"

::Optional Preference Taskbar StartMenu alignment left
::call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarAl" "REG_DWORD" "0" "TaskBarAlignment for %BASE%"

::call :LOG Disable transparency effects - optional - left enabled for WindHawk TransparentTB and WallpaperEngine
::call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" "EnableTransparency "REG_DWORD" "0" "EnableTransparency for %BASE%"

::research this - possible webview dependency removal - found all over the place - runaway webview2.exe processes
::call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "WebView" "REG_DWORD" "0" "Webview for %BASE%

:advertising
if not defined TBOK_PROFILE_CAPTURE_ONLY call :Status "        - Ads, suggestions and privacy preferences..."
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Start Disabling User level ads in Windows

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disable Explorer search box suggestions -Ads-
call :SetRegistryValueQuiet "%BASE%\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" "REG_DWORD" "1" "DisableSearchBoxSuggestions for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling file explorer ads
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ShowSyncProviderNotifications" "REG_DWORD" "0" "ShowSyncProviderNotifications for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling Account ads - This one Microsoft might change as it is relatively new
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "Start_AccountNotifications" "REG_DWORD" "0" "Start_AccountNotifications for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disable recurring finish setup ads named "Suggest ways to get the most out of Windows"
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement" "ScoobeSystemSettingEnabled" "REG_DWORD" "0" "ScoobeSystemSettingEnabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling lock screen tips and ads
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "RotatingLockScreenOverlayEnabled" "REG_DWORD" "0" "RotatingLockScreenOverlayEnabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling personalized ads
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo" "Enabled" "REG_DWORD" "0" "AdvertisingInfo Disabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling welcome experience ads
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-310093Enabled" "REG_DWORD" "0" "SubscribedContent-310093Enabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling settings ads
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338387Enabled" "REG_DWORD" "0" "SubscribedContent-338387Enabled for %BASE%"

call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-353694Enabled" "REG_DWORD" "0" "SubscribedContent-353694Enabled for %BASE%"

call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-353696Enabled" "REG_DWORD" "0" "SubscribedContent-353696Enabled for %BASE%"

call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SystemPaneSuggestionsEnabled" "REG_DWORD" "0" "SystemPaneSuggestionsEnabled for %BASE%"


if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling auto install of suggested apps - "Get more out of windows" ad space
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338388Enabled" "REG_DWORD" "0" "SubscribedContent-338388Enabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling general tips and ads - why are these together Microslop
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338389Enabled" "REG_DWORD" "0" "SubscribedContent-338389Enabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling home screen ads
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338393Enabled" "REG_DWORD" "0" "SubscribedContent-338393Enabled for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling Timeline Suggestions ads
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-353698Enabled" "REG_DWORD" "0" "SubscribedContent-353698Enabled for %BASE%"

call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SilentInstalledAppsEnabled" "REG_DWORD" "0" "SilentInstalledAppsEnabled for %BASE%"


if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disable Windows Content Delivery
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "ContentDeliveryAllowed" "REG_DWORD" "0" "ContentDeliveryAllowed for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disable automatic enabling of OEM and Preinstalled apps
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "OemPreInstalledAppsEnabled" "REG_DWORD" "0" "OemPreInstalledAppsEnabled for %BASE%"

call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "PreInstalledAppsEnabled" "REG_DWORD" "0" "PreInstalledAppsEnabled for %BASE%"

call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "PreInstalledAppsEverEnabled" "REG_DWORD" "0" "PreInstalledAppsEverEnabled for %BASE%"

::Windows Diagnostics Feedback request frequency
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Siuf\Rules" "NumberOfSIUFInPeriod" "REG_DWORD" "0" "NumberOfSIUFInPeriod for %BASE%"
call :DeleteRegistryValueIfPresent "%BASE%\SOFTWARE\Microsoft\Siuf\Rules" "PeriodInNanoSeconds" "PeriodInNanoSeconds for %BASE%"
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableTailoredExperiencesWithDiagnosticData" "REG_DWORD" "1" "DisableTailoredExperiencesWithDiagnosticData for %BASE%"

call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager" "EnthusiastMode" "REG_DWORD" "1" "EnthusiastMode for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling start menu ads method 2
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "Start_IrisRecommendations" "REG_DWORD" "0" "Start_IrisRecommendations %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling tailored experiences with telemetry
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Privacy" "TailoredExperiencesWithDiagnosticDataEnabled" "REG_DWORD" "0" "TailoredExperiencesWithDiagnosticDataEnabled for %BASE%"

if not defined TBOK_PROFILE_CAPTURE_ONLY call :Status "        - Taskbar, Copilot and Office telemetry preferences..."
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Preference- Disable the TaskView button in the taskbar - same as "Win tab" -clutter
call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ShowTaskViewButton" "REG_DWORD" "0" "ShowTaskViewButton for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disable the people button in the taskbar
if %TBOK_OS_BUILD% LSS 22000 call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced\People" "PeopleBand" "REG_DWORD" "0" "PeopleBand for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Hide the meet now button on the taskbar
if %TBOK_OS_BUILD% LSS 22000 call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" "HideSCAMeetNow" "REG_DWORD" "1" "HideSCAMeetNow for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Set the searchbox taskbar to icon only for less wasted space
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Search" "SearchboxTaskbarMode" "REG_DWORD" "1" "SearchboxTaskbarMode for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disabling Cross-Device Resume -optional but reverse this if you sync your phone to your pc - honestly your web browser should do this - mostly web
call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration" "IsResumeAllowed" "REG_DWORD" "0" "IsResumeAllowed for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Disable MS Co-pilot per user registry settings -standard version - not m365 copilot
call :SetRegistryValueQuiet "%BASE%\Software\Policies\Microsoft\Windows\WindowsCopilot" "TurnOffWindowsCopilot" "REG_DWORD" "1" "TurnOffWindowsCopilot for %BASE%"
if %TBOK_OS_BUILD% LSS 26100 call :SetRegistryValueQuiet "%BASE%\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ShowCopilotButton" "REG_DWORD" "0" "ShowCopilotButton for %BASE%"
if %TBOK_OS_BUILD% LSS 26100 call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsCopilot" "AllowCopilotRuntime" "REG_DWORD" "0" "AllowCopilotRuntime for %BASE%"

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG --- Disable Microsoft Office logging and telemetry
for %%V in (%TBOK_OFFICE_VERSIONS%) do (
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\%%V\Outlook\Options\Mail" "EnableLogging" "REG_DWORD" "0" "EnableLogging Office %%V for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\%%V\Outlook\Options\Calendar" "EnableCalendarLogging" "REG_DWORD" "0" "EnableCalendarLogging Office %%V for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\%%V\Word\Options" "EnableLogging" "REG_DWORD" "0" "EnableLogging Word %%V for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Policies\Microsoft\Office\%%V\OSM" "EnableLogging" "REG_DWORD" "0" "Enable Logging OSM %%V for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Policies\Microsoft\Office\%%V\OSM" "EnableUpload" "REG_DWORD" "0" "EnableUpload OSM %%V for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\%%V\Common" "QMEnable" "REG_DWORD" "0" "Office %%V QMEnable for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\%%V\Common\Feedback" "Enabled" "REG_DWORD" "0" "Office %%V Feedback for %BASE%"
)
if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG --- Disable Microsoft Office client telemetry keys
if defined TBOK_OFFICE16 (
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\Common\ClientTelemetry" "DisableTelemetry" "REG_DWORD" "1" "Disable Common Telemetry for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\16.0\Common\ClientTelemetry" "DisableTelemetry" "REG_DWORD" "1" "Office 16 Client Telemetry for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\Common\ClientTelemetry" "VerboseLogging" "REG_DWORD" "0" "Common ClientTelemetry for %BASE%"
    call :SetRegistryValueQuiet "%BASE%\SOFTWARE\Microsoft\Office\16.0\Common\ClientTelemetry" "VerboseLogging" "REG_DWORD" "0" "Office 16 VerboseLogging for %BASE%"
)

if not defined TBOK_PROFILE_SUMMARY_MODE call :LOG Accessibility StickyKeys settings are left unchanged.

::disabled this section because it negatively affects chips with CCD cache routing -X3d etc- and e-core parking when gaming
::add logic to detect if processor has CCD cache before disbling - for now leave as is
::disable game DVR
::call :SetRegistryValueQuiet "%BASE%\System\GameConfigStore" "GameDVR_Enabled" "REG_DWORD" "0" "GameDVR_Enabled for %BASE%"
::call :SetRegistryValueQuiet "%BASE%\System\GameConfigStore" "GameDVR_FSEBehavior" "REG_DWORD" "2" "GameDVR_FSEBehavior for %BASE%"
::call :SetRegistryValueQuiet "%BASE%\System\GameConfigStore" "GameDVR_FSEBehaviorMode" "REG_DWORD" "2" "GameDVR_FSEBehaviorMode for %BASE%"
::call :SetRegistryValueQuiet "%BASE%\System\GameConfigStore" "GameDVR_HonorUserFSEBehaviorMode" "REG_DWORD" "0" "GameDVR_HonorUserFSEBehaviorMode for %BASE%"
::call :SetRegistryValueQuiet "%BASE%\System\GameConfigStore" "GameDVR_EFSEFeatureFlags" "REG_DWORD" "0" "GameDVR_EFSEFeatureFlags for %BASE%"

set "BASE="
if defined TBOK_PROFILE_SUMMARY_MODE (
    if not "%TBOK_PROFILE_FAILED%"=="0" (
        exit /b 1
    )
)
exit /b 0

:: ---------------------------------------------------------------------
:: Perf3-Fix2: hot registry helpers are placed here, directly after the
:: per-user policy. CMD searches forward from the caller for a CALL label,
:: so this keeps the per-setting search short instead of scanning ~600 KB.
:: ---------------------------------------------------------------------

::helper for writing registry values to avoid writing extra lines of code per command for errors and logging
:: Uses REG QUERY and REG ADD only for faster machine-level registry processing.
:: Equivalent hexadecimal and decimal DWORD representations may be reapplied.

:SetRegistryValueWarningOnly
:: Best-effort machine-policy write. Failure is warning-only and never changes
:: the operation result. Original state remains captured before a successful write.
setlocal EnableExtensions DisableDelayedExpansion
set "WR_Path=%~1"
set "WR_Name=%~2"
set "WR_Type=%~3"
set "WR_Data=%~4"
if not defined WR_Path (endlocal&call :LOG WARNING: Optional registry target was missing a path.&exit /b 0)
if not defined WR_Name (endlocal&call :LOG WARNING: Optional registry target was missing a value name.&exit /b 0)
set "WR_CurrentType="
set "WR_CurrentData="
for /f "skip=2 tokens=1,2,*" %%A in ('REG QUERY "%WR_Path%" /v "%WR_Name%" /reg:64 2^>nul') do (set "WR_CurrentType=%%B"&set "WR_CurrentData=%%C")
if /I "%WR_CurrentType%"=="%WR_Type%" if /I "%WR_CurrentData%"=="0x0" if "%WR_Data%"=="0" (endlocal&call :LOG MATCH: %~5 already equals %~4 [%~3]. No changes were made.&exit /b 0)
call :CaptureRegistryState "%WR_Path%" "" "KEY" "Registry64"
if errorlevel 1 (endlocal&call :LOG WARNING: Optional %~5 key state could not be captured; the setting was preserved.&exit /b 0)
call :CaptureRegistryState "%WR_Path%" "%WR_Name%" "VALUE" "Registry64"
if errorlevel 1 (endlocal&call :LOG WARNING: Optional %~5 original value state could not be captured; the setting was preserved.&exit /b 0)
"%SystemRoot%\System32\reg.exe" ADD "%WR_Path%" /v "%WR_Name%" /t "%WR_Type%" /d "%WR_Data%" /f /reg:64 >nul 2>>"%LOGFILE%"
set "WR_RC=%ERRORLEVEL%"
if not "%WR_RC%"=="0" (endlocal&call :LOG WARNING: Optional %~5 is access-controlled or externally managed and was preserved. Exit code: %WR_RC%.&exit /b 0)
endlocal&call :LOG Optional %~5 was configured successfully.&exit /b 0

:SetRegistryDefaultStringEmpty
:: Ensures a registry key exists and sets its unnamed (Default) value
:: to an empty REG_SZ string.
::
:: Usage:
:: call :SetRegistryDefaultStringEmpty "RegistryPath" "Description"

setlocal DisableDelayedExpansion

set "RegistryPath=%~1"
set "RegistryDescription=%~2"
set "RegistryView=/reg:64"

if /I "%RegistryPath:~0,4%"=="HKU\" set "RegistryView="
if /I "%RegistryPath:~0,11%"=="HKEY_USERS\" set "RegistryView="
set "CaptureView=Registry64"
if not defined RegistryView set "CaptureView=Native"

if not defined RegistryPath (
    endlocal
    call :LOG ERROR: SetRegistryDefaultStringEmpty was called without a registry path.
    exit /b 2
)

if not defined RegistryDescription (
    set "RegistryDescription=Default registry value"
)

call :CaptureRegistryState "%RegistryPath%" "" "DEFAULT" "%CaptureView%"
if errorlevel 1 (endlocal&call :LOG ERROR: Original state capture failed for %~2.&exit /b 1)
if defined TBOK_PROFILE_CAPTURE_ONLY (endlocal&exit /b 0)
set "TBOK_DEFAULT_QUERY_PATH=%RegistryPath%"
set "TBOK_DEFAULT_QUERY_VIEW=%CaptureView%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$path=$env:TBOK_DEFAULT_QUERY_PATH;$parts=$path.Split('\',2);if($parts.Count-ne2){exit 2};$hive=switch($parts[0].ToUpperInvariant()){'HKLM'{'LocalMachine'}'HKEY_LOCAL_MACHINE'{'LocalMachine'}'HKU'{'Users'}'HKEY_USERS'{'Users'}'HKCU'{'CurrentUser'}default{exit 2}};$view=if($env:TBOK_DEFAULT_QUERY_VIEW-eq'Registry64'){'Registry64'}elseif($env:TBOK_DEFAULT_QUERY_VIEW-eq'Registry32'){'Registry32'}else{'Default'};$base=[Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::$hive,[Microsoft.Win32.RegistryView]::$view);try{$key=$base.OpenSubKey($parts[1]);if($null-eq$key){exit 1};try{if(($key.GetValueNames()-contains '') -and ($key.GetValueKind('').ToString()-eq'String') -and ([string]$key.GetValue('')-ceq'')){exit 0};exit 1}finally{$key.Dispose()}}finally{$base.Dispose()}" >nul 2>>"%LOGFILE%"
if not errorlevel 1 (
    endlocal
    if defined TBOK_PROFILE_SUMMARY_MODE (set /a "TBOK_PROFILE_SKIPPED+=1" >nul 2>&1) else (call :LOG MATCH: %~2 already contains an empty default REG_SZ.)
    exit /b 0
)
"%SystemRoot%\System32\reg.exe" ADD "%RegistryPath%" /ve /t REG_SZ /d "" /f %RegistryView% >nul 2>>"%LOGFILE%"
set "DefaultValueRC=%ERRORLEVEL%"

if not "%DefaultValueRC%"=="0" (
    endlocal
    call :LOG ERROR: Failed to configure the empty default value for %~2.
    exit /b 1
)

if defined TBOK_PROFILE_SUMMARY_MODE (
    endlocal
    set /a "TBOK_PROFILE_APPLIED+=1" >nul 2>&1
) else (
    endlocal
    call :LOG Configured empty default value for %~2.
)

exit /b 0


:SetRequiredControlSetValue
call :SetAllControlSetValues %*
if errorlevel 1 (
    set "TBOK_SYSTEMTWEAKS_FAILED=1"
    exit /b 1
)
exit /b 0

:SetAllControlSetValues
setlocal EnableDelayedExpansion

set "TBOK_CS_RELATIVE_PATH=%~1"
set "TBOK_CS_VALUE_NAME=%~2"
set "TBOK_CS_VALUE_TYPE=%~3"
set "TBOK_CS_VALUE_DATA=%~4"
set "TBOK_CS_DESCRIPTION=%~5"
set "TBOK_CS_WRITE_FAILED=0"

if not defined TBOK_CS_RELATIVE_PATH (
    endlocal
    call :LOG ERROR: SetAllControlSetValues was called without a relative registry path.
    exit /b 2
)
if not defined TBOK_CS_VALUE_NAME (
    endlocal
    call :LOG ERROR: SetAllControlSetValues was called without a value name.
    exit /b 2
)
if not defined TBOK_CS_VALUE_TYPE (
    endlocal
    call :LOG ERROR: SetAllControlSetValues was called without a registry type.
    exit /b 2
)
if not defined TBOK_CS_CURRENT (
    endlocal
    call :LOG ERROR: Control-set mappings have not been initialized.
    exit /b 3
)
if not defined TBOK_CS_DESCRIPTION (
    set "TBOK_CS_DESCRIPTION=!TBOK_CS_VALUE_NAME!"
)
call :WriteControlSetValue ^
    "!TBOK_CS_CURRENT!" ^
    "!TBOK_CS_RELATIVE_PATH!" ^
    "!TBOK_CS_VALUE_NAME!" ^
    "!TBOK_CS_VALUE_TYPE!" ^
    "!TBOK_CS_VALUE_DATA!" ^
    "Current" ^
    "!TBOK_CS_DESCRIPTION!"

if errorlevel 1 set "TBOK_CS_WRITE_FAILED=1"
if /I not "!TBOK_CS_DEFAULT!"=="!TBOK_CS_CURRENT!" (
    call :WriteControlSetValue ^
        "!TBOK_CS_DEFAULT!" ^
        "!TBOK_CS_RELATIVE_PATH!" ^
        "!TBOK_CS_VALUE_NAME!" ^
        "!TBOK_CS_VALUE_TYPE!" ^
        "!TBOK_CS_VALUE_DATA!" ^
        "Default" ^
        "!TBOK_CS_DESCRIPTION!"

    if errorlevel 1 set "TBOK_CS_WRITE_FAILED=1"
)

if "!TBOK_CS_WRITE_FAILED!"=="1" (
    endlocal
    exit /b 1
)
endlocal
exit /b 0

:VerifyResolvedPrefetchPolicy
:: Verify persistent PrefetchParameters values and record MMAgent state as supporting evidence.
:: Return codes:
::   0 = Verified, intentionally unchanged, or effective-state verification is pending restart
::   1 = Persistent value is present but mismatches the resolved target
::   2 = Persistent value or effective observation is unavailable; caller must continue
setlocal EnableExtensions EnableDelayedExpansion
set "PrefetchVerifyRC=0"
set "PrefetchPath=HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters"
set "CurrentPrefetcher="
set "CurrentSuperfetch="
set "CurrentAppLaunchPrefetch="
set "CurrentAppPreLaunch="

call :LOG Verifying resolved Windows Prefetch and Application PreLaunch policy...
for /f "tokens=3" %%A in ('REG QUERY "!PrefetchPath!" /v EnablePrefetcher /reg:64 2^>nul ^| findstr /I /C:"EnablePrefetcher"') do set "CurrentPrefetcher=%%A"
for /f "tokens=3" %%A in ('REG QUERY "!PrefetchPath!" /v EnableSuperfetch /reg:64 2^>nul ^| findstr /I /C:"EnableSuperfetch"') do set "CurrentSuperfetch=%%A"
if not defined CurrentSuperfetch set "CurrentSuperfetch=not set"
for /f "tokens=1,2 delims=|" %%A in ('powershell.exe -NoLogo -NoProfile -NonInteractive -Command "try{$m=Get-MMAgent -ErrorAction Stop;[Console]::WriteLine(([string]$m.ApplicationLaunchPrefetching)+'|'+([string]$m.ApplicationPreLaunch));exit 0}catch{exit 1}" 2^>nul') do (
    set "CurrentAppLaunchPrefetch=%%A"
    set "CurrentAppPreLaunch=%%B"
)

if /I "!TBOK_PREFETCH_POLICY!"=="Unchanged" (
    call :LOG VERIFY: EnablePrefetcher is intentionally preserved for this hardware profile.
) else if not defined CurrentPrefetcher (
    call :LOG WARNING: EnablePrefetcher was not returned; persistent verification is incomplete.
    set "PrefetchVerifyRC=2"
) else (
    call :DwordValuesMatch "!CurrentPrefetcher!" "!TBOK_PREFETCH_POLICY!"
    if errorlevel 1 (
        call :LOG ERROR: EnablePrefetcher verification mismatch. Current=!CurrentPrefetcher! Target=!TBOK_PREFETCH_POLICY!.
        set "PrefetchVerifyRC=1"
    ) else (
        call :LOG VERIFIED: EnablePrefetcher matches target !TBOK_PREFETCH_POLICY!.
    )
)

if /I "!TBOK_PRELAUNCH_POLICY!"=="Unchanged" (
    call :LOG VERIFY: Application PreLaunch is intentionally preserved.
) else if "!TBOK_PRELAUNCH_POLICY!"=="0" (
    if /I "!CurrentAppPreLaunch!"=="False" (
        call :LOG VERIFIED: Get-MMAgent reports ApplicationPreLaunch=False. Legacy EnableSuperfetch=!CurrentSuperfetch! is informational.
    ) else if /I "!CurrentAppPreLaunch!"=="True" (
        call :LOG ERROR: Application PreLaunch remains enabled after the supported MMAgent operation.
        set "PrefetchVerifyRC=1"
    ) else (
        call :LOG WARNING: Application PreLaunch could not be verified through Get-MMAgent.
        if "!PrefetchVerifyRC!"=="0" set "PrefetchVerifyRC=2"
    )
) else (
    call :LOG NOTICE: No supported MMAgent mapping is assumed for the nonzero legacy Application PreLaunch target.
)

if defined CurrentAppLaunchPrefetch (
    call :LOG Effective ApplicationLaunchPrefetching=!CurrentAppLaunchPrefetch!.
) else (
    call :LOG NOTICE: Effective ApplicationLaunchPrefetching state was unavailable.
)
if defined CurrentAppPreLaunch (
    call :LOG Effective ApplicationPreLaunch=!CurrentAppPreLaunch!.
) else (
    call :LOG NOTICE: Effective ApplicationPreLaunch state was unavailable.
)

for %%R in (!PrefetchVerifyRC!) do endlocal & exit /b %%R

:WriteControlSetValue
setlocal DisableDelayedExpansion

set "ControlSetPath=HKLM\SYSTEM\%~1\%~2"
set "ControlSetDescription=%~7 for the %~6 role in HKLM\SYSTEM\%~1"

call :SetRegistryValue "%ControlSetPath%" "%~3" "%~4" "%~5" "%ControlSetDescription%"
set "WriteRC=%ERRORLEVEL%"

endlocal & exit /b %WriteRC%

:SetRequiredRegistryValue
call :SetRegistryValue %*
if errorlevel 1 (
    set "TBOK_SYSTEMTWEAKS_FAILED=1"
    exit /b 1
)
exit /b 0

:PendingCaptureJournalHasData
:: Returns 0 when a non-empty pending capture journal exists; otherwise 1.
setlocal EnableExtensions DisableDelayedExpansion
set "PJ_ROOT=%TBOK_STATE_ROOT%"
if not defined PJ_ROOT set "PJ_ROOT=%ProgramData%\TBOK\Rollback\Baseline\OriginalState"
set "PJ_FILE=%PJ_ROOT%\pending-capture.journal"
if not exist "%PJ_FILE%" (endlocal&exit /b 1)
for %%F in ("%PJ_FILE%") do if %%~zF EQU 0 (endlocal&exit /b 1)
endlocal&exit /b 0

:DetectRemoteRequestComplete
if "%DRR_DESTINATION_FOUND%"=="0" (
    endlocal & (
        set "TBOK_REMOTE_HOST="
        set "TBOK_REMOTE_LIST_FILE="
        set "TBOK_REMOTE_OPERATION_ARGS="
        exit /b 0
    )
)
if "%DRR_OPERATION_FOUND%"=="0" (
    echo ERROR: Remote execution requires at least one operation switch.
    echo Single-computer example:
    echo %~nx0 /OPTIMIZE /REMOTE COMPUTER01
    echo Multiple-computer example:
    echo %~nx0 /OPTIMIZE /REMOTELIST computers.txt
    endlocal & exit /b 2
)
endlocal & (
    set "TBOK_REMOTE_HOST=%DRR_REMOTE_HOST%"
    set "TBOK_REMOTE_LIST_FILE=%DRR_REMOTE_LIST_FILE%"
    set "TBOK_REMOTE_OPERATION_ARGS=%DRR_OPERATION_ARGS%"
    exit /b 0
)

:: Queue a scheduled task for disabling.
:: Usage: call :DisableTask "\Task\Folder\" "TaskName"

:DisableTask
setlocal DisableDelayedExpansion
set "TaskPath=%~1"
set "TaskName=%~2"

if not defined TaskPath (
    endlocal
    call :LOG ERROR: DisableTask called without a task path.
    exit /b 2
)
if not defined TaskName (
    endlocal
    call :LOG ERROR: DisableTask called without a task name.
    exit /b 2
)
if not defined TBOK_TASK_PLAN (
    endlocal
    call :LOG ERROR: Scheduled-task plan file has not been initialized.
    exit /b 3
)
>>"%TBOK_TASK_PLAN%" echo(%TaskPath%^|%TaskName%
if errorlevel 1 (
    endlocal
    call :LOG ERROR: Failed to queue scheduled task "%~1%~2".
    exit /b 1
)
endlocal
exit /b 0

:DeleteRegistryValueIfPresent
setlocal DisableDelayedExpansion
set "RegistryPath=%~1"
set "RegistryView=/reg:64"
if /I "%RegistryPath:~0,4%"=="HKU\" set "RegistryView="
if /I "%RegistryPath:~0,11%"=="HKEY_USERS\" set "RegistryView="
set "CaptureView=Registry64"
if not defined RegistryView set "CaptureView=Native"
if "%~1"=="" (
    endlocal
    call :LOG ERROR: DeleteRegistryValueIfPresent was called without a registry path.
    exit /b 2
)
if "%~2"=="" (
    endlocal
    call :LOG ERROR: DeleteRegistryValueIfPresent was called without a value name.
    exit /b 2
)
"%SystemRoot%\System32\reg.exe" query "%~1" /v "%~2" %RegistryView% >nul 2>&1
if errorlevel 1 (
    if defined TBOK_PROFILE_SUMMARY_MODE (
        endlocal & set /a "TBOK_PROFILE_SKIPPED+=1" >nul 2>&1
    ) else (
        endlocal
    )
    exit /b 0
)
call :CaptureRegistryState "%~1" "%~2" "VALUE" "%CaptureView%"
if errorlevel 1 (endlocal&call :LOG ERROR: Original state capture failed for %~3.&exit /b 1)
if defined TBOK_PROFILE_CAPTURE_ONLY (endlocal&exit /b 0)
"%SystemRoot%\System32\reg.exe" delete "%~1" /v "%~2" /f %RegistryView% >nul 2>>"%LOGFILE%"
set "DeleteValueRC=%ERRORLEVEL%"
if not "%DeleteValueRC%"=="0" (
    for %%R in ("%DeleteValueRC%") do (
        if defined TBOK_PROFILE_SUMMARY_MODE (
            endlocal & set /a "TBOK_PROFILE_FAILED+=1" >nul 2>&1
            call :LOG ERROR: Failed to delete %~3. Exit code: %%~R.
        ) else (
            endlocal
            call :LOG ERROR: Failed to delete %~3. Exit code: %%~R.
        )
        exit /b 1
    )
)
if defined TBOK_PROFILE_SUMMARY_MODE (
    endlocal & set /a "TBOK_PROFILE_APPLIED+=1" >nul 2>&1
) else (
    endlocal
    call :LOG Deleted %~3.
)
exit /b 0

:DeleteRegistryKeyIfPresent
setlocal DisableDelayedExpansion
set "RegistryPath=%~1"
set "RegistryView=/reg:64"
if /I "%RegistryPath:~0,4%"=="HKU\" set "RegistryView="
if /I "%RegistryPath:~0,11%"=="HKEY_USERS\" set "RegistryView="
set "CaptureView=Registry64"
if not defined RegistryView set "CaptureView=Native"
if "%~1"=="" (
    endlocal
    call :LOG ERROR: DeleteRegistryKeyIfPresent was called without a registry path.
    exit /b 2
)
"%SystemRoot%\System32\reg.exe" query "%~1" %RegistryView% >nul 2>&1

if errorlevel 1 (
    if defined TBOK_PROFILE_SUMMARY_MODE (
        endlocal & set /a "TBOK_PROFILE_SKIPPED+=1" >nul 2>&1
    ) else (
        endlocal
    )
    exit /b 0
)
call :CaptureRegistryState "%~1" "" "KEY" "%CaptureView%"
if errorlevel 1 (endlocal&call :LOG ERROR: Original key capture failed for %~2.&exit /b 1)
if defined TBOK_PROFILE_CAPTURE_ONLY (endlocal&exit /b 0)
"%SystemRoot%\System32\reg.exe" delete "%~1" /f %RegistryView% >nul 2>>"%LOGFILE%"
set "DeleteKeyRC=%ERRORLEVEL%"
if not "%DeleteKeyRC%"=="0" (
    for %%R in ("%DeleteKeyRC%") do (
        if defined TBOK_PROFILE_SUMMARY_MODE (
            endlocal & set /a "TBOK_PROFILE_FAILED+=1" >nul 2>&1
            call :LOG ERROR: Failed to delete %~2. Exit code: %%~R.
        ) else (
            endlocal
            call :LOG ERROR: Failed to delete %~2. Exit code: %%~R.
        )
        exit /b 1
    )
)
if defined TBOK_PROFILE_SUMMARY_MODE (
    endlocal & set /a "TBOK_PROFILE_APPLIED+=1" >nul 2>&1
) else (
    endlocal
    call :LOG Deleted %~2.
)
exit /b 0

:AuditSectionHeader
setlocal DisableDelayedExpansion
>>"%LOGFILE%" echo(
>>"%LOGFILE%" echo([%DATE% %TIME%] ================================================================
>>"%LOGFILE%" echo([%DATE% %TIME%] %~1
>>"%LOGFILE%" echo([%DATE% %TIME%] ================================================================
endlocal
exit /b 0

:AuditControlSetTarget
:: Compares both resolved Current and Default physical control sets.
if not defined TBOK_CS_CURRENT (
    call :InitializeControlSetTargets
    if errorlevel 1 (
        call :AuditRecordUnknown "%~5 - Current control set" "The Current and Default control-set mappings could not be resolved."
        exit /b 1
    )
)
call :AuditRegistryTarget "VALUE" "HKLM\SYSTEM\!TBOK_CS_CURRENT!\%~1" "%~2" "%~3" "%~4" "%~5 - Current control set" "%~6"
if /I not "!TBOK_CS_DEFAULT!"=="!TBOK_CS_CURRENT!" call :AuditRegistryTarget "VALUE" "HKLM\SYSTEM\!TBOK_CS_DEFAULT!\%~1" "%~2" "%~3" "%~4" "%~5 - Default control set" "%~6"
exit /b 0

:AuditRegistryTarget
if not defined TBOK_REG_AUDIT_BATCH goto :AuditRegistryTargetSingle

setlocal DisableDelayedExpansion
>>"%TBOK_REG_AUDIT_PLAN%" echo(%~1	Registry64	%~2	%~3	%~4	%~5	%~6	%~7	Registry
endlocal
exit /b 0

:AuditRegistryTargetSingle
setlocal EnableExtensions DisableDelayedExpansion
set "ART_STATUS=UNKNOWN"
set "ART_CURRENT=-"
set "ART_TARGET=%~5 [%~4]"
set "ART_REASON=Registry target comparison did not return a result."
set "ART_PATH=%~2"
set "ART_NAME=%~3"
set "ART_MODE=%~1"
set "ART_EXPECTED_TYPE=%~4"
set "ART_EXPECTED_DATA=%~5"
for /f "usebackq tokens=1-4 delims=|" %%A in (`powershell.exe -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';function U64($q){if($q -is [int]){return [uint64][BitConverter]::ToUInt32([BitConverter]::GetBytes($q),0)};if($q -is [long]){return [BitConverter]::ToUInt64([BitConverter]::GetBytes($q),0)};return [uint64]$q};function Clean([object]$v){if($null-eq$v){return'-'};$x=[string]$v;$x=$x.Replace([char]124,'/').Replace([char]13,' ').Replace([char]10,' ');if($x.Length-eq0){return'<EMPTY>'};$x};function KindName($k){switch([string]$k){'String'{'REG_SZ'}'ExpandString'{'REG_EXPAND_SZ'}'DWord'{'REG_DWORD'}'QWord'{'REG_QWORD'}'MultiString'{'REG_MULTI_SZ'}'Binary'{'REG_BINARY'}default{[string]$k}}};function TargetNumber([string]$x){if($x-match'^0x[0-9a-f]+$'){return[Convert]::ToUInt64($x.Substring(2),16)};[Convert]::ToUInt64($x,10)};$status='UNKNOWN';$current='-';$target=Clean($env:ART_EXPECTED_DATA+' ['+$env:ART_EXPECTED_TYPE+']');$reason='-';try{$root,$sub=$env:ART_PATH.Split('\',2);$h=switch -Regex($root){'^HKLM|HKEY_LOCAL_MACHINE$'{[Microsoft.Win32.RegistryHive]::LocalMachine}'^HKCU|HKEY_CURRENT_USER$'{[Microsoft.Win32.RegistryHive]::CurrentUser}'^HKU|HKEY_USERS$'{[Microsoft.Win32.RegistryHive]::Users}default{throw('Unsupported hive '+$root)}};$base=[Microsoft.Win32.RegistryKey]::OpenBaseKey($h,[Microsoft.Win32.RegistryView]::Registry64);$key=$base.OpenSubKey($sub,$false);$vn=if($env:ART_MODE-eq'DEFAULTEMPTY'){''}else{$env:ART_NAME};$exists=($null-ne$key)-and($key.GetValueNames()-contains$vn);if($env:ART_MODE-eq'ABSENT'){if(-not$exists){$status='PASS';$current='Absent';$target='Absent'}else{$kind=$key.GetValueKind($vn);$value=$key.GetValue($vn,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames);$status='CHANGE';$current=Clean(([string]$value)+' ['+(KindName $kind)+']');$target='Absent'}}elseif(-not$exists){$status='CHANGE';$current='Not configured'}else{$kind=$key.GetValueKind($vn);$type=KindName $kind;$value=$key.GetValue($vn,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames);$data=if($kind-eq[Microsoft.Win32.RegistryValueKind]::Binary){[BitConverter]::ToString([byte[]]$value).Replace('-','')}elseif($kind-eq[Microsoft.Win32.RegistryValueKind]::MultiString){([string[]]$value)-join'\0'}else{[string]$value};$current=Clean($data+' ['+$type+']');if($type-ne$env:ART_EXPECTED_TYPE){$status='CHANGE'}elseif($env:ART_MODE-eq'DEFAULTEMPTY'){$status=if([string]::IsNullOrEmpty([string]$data)){'PASS'}else{'CHANGE'}}elseif($env:ART_EXPECTED_TYPE-in@('REG_DWORD','REG_QWORD')){try{$status=if((U64 $value)-eq(TargetNumber $env:ART_EXPECTED_DATA)){'PASS'}else{'CHANGE'}}catch{$status='CHANGE'}}else{$status=if(([string]$data).Equals([string]$env:ART_EXPECTED_DATA,[StringComparison]::OrdinalIgnoreCase)){'PASS'}else{'CHANGE'}}};if($key){$key.Dispose()};$base.Dispose()}catch{$status='UNKNOWN';$reason=Clean($_.Exception.Message)};Write-Output ($status+'|'+(Clean $current)+'|'+(Clean $target)+'|'+(Clean $reason))" 2^>nul`) do (
    set "ART_STATUS=%%A"
    set "ART_CURRENT=%%B"
    set "ART_TARGET=%%C"
    set "ART_REASON=%%D"
)
endlocal & set /a "TBOK_AUDIT_REGISTRY_CHECKS+=1" >nul 2>&1 & set "ART_STATUS=%ART_STATUS%" & set "ART_CURRENT=%ART_CURRENT%" & set "ART_TARGET=%ART_TARGET%" & set "ART_REASON=%ART_REASON%"
if /I "%ART_STATUS%"=="PASS" (
    call :AuditRecordPass "%~6 matches target."
    exit /b 0
)
if /I "%ART_STATUS%"=="UNKNOWN" (
    call :AuditRecordUnknown "%~6" "%ART_REASON%"
    exit /b 1
)
if /I "%~7"=="REVIEW" (
    call :AuditRecordReview "%~6" "Current: %ART_CURRENT%; local target: %ART_TARGET%. This machine-policy value may be externally enforced; review Group Policy or device management before rerunning Optimize."
    exit /b 0
)
set /a "TBOK_AUDIT_REGISTRY_CHANGES+=1" >nul 2>&1
call :AuditRecordChange "%~6" "%ART_CURRENT%" "%ART_TARGET%" "%~7" "Registry"
exit /b 0

:AuditRecordReview
:: Usage:
:: call :AuditRecordReview "Description" "Details"
set /a "TBOK_AUDIT_REVIEW+=1"
set "TBOK_AUDIT_REVIEW_!TBOK_AUDIT_REVIEW!=%~1 | %~2"
call :LOG [REVIEW] %~1
call :LOG          %~2
exit /b 0

:AuditRecordPass
:: Usage:
:: call :AuditRecordPass "Description"
set /a "TBOK_AUDIT_PASS+=1"
call :LOG [PASS] %~1
exit /b 0

:AuditRecordChange
:: Usage:
:: call :AuditRecordChange "Description" "Current" "Target" "OPTIMIZE|GAMING"
set /a "TBOK_AUDIT_CHANGE+=1"
set "AuditChangeAction=%~4"
set "AuditChangeCategory=%~5"
if not defined AuditChangeAction set "AuditChangeAction=OPTIMIZE"
if not defined AuditChangeCategory set "AuditChangeCategory=Configuration"
set /a "TBOK_AUDIT_CATEGORY_!AuditChangeCategory!+=1" >nul 2>&1
set "TBOK_AUDIT_CHANGE_NAME_!TBOK_AUDIT_CHANGE!=%~1"
if /I "!AuditChangeAction!"=="GAMING" (
    set "TBOK_AUDIT_GAMING_RECOMMENDED=1"
) else (
    set "AuditChangeAction=OPTIMIZE"
    set "TBOK_AUDIT_OPTIMIZE_RECOMMENDED=1"
)
set "TBOK_AUDIT_CHANGE_!TBOK_AUDIT_CHANGE!=%~1 | Current: %~2 | Target: %~3 | Recommendation: !AuditChangeAction!"

call :LOG [CHANGE] %~1
call :LOG          Current: %~2
call :LOG          Target : %~3
call :LOG          Recommendation: /!AuditChangeAction!

set "AuditChangeAction="
set "AuditChangeCategory="
exit /b 0

:AuditRecordUnknown
:: Usage:
:: call :AuditRecordUnknown "Description" "Details"
set /a "TBOK_AUDIT_UNKNOWN+=1"
set "TBOK_AUDIT_UNKNOWN_!TBOK_AUDIT_UNKNOWN!=%~1 | %~2"
call :LOG [UNKNOWN] %~1
call :LOG           %~2
exit /b 0

:EnsureRegistryKey
:: Creates or verifies a registry key.
setlocal DisableDelayedExpansion
set "RegistryPath=%~1"
set "RegistryView=/reg:64"
if /I "%RegistryPath:~0,4%"=="HKU\" set "RegistryView="
if /I "%RegistryPath:~0,11%"=="HKEY_USERS\" set "RegistryView="
set "CaptureView=Registry64"
if not defined RegistryView set "CaptureView=Native"
if "%~1"=="" (
    endlocal
    call :LOG ERROR: EnsureRegistryKey was called without a registry path.
    exit /b 2
)
"%SystemRoot%\System32\reg.exe" QUERY "%~1" %RegistryView% >nul 2>&1
if not errorlevel 1 (
    if defined TBOK_PROFILE_SUMMARY_MODE (endlocal&set /a "TBOK_PROFILE_SKIPPED+=1" >nul 2>&1&exit /b 0)
    endlocal&exit /b 0
)
call :CaptureRegistryState "%~1" "" "KEY" "%CaptureView%"
if errorlevel 1 (endlocal&call :LOG ERROR: Original key state capture failed for %~2.&exit /b 1)
if defined TBOK_PROFILE_CAPTURE_ONLY (endlocal&exit /b 0)
"%SystemRoot%\System32\reg.exe" ADD "%~1" /f %RegistryView% >nul 2>>"%LOGFILE%"
set "RegistryKeyRC=%ERRORLEVEL%"

if not "%RegistryKeyRC%"=="0" (
    for %%R in ("%RegistryKeyRC%") do (
        if defined TBOK_PROFILE_SUMMARY_MODE (
            endlocal & set /a "TBOK_PROFILE_FAILED+=1" >nul 2>&1
            call :LOG ERROR: Failed to create or verify %~2 at %~1. Exit code: %%~R.
        ) else (
            endlocal
            call :LOG ERROR: Failed to create or verify %~2 at %~1. Exit code: %%~R.
        )
        exit /b 1
    )
)
if defined TBOK_PROFILE_SUMMARY_MODE (
    endlocal & set /a "TBOK_PROFILE_APPLIED+=1" >nul 2>&1
) else (
    endlocal
)
exit /b 0

:SetRegistryValueQuiet
:: Perf3-Fix2: compatibility alias that falls through to :SetRegistryValue,
:: so each call costs one label search instead of two.
:SetRegistryValue
:: Queries and configures one named registry value.
:: Outside profile-summary mode: Logs MATCH, CREATE, CHANGE, or ERROR.
:: During profile-summary mode: Increments Applied, Skipped, or Failed counters.
setlocal EnableExtensions EnableDelayedExpansion

set "RegPath=%~1"
set "RegName=%~2"
set "RegType=%~3"
set "RegData=%~4"
set "RegDescription=%~5"
set "CurrentType="
set "CurrentData="
set "OriginalType="
set "OriginalData="
set "RegistryWriteRC="
set "RegistryView=/reg:64"
if /I "!RegPath:~0,4!"=="HKU\" set "RegistryView="
if /I "!RegPath:~0,11!"=="HKEY_USERS\" set "RegistryView="
set "CaptureView=Registry64"
if not defined RegistryView set "CaptureView=Native"

if not defined RegPath goto :SetRegistryValue_InvalidPath
if not defined RegName goto :SetRegistryValue_InvalidName
if not defined RegType goto :SetRegistryValue_InvalidType

if not defined RegDescription set "RegDescription=!RegName!"

REM Perf3-Fix2: split the line after the value name so names that contain
REM spaces (for example "Scheduling Category") parse correctly.
set "RegQueryLine="
for /f "skip=2 delims=" %%L in ('REG QUERY "!RegPath!" /v "!RegName!" !RegistryView! 2^>nul') do if not defined RegQueryLine set "RegQueryLine=%%L"
if not defined RegQueryLine goto :SetRegistryValue_Create
set "RegQueryRest=!RegQueryLine:*%RegName%    =!"
for /f "tokens=1,*" %%T in ("!RegQueryRest!") do (
    set "CurrentType=%%T"
    set "CurrentData=%%U"
)

if not defined CurrentType goto :SetRegistryValue_Create

if /I "!CurrentType!"=="!RegType!" (
    if /I "!RegType!"=="REG_DWORD" (
        REM Perf3-Fix2: compare in place; :DwordValuesMatch handles 0xffffffff edge cases.
        set "DwordParsed="
        set /a "DwordCur=!CurrentData!" >nul 2>&1 && set /a "DwordTgt=!RegData!" >nul 2>&1 && set "DwordParsed=1"
        if defined DwordParsed (
            if "!DwordCur!"=="!DwordTgt!" goto :SetRegistryValue_Match
        ) else (
            call :DwordValuesMatch "!CurrentData!" "!RegData!"
            if not errorlevel 1 goto :SetRegistryValue_Match
        )
    ) else if /I "!CurrentData!"=="!RegData!" goto :SetRegistryValue_Match
)

set "OriginalType=!CurrentType!"
set "OriginalData=!CurrentData!"
call :CaptureRegistryState "!RegPath!" "!RegName!" "VALUE" "!CaptureView!"
if errorlevel 1 goto :SetRegistryValue_Failed
if defined TBOK_PROFILE_CAPTURE_ONLY goto :SetRegistryValue_CaptureOnly
goto :SetRegistryValue_WriteChange


:SetRegistryValue_Create
call :CaptureRegistryState "!RegPath!" "!RegName!" "VALUE" "!CaptureView!"
if errorlevel 1 goto :SetRegistryValue_Failed
if defined TBOK_PROFILE_CAPTURE_ONLY goto :SetRegistryValue_CaptureOnly
"%SystemRoot%\System32\reg.exe" ADD "!RegPath!" /v "!RegName!" /t "!RegType!" /d "!RegData!" /f !RegistryView! >>"%LOGFILE%" 2>&1
set "RegistryWriteRC=!ERRORLEVEL!"

if not "!RegistryWriteRC!"=="0" goto :SetRegistryValue_Failed
goto :SetRegistryValue_Created


:SetRegistryValue_WriteChange
"%SystemRoot%\System32\reg.exe" ADD "!RegPath!" /v "!RegName!" /t "!RegType!" /d "!RegData!" /f !RegistryView! >>"%LOGFILE%" 2>&1
set "RegistryWriteRC=!ERRORLEVEL!"

if not "!RegistryWriteRC!"=="0" goto :SetRegistryValue_Failed
goto :SetRegistryValue_Changed


:SetRegistryValue_CaptureOnly
:: Capture-only pre-pass: the original state is journaled; no write occurs.
endlocal
exit /b 0


:SetRegistryValue_Match
if defined TBOK_PROFILE_SUMMARY_MODE goto :SetRegistryValue_SummarySkipped

>>"!LOGFILE!" echo([!DATE! !TIME!] MATCH: !RegDescription! already equals !RegData! [!RegType!]. No changes were made.
endlocal
exit /b 0


:SetRegistryValue_Created
if defined TBOK_PROFILE_SUMMARY_MODE goto :SetRegistryValue_SummaryApplied

>>"!LOGFILE!" echo([!DATE! !TIME!] CREATE: !RegDescription! was not present; created as !RegData! [!RegType!].
if not defined TBOK_LOG_CONSOLE_SUPPRESS echo(      Set: !RegDescription! = !RegData!
endlocal
exit /b 0


:SetRegistryValue_Changed
if defined TBOK_PROFILE_SUMMARY_MODE goto :SetRegistryValue_SummaryApplied

>>"!LOGFILE!" echo([!DATE! !TIME!] CHANGE: !RegDescription! original value: !OriginalData! [!OriginalType!]; changed to: !RegData! [!RegType!].
if not defined TBOK_LOG_CONSOLE_SUPPRESS echo(      Changed: !RegDescription! from !OriginalData! to !RegData!
endlocal
exit /b 0


:SetRegistryValue_Failed
if defined TBOK_PROFILE_SUMMARY_MODE goto :SetRegistryValue_SummaryFailed

call :LOG ERROR: Failed to configure !RegDescription! at !RegPath!\!RegName! [!RegType!]. Exit code: !RegistryWriteRC!.
endlocal
exit /b 1


:SetRegistryValue_SummarySkipped
endlocal
set /a "TBOK_PROFILE_SKIPPED+=1" >nul 2>&1
exit /b 0


:SetRegistryValue_SummaryApplied
endlocal
set /a "TBOK_PROFILE_APPLIED+=1" >nul 2>&1
exit /b 0


:SetRegistryValue_SummaryFailed
call :LOG ERROR: Failed to configure !RegDescription! at !RegPath!\!RegName! [!RegType!]. Exit code: !RegistryWriteRC!.
endlocal
set /a "TBOK_PROFILE_FAILED+=1" >nul 2>&1
exit /b 1


:SetRegistryValue_InvalidPath
call :LOG ERROR: SetRegistryValue was called without a registry path.
endlocal
exit /b 2


:SetRegistryValue_InvalidName
call :LOG ERROR: SetRegistryValue was called without a registry value name.
endlocal
exit /b 2


:SetRegistryValue_InvalidType
call :LOG ERROR: SetRegistryValue was called without a registry type.
endlocal
exit /b 2

:DwordValuesMatch
setlocal EnableExtensions EnableDelayedExpansion
set "TBOK_DWORD_A=%~1"
set "TBOK_DWORD_B=%~2"
if not defined TBOK_DWORD_A (
    endlocal
    exit /b 1
)
if not defined TBOK_DWORD_B (
    endlocal
    exit /b 1
)
:: Fast string match first.
if /I "!TBOK_DWORD_A!"=="!TBOK_DWORD_B!" (
    endlocal
    exit /b 0
)
:: REG QUERY normally returns DWORD values in hexadecimal.
:: Handle the full unsigned DWORD value explicitly because SET /A
:: performs signed 32-bit arithmetic.
if /I "!TBOK_DWORD_A!"=="0xffffffff" (
    if /I "!TBOK_DWORD_B!"=="0xffffffff" (
        endlocal
        exit /b 0
    )
    if "!TBOK_DWORD_B!"=="4294967295" (
        endlocal
        exit /b 0
    )
)
if /I "!TBOK_DWORD_B!"=="0xffffffff" (
    if "!TBOK_DWORD_A!"=="4294967295" (
        endlocal
        exit /b 0
    )
)
:: All TBOK DWORD policy values other than 0xffffffff are within
:: the normal signed 32-bit range, so SET /A can compare decimal
:: and hexadecimal representations without launching PowerShell.
set /a "TBOK_DWORD_A_NUM=!TBOK_DWORD_A!" >nul 2>&1
if errorlevel 1 (
    endlocal
    exit /b 1
)
set /a "TBOK_DWORD_B_NUM=!TBOK_DWORD_B!" >nul 2>&1
if errorlevel 1 (
    endlocal
    exit /b 1
)
if "!TBOK_DWORD_A_NUM!"=="!TBOK_DWORD_B_NUM!" (
    endlocal
    exit /b 0
)
endlocal
exit /b 1

:CaptureRegistryState
:: Usage: call :CaptureRegistryState "Path" "ValueName" "Kind" "Registry32|Registry64|Native"; Kind=VALUE, DEFAULT, or KEY
:: Perf3: VALUE and KEY originals are read natively with reg.exe immediately
:: before the caller's write and appended to a pending capture journal. The
:: journal is converted to manifest records in one PowerShell session by
:: :CommitPendingRegistryCaptures (first capture wins). No PowerShell launch
:: occurs per setting. DEFAULT-kind values use the retained direct capture.
if /I not "%~3"=="DEFAULT" goto :CaptureRegistryState_Native
call :CaptureRegistryStateDirect "%~1" "%~2" "%~3" "%~4"
exit /b

:CaptureRegistryState_Native
setlocal EnableExtensions DisableDelayedExpansion
set "CP_START=%TIME%"
set "CP_PATH=%~1"
set "CP_NAME=%~2"
set "CP_KIND=%~3"
set "CP_VIEW=%~4"
if not defined CP_VIEW set "CP_VIEW=Registry64"
if not defined CP_PATH (endlocal&call :LOG ERROR: CaptureRegistryState was called without a registry path.&exit /b 2)
if /I "%CP_KIND%"=="VALUE" if not defined CP_NAME (endlocal&call :LOG ERROR: CaptureRegistryState VALUE capture was called without a value name.&exit /b 2)
set "CP_SWITCH="
if /I "%CP_VIEW%"=="Registry64" set "CP_SWITCH=/reg:64"
if /I "%CP_VIEW%"=="Registry32" set "CP_SWITCH=/reg:32"
set "CP_ROOT=%TBOK_STATE_ROOT%"
if not defined CP_ROOT set "CP_ROOT=%ProgramData%\TBOK\Rollback\Baseline\OriginalState"
REM Perf3-Fix1: initialize the manifest only when it is missing (avoids one label search per setting).
if not exist "%CP_ROOT%\manifest.jsonl" call :InitializeSelectiveStateManifest
if not exist "%CP_ROOT%\manifest.jsonl" (endlocal&exit /b 1)
set "CP_JOURNAL=%CP_ROOT%\pending-capture.journal"
if not exist "%CP_JOURNAL%" call :StartPendingCaptureJournal "%CP_JOURNAL%"
if not exist "%CP_JOURNAL%" (endlocal&call :LOG CRITICAL: Pending capture journal could not be created. The change was not applied.&exit /b 1)
setlocal EnableDelayedExpansion
(>>"!CP_JOURNAL!" echo(#TBOKCAP2^|!TBOK_CAPTURE_OP!^|!CP_KIND!^|!CP_VIEW!^|!CP_PATH!^|!CP_NAME!) || (endlocal&endlocal&call :LOG CRITICAL: Pending capture journal write failed. The change was not applied.&exit /b 1)
REM Result codes: 0 = original exists; 1 = original is verifiably absent; X = original could not be read.
set "CP_RC=0"
if /I "!CP_KIND!"=="KEY" (
    "%SystemRoot%\System32\reg.exe" query "!CP_PATH!" !CP_SWITCH! >nul 2>&1
    if errorlevel 1 set "CP_RC=KEYMISSING"
) else (
    "%SystemRoot%\System32\reg.exe" query "!CP_PATH!" /v "!CP_NAME!" !CP_SWITCH! >>"!CP_JOURNAL!" 2>nul
    if errorlevel 1 (
        REM The value query failed. A readable key means the value is truly absent.
        "%SystemRoot%\System32\reg.exe" query "!CP_PATH!" !CP_SWITCH! >nul 2>&1
        if errorlevel 1 (set "CP_RC=KEYMISSING") else (set "CP_RC=1")
    )
)
if "!CP_RC!"=="KEYMISSING" (
    call :ClassifyMissingRegistryKey "!CP_PATH!" "!CP_SWITCH!"
    if errorlevel 2 (set "CP_RC=X") else (set "CP_RC=1")
)
(>>"!CP_JOURNAL!" echo(#TBOKEND^|!CP_RC!) || (endlocal&endlocal&call :LOG CRITICAL: Pending capture journal terminator write failed. The change was not applied.&exit /b 1)
if "!CP_RC!"=="X" (
    call :LOG ERROR: Original state of !CP_PATH! !CP_NAME! could not be read; it was not recorded as absent and the change was not applied.
    endlocal&endlocal&exit /b 1
)
endlocal&endlocal&exit /b 0

:CaptureRegistryStateDirect
:: Perf3: original direct PowerShell capture, retained for DEFAULT-kind values.
:: Usage: call :CaptureRegistryStateDirect "Path" "ValueName" "Kind" "Registry32|Registry64|Native"; Kind=VALUE, DEFAULT, or KEY
setlocal EnableExtensions DisableDelayedExpansion
call :InitializeSelectiveStateManifest
if errorlevel 1 (endlocal&exit /b 1)
set "TBOK_CAPTURE_PATH=%~1"
set "TBOK_CAPTURE_NAME=%~2"
set "TBOK_CAPTURE_KIND=%~3"
set "TBOK_CAPTURE_VIEW=%~4"
if not defined TBOK_CAPTURE_VIEW set "TBOK_CAPTURE_VIEW=Registry64"
set "TBOK_CAPTURE_MANIFEST=%TBOK_STATE_MANIFEST%"
set "TBOK_CAPTURE_INDEX=%TBOK_STATE_INDEX%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
 "$ErrorActionPreference='Stop';$path=$env:TBOK_CAPTURE_PATH;$name=$env:TBOK_CAPTURE_NAME;$kind=$env:TBOK_CAPTURE_KIND;" ^
 "$view=$env:TBOK_CAPTURE_VIEW;$identity=('Registry|'+$kind+'|'+$path+'|'+$name+'|'+$view).ToUpperInvariant();$sha=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($identity))).Replace('-','');" ^
 "$mutex=New-Object System.Threading.Mutex($false,'Global\TBOKSelectiveManifest');if(-not$mutex.WaitOne(30000)){throw 'Timed out waiting for the selective-manifest mutex.'};try{$seen=@{};if(Test-Path $env:TBOK_CAPTURE_INDEX){Get-Content $env:TBOK_CAPTURE_INDEX|%%{$seen[$_]=1}};if($seen.ContainsKey($sha)){exit 0};" ^
 "$exists=$false;$type=$null;$data=$null;$dataEncoding='Null';" ^
 "if($kind -eq 'KEY'){$exists=(Test-Path ('Registry::'+($path -replace '^HKLM','HKEY_LOCAL_MACHINE' -replace '^HKCU','HKEY_CURRENT_USER' -replace '^HKU','HKEY_USERS')))}else{$rootName,$subPath=$path.Split('\\',2);$hive=switch -Regex($rootName){'^HKLM|HKEY_LOCAL_MACHINE$'{[Microsoft.Win32.RegistryHive]::LocalMachine}'^HKCU|HKEY_CURRENT_USER$'{[Microsoft.Win32.RegistryHive]::CurrentUser}'^HKU|HKEY_USERS$'{[Microsoft.Win32.RegistryHive]::Users}default{throw 'Unsupported registry hive'}};$registryView=if($view-eq'Registry32'){[Microsoft.Win32.RegistryView]::Registry32}elseif($view-eq'Registry64'){[Microsoft.Win32.RegistryView]::Registry64}else{[Microsoft.Win32.RegistryView]::Default};$base=[Microsoft.Win32.RegistryKey]::OpenBaseKey($hive,$registryView);$key=$base.OpenSubKey($subPath,$false);if($key){$targetName=if($kind-eq'DEFAULT'){''}else{$name};if($key.GetValueNames()-contains$targetName){$exists=$true;$vk=$key.GetValueKind($targetName);$type=[string]$vk;$raw=$key.GetValue($targetName,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames);switch($vk){'Binary'{$data=[Convert]::ToBase64String([byte[]]$raw);$dataEncoding='Base64'}'MultiString'{$data=@([string[]]$raw);$dataEncoding='StringArray'}'DWord'{$data=[uint32]$raw;$dataEncoding='UInt32'}'QWord'{$data=[uint64]$raw;$dataEncoding='UInt64'}default{$data=[string]$raw;$dataEncoding='String'}}};$key.Dispose()};$base.Dispose()};" ^
 "$r=[ordered]@{Kind='Registry';Identity=$identity;RegistryKind=$kind;Path=$path;Name=$name;View=$view;Existed=$exists;Type=$type;Data=$data;DataEncoding=$dataEncoding;AppliedState=$null;Operation=$env:TBOK_CAPTURE_OP;Captured=(Get-Date).ToString('o')};$r|ConvertTo-Json -Compress|Add-Content -LiteralPath $env:TBOK_CAPTURE_MANIFEST -Encoding UTF8;Add-Content -LiteralPath $env:TBOK_CAPTURE_INDEX -Value $sha -Encoding ASCII}finally{$mutex.ReleaseMutex();$mutex.Dispose()}" >>"%LOGFILE%" 2>&1
set "CaptureRC=%ERRORLEVEL%"
endlocal
if not "%CaptureRC%"=="0" exit /b %CaptureRC%
if defined TBOK_DEFER_MANIFEST_INTEGRITY exit /b 0
call :UpdateManifestIntegrity
exit /b %ERRORLEVEL%

:StartPendingCaptureJournal
:: Creates the pending capture journal with the console code page so that the
:: commit step decodes reg.exe output with the same encoding it was written in.
setlocal EnableExtensions DisableDelayedExpansion
set "SJ_CP="
for /f "tokens=2 delims=:" %%C in ('"%SystemRoot%\System32\chcp.com"') do set "SJ_CP=%%C"
if defined SJ_CP set "SJ_CP=%SJ_CP: =%"
>"%~1" echo(#TBOKJOURNAL^|1^|%SJ_CP%
endlocal&exit /b 0

:ClassifyMissingRegistryKey
:: Usage: call :ClassifyMissingRegistryKey "KeyPath" "/reg:64|/reg:32|"
:: Walks up to the nearest readable ancestor and checks whether the next path
:: segment is listed as a subkey there.
:: Return codes: 0 = key is absent; 2 = key exists but is unreadable, or the state is indeterminate.
setlocal EnableExtensions DisableDelayedExpansion
set "MK_CHILD=%~1"
set "MK_SW=%~2"
:ClassifyMissingRegistryKey_Up
set "MK_PARENT="
set "MK_LEAF="
for %%A in ("X:\%MK_CHILD%") do set "MK_LEAF=%%~nxA"
for %%A in ("X:\%MK_CHILD%\..") do set "MK_PARENT=%%~fA"
if not defined MK_LEAF (endlocal&exit /b 2)
if not defined MK_PARENT (endlocal&exit /b 2)
set "MK_PARENT=%MK_PARENT:~3%"
if not defined MK_PARENT (endlocal&exit /b 2)
"%SystemRoot%\System32\reg.exe" query "%MK_PARENT%" %MK_SW% >nul 2>&1
if not errorlevel 1 goto :ClassifyMissingRegistryKey_Check
if "%MK_PARENT%"=="%MK_PARENT:\=%" (endlocal&exit /b 2)
set "MK_CHILD=%MK_PARENT%"
goto :ClassifyMissingRegistryKey_Up
:ClassifyMissingRegistryKey_Check
"%SystemRoot%\System32\reg.exe" query "%MK_PARENT%" %MK_SW% 2>nul | "%SystemRoot%\System32\findstr.exe" /B /I /L /C:"HKEY_" | "%SystemRoot%\System32\findstr.exe" /E /I /L /C:"\%MK_LEAF%" >nul
if errorlevel 1 (endlocal&exit /b 0)
endlocal&exit /b 2

::********************************END of USER REGISTRY SETTINGS TO APPLY********************************

:ShowAnalysisProgress
if defined TBOK_ANALYSIS_PROGRESS_SUPPRESS exit /b 0
setlocal DisableDelayedExpansion

set "ProgressPercent=%~1"
set "ProgressText=%~2"
set "ProgressBar="

if defined TBOK_NONINTERACTIVE (
    if defined LOGFILE >>"%LOGFILE%" echo([%DATE% %TIME%] ANALYSIS PROGRESS: %ProgressPercent%%% - %ProgressText%
    endlocal
    exit /b 0
)

if not defined ProgressPercent set "ProgressPercent=0"

if %ProgressPercent% GEQ 10 set "ProgressBar=#"
if %ProgressPercent% GEQ 20 set "ProgressBar=##"
if %ProgressPercent% GEQ 30 set "ProgressBar=###"
if %ProgressPercent% GEQ 40 set "ProgressBar=####"
if %ProgressPercent% GEQ 50 set "ProgressBar=#####"
if %ProgressPercent% GEQ 60 set "ProgressBar=######"
if %ProgressPercent% GEQ 70 set "ProgressBar=#######"
if %ProgressPercent% GEQ 80 set "ProgressBar=########"
if %ProgressPercent% GEQ 90 set "ProgressBar=#########"
if %ProgressPercent% GEQ 100 set "ProgressBar=##########"

set "ProgressBar=%ProgressBar%----------"
set "ProgressBar=%ProgressBar:~0,10%"

<nul set /p "=%ESC%[2K%ESC%[1G%CLR_STATUS%[%ProgressBar%] %ProgressPercent%%%  %ProgressText%%CLR_RESET%"

if %ProgressPercent% GEQ 100 echo(

endlocal
exit /b 0

:Status
setlocal DisableDelayedExpansion
set "StatusMessage=%~1"
echo(%CLR_STATUS%%StatusMessage%%CLR_RESET%
>>"%LOGFILE%" echo([%DATE% %TIME%] %StatusMessage%
endlocal
exit /b 0

:Log
:: Write detailed information to the logfile.
:: Normal informational entries remain logfile-only.
:: Warnings, errors, and critical failures may also appear in the console.

setlocal DisableDelayedExpansion

set "LogMessage=%*"
set "LogDate=%DATE%"
set "LogTime=%TIME%"

setlocal EnableDelayedExpansion

set "LogPrefix6=!LogMessage:~0,6!"
set "LogPrefix8=!LogMessage:~0,8!"
set "LogPrefix9=!LogMessage:~0,9!"
set "LogPrefix10=!LogMessage:~0,10!"

if defined TBOK_PROFILE_SUMMARY_MODE (
    if /I not "!LogPrefix6!"=="ERROR:" (
        if /I not "!LogPrefix8!"=="WARNING:" (
            if /I not "!LogPrefix9!"=="CRITICAL:" (
                endlocal
                endlocal
                exit /b 0
            )
        )
    )
)

>>"!LOGFILE!" echo([!LogDate! !LogTime!] !LogMessage!

if defined TBOK_ANALYSIS_PROGRESS_ACTIVE (
    endlocal
    endlocal
    exit /b 0
)

if defined TBOK_LOG_CONSOLE_SUPPRESS (
    endlocal
    endlocal
    exit /b 0
)

if defined TBOK_AUDIT_DETAIL_MODE (
    if /I not "!LogPrefix6!"=="ERROR:" (
        if /I not "!LogPrefix8!"=="WARNING:" (
            if /I not "!LogPrefix9!"=="CRITICAL:" (
                endlocal
                endlocal
                exit /b 0
            )
        )
    )
)

if /I "!LogPrefix10!"=="INFOGREEN:" (
    echo(%CLR_INFO%[SUCCESS] !LogMessage:~11!%CLR_RESET%
)

if /I "!LogPrefix6!"=="ERROR:" (
    echo(%CLR_RED%[X] !LogMessage:~7!%CLR_RESET%
)

if /I "!LogPrefix8!"=="WARNING:" (
    echo(%CLR_YELLOW%[WARNING] !LogMessage:~9!%CLR_RESET%
)

if /I "!LogPrefix9!"=="CRITICAL:" (
    echo(%CLR_RED%[X] !LogMessage:~10!%CLR_RESET%
)

endlocal
endlocal
exit /b 0

:BEGIN-SCRIPT-HELPERS
:: Helper families are grouped by how often they are called, so CMD finds the
:: most frequent CALL targets with a short search.
:: Private branch labels remain physically attached to their owning helper.
:: Main execution skips this library through GOTO :TBOK-MAIN.

:ApplyPreservedGamingPowerPreferences
:: Usage:
:: call :ApplyPreservedGamingPowerPreferences "TargetSchemeGUID"
set "TBOK_POWER_TARGET_GUID=%~1"
if not defined TBOK_POWER_TARGET_NAME set "TBOK_POWER_TARGET_NAME=Ultimate Performance"
set "TBOK_POWER_PRESERVE_FAILED=0"
if not defined TBOK_POWER_TARGET_GUID (
    call :LOG WARNING: No target power scheme was supplied for preference preservation.
    exit /b 1
)
call :ApplyPreservedPowerSetting "!TBOK_POWER_TARGET_GUID!" "SUB_VIDEO" "VIDEOIDLE" "!TBOK_POWER_VIDEOIDLE_AC!" "!TBOK_POWER_VIDEOIDLE_DC!" "Display timeout"
call :ApplyPreservedPowerSetting "!TBOK_POWER_TARGET_GUID!" "SUB_VIDEO" "VIDEOCONLOCK" "!TBOK_POWER_VIDEOCONLOCK_AC!" "!TBOK_POWER_VIDEOCONLOCK_DC!" "Console lock display timeout"
call :ApplyPreservedPowerSetting "!TBOK_POWER_TARGET_GUID!" "SUB_SLEEP" "STANDBYIDLE" "!TBOK_POWER_STANDBYIDLE_AC!" "!TBOK_POWER_STANDBYIDLE_DC!" "Sleep timeout"
call :ApplyPreservedPowerSetting "!TBOK_POWER_TARGET_GUID!" "SUB_BUTTONS" "LIDACTION" "!TBOK_POWER_LIDACTION_AC!" "!TBOK_POWER_LIDACTION_DC!" "Lid close action"
if "!TBOK_POWER_PRESERVE_FAILED!"=="1" (
    call :LOG WARNING: One or more existing power preferences could not be copied to !TBOK_POWER_TARGET_NAME!.
    set "TBOK_POWER_TARGET_NAME="
    exit /b 1
)
call :LOG Existing display, sleep, lock-screen, and lid-close preferences were copied to !TBOK_POWER_TARGET_NAME!.
set "TBOK_POWER_TARGET_NAME="
exit /b 0

:ApplyPreservedPowerSetting
:: Usage:
:: call :ApplyPreservedPowerSetting "Scheme" "Subgroup" "Setting" "AC" "DC" "Description"
setlocal EnableExtensions EnableDelayedExpansion
set "PowerScheme=%~1"
set "PowerSubgroup=%~2"
set "PowerSetting=%~3"
set "PowerAC=%~4"
set "PowerDC=%~5"
set "PowerDescription=%~6"
set "PowerSettingFailed=0"
if defined PowerAC (
    "%SystemRoot%\System32\powercfg.exe" /setacvalueindex "!PowerScheme!" "!PowerSubgroup!" "!PowerSetting!" "!PowerAC!" >>"%LOGFILE%" 2>&1
    if errorlevel 1 (
        set "PowerSettingFailed=1"
    )
)
if defined PowerDC (
    "%SystemRoot%\System32\powercfg.exe" /setdcvalueindex "!PowerScheme!" "!PowerSubgroup!" "!PowerSetting!" "!PowerDC!" >>"%LOGFILE%" 2>&1
    if errorlevel 1 (
        set "PowerSettingFailed=1"
    )
)
if "!PowerSettingFailed!"=="1" (
    endlocal
    set "TBOK_POWER_PRESERVE_FAILED=1"
    call :LOG WARNING: Could not preserve %~6.
    exit /b 1
)
endlocal
call :LOG Preserved %~6.
exit /b 0

:CaptureServicePlanState
call :Status "      Capturing original service settings for Undo..."
setlocal DisableDelayedExpansion
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$prefix='::TBOK-CAPTURE-SERVICE-PLAN-PS::';$payload=foreach($line in [IO.File]::ReadLines($env:TBOK_SCRIPT_PATH)){if($line.StartsWith($prefix,[StringComparison]::Ordinal)){$line.Substring($prefix.Length)}};if(-not$payload){throw ('Readable embedded PowerShell payload was not found: '+$prefix)};& ([ScriptBlock]::Create(($payload-join[Environment]::NewLine)))" >>"%LOGFILE%" 2>&1
set "CapturePlanRC=%ERRORLEVEL%"
endlocal&exit /b %CapturePlanRC%

:CaptureTaskPlanState
call :Status "      Capturing original scheduled-task settings for Undo..."
setlocal DisableDelayedExpansion
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$prefix='::TBOK-CAPTURE-TASK-PLAN-PS::';$payload=foreach($line in [IO.File]::ReadLines($env:TBOK_SCRIPT_PATH)){if($line.StartsWith($prefix,[StringComparison]::Ordinal)){$line.Substring($prefix.Length)}};if(-not$payload){throw ('Readable embedded PowerShell payload was not found: '+$prefix)};& ([ScriptBlock]::Create(($payload-join[Environment]::NewLine)))" >>"%LOGFILE%" 2>&1
set "CapturePlanRC=%ERRORLEVEL%"
endlocal&exit /b %CapturePlanRC%

::This section is used to queue service mode changes in order to run them in a single powershell session for all
::This performs the function much faster while not losing any logging or console output
:: Apply queued service startup changes in one PowerShell session.

:ApplyServiceStartupPlan
setlocal DisableDelayedExpansion

if not defined TBOK_SERVICE_PLAN (
    endlocal
    call :LOG ERROR: Service startup plan file has not been initialized.
    exit /b 3
)
if not exist "%TBOK_SERVICE_PLAN%" (
    endlocal
    call :LOG No service startup changes were queued.
    exit /b 0
)
for %%F in ("%TBOK_SERVICE_PLAN%") do set "TBOK_PLAN_SIZE=%%~zF"

if "%TBOK_PLAN_SIZE%"=="0" (
    del /q "%TBOK_SERVICE_PLAN%" >nul 2>&1
    endlocal
    call :LOG No service startup changes were queued.
    exit /b 0
)
call :CaptureServicePlanState
if errorlevel 1 (endlocal&call :LOG CRITICAL: Batched original service-state capture failed. Service plan was not applied.&exit /b 1)
call :Status "      Applying service startup changes..."
call :LOG Applying queued service startup changes in one PowerShell session...

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$planPath = $env:TBOK_SERVICE_PLAN;" ^
    "$requests = @(Get-Content -LiteralPath $planPath -ErrorAction Stop);" ^
	"    $allServiceInfo = @(Get-CimInstance -ClassName Win32_Service -ErrorAction Stop);" ^
	"    $serviceInfoByName = @{};" ^
	"    foreach ($item in $allServiceInfo) {" ^
	"        $serviceInfoByName[$item.Name.ToLowerInvariant()] = $item;" ^
	"    };" ^
    "$requestCount = 0;" ^
    "$matchedCount = 0;" ^
    "$changedCount = 0;" ^
    "$alreadyConfiguredCount = 0;" ^
    "$preservedDisabledCount = 0;" ^
    "$notInstalledCount = 0;" ^
    "$duplicateCount = 0;" ^
    "$failureCount = 0;" ^
    "$configured = @{};" ^
    "foreach ($line in $requests) {" ^
    "    if ($null -eq $line -or $line.Trim().Length -eq 0) { continue };" ^
    "    $parts = $line.Split('|', 2);" ^
    "    if ($parts.Count -ne 2) {" ^
    "        Write-Output ('FAILED: Invalid service-plan entry: ' + $line);" ^
    "        $failureCount++;" ^
    "        continue;" ^
    "    };" ^
    "    $pattern = $parts[0].Trim();" ^
    "    $requestedMode = $parts[1].Trim().ToLowerInvariant();" ^
    "    $requestCount++;" ^
    "    if ($requestedMode -notin @('auto','delayed-auto','demand','disabled')) {" ^
    "        Write-Output ('FAILED: Invalid startup mode ' + $requestedMode + ' for ' + $pattern);" ^
    "        $failureCount++;" ^
    "        continue;" ^
    "    };" ^
    "    $services = @(Get-Service -Name $pattern -ErrorAction SilentlyContinue);" ^
    "    if ($services.Count -eq 0) {" ^
    "        Write-Output ('NOT INSTALLED: ' + $pattern);" ^
    "        $notInstalledCount++;" ^
    "        continue;" ^
    "    };" ^
    "    foreach ($service in $services) {" ^
    "        $matchedCount++;" ^
    "        $key = $service.Name.ToLowerInvariant();" ^
    "        if ($configured.ContainsKey($key) -and $configured[$key] -eq $requestedMode) {" ^
    "            Write-Output ('DUPLICATE: ' + $service.DisplayName + ' [' + $service.Name + '] already requested as ' + $requestedMode);" ^
    "            $duplicateCount++;" ^
    "            continue;" ^
    "        };" ^
    "        if ($configured.ContainsKey($key)) {" ^
    "            Write-Output ('NOTICE: Re-evaluating ' + $service.Name + ' for requested mode ' + $requestedMode);" ^
    "        };" ^
    "        try {" ^
    "            $serviceInfo = $serviceInfoByName[$key];" ^
    "            if ($null -eq $serviceInfo) {" ^
    "                throw ('Win32_Service metadata was not found for ' + $service.Name);" ^
    "            };" ^
    "            $currentMode = switch ($serviceInfo.StartMode) {" ^
    "                'Auto' { 'auto' }" ^
    "                'Manual' { 'demand' }" ^
    "                'Disabled' { 'disabled' }" ^
    "                default { ([string]$serviceInfo.StartMode).ToLowerInvariant() }" ^
    "            };" ^
    "            if ($currentMode -eq 'auto') {" ^
    "                $serviceRegistryPath = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\' + $service.Name;" ^
    "                $delayedAutoStart = 0;" ^
    "                try {" ^
    "                    $delayedAutoStart = Get-ItemPropertyValue -LiteralPath $serviceRegistryPath -Name DelayedAutoStart -ErrorAction Stop;" ^
    "                } catch {" ^
    "                    $delayedAutoStart = 0;" ^
    "                };" ^
    "                if ($delayedAutoStart -eq 1) {" ^
    "                    $currentMode = 'delayed-auto';" ^
    "                };" ^
    "            };" ^
    "            if ($currentMode -eq 'disabled' -and $requestedMode -ne 'disabled' -and $service.Name -ine 'SysMain') {" ^
    "                Write-Output ('PRESERVED DISABLED: ' + $service.DisplayName + ' [' + $service.Name + '] remained disabled; TBOK found the service disabled and preserved that state');" ^
    "                $configured[$key] = 'disabled';" ^
    "                $preservedDisabledCount++;" ^
    "                continue;" ^
    "            };" ^
    "            if ($currentMode -eq $requestedMode) {" ^
    "                Write-Output ('ALREADY CONFIGURED: ' + $service.DisplayName + ' [' + $service.Name + '] is already ' + $requestedMode);" ^
    "                $configured[$key] = $requestedMode;" ^
    "                $alreadyConfiguredCount++;" ^
    "                continue;" ^
    "            };" ^
    "            Write-Output ('CHANGING: ' + $service.DisplayName + ' [' + $service.Name + '] from ' + $currentMode + ' to ' + $requestedMode);" ^
    "            $scOutput = @(& sc.exe config $service.Name start= $requestedMode 2>&1);" ^
    "            $scRC = $LASTEXITCODE;" ^
    "            $scOutput | ForEach-Object { Write-Output ('  ' + $_) };" ^
    "            if ($scRC -eq 0) {" ^
    "                Write-Output ('CHANGED: ' + $service.DisplayName + ' [' + $service.Name + '] from ' + $currentMode + ' to ' + $requestedMode);" ^
    "                $configured[$key] = $requestedMode;" ^
    "                $changedCount++;" ^
    "            } else {" ^
    "                Write-Output ('FAILED: ' + $service.DisplayName + ' [' + $service.Name + '] from ' + $currentMode + ' to ' + $requestedMode + '; Exit code: ' + $scRC);" ^
    "                $failureCount++;" ^
    "            };" ^
    "        } catch {" ^
    "            Write-Output ('FAILED: Could not evaluate or configure ' + $service.DisplayName + ' [' + $service.Name + ']: ' + $_.Exception.Message);" ^
    "            $failureCount++;" ^
    "        };" ^
    "    };" ^
    "};" ^
    "Write-Output '';" ^
    "Write-Output 'Service startup plan summary:';" ^
    "Write-Output ('  Requests: ' + $requestCount);" ^
    "Write-Output ('  Installed services matched: ' + $matchedCount);" ^
    "Write-Output ('  Changed: ' + $changedCount);" ^
    "Write-Output ('  Already configured: ' + $alreadyConfiguredCount);" ^
    "Write-Output ('  Preserved disabled: ' + $preservedDisabledCount);" ^
    "Write-Output ('  Not installed: ' + $notInstalledCount);" ^
    "Write-Output ('  Duplicate requests: ' + $duplicateCount);" ^
    "Write-Output ('  Failed: ' + $failureCount);" ^
    "if ($failureCount -gt 0) { exit 1 } else { exit 0 }" ^
    >>"%LOGFILE%" 2>&1

set "ServicePlanRC=%ERRORLEVEL%"

if exist "%TBOK_SERVICE_PLAN%" (
    del /q "%TBOK_SERVICE_PLAN%" >nul 2>&1
)
if not "%ServicePlanRC%"=="0" (
    endlocal
    call :LOG WARNING: One or more service startup changes failed.
    exit /b 1
)
endlocal
call :LOG All queued service startup changes completed successfully.
call :InvalidateSessionInventory
exit /b 0

:IsPostKB5132061ContextMenuBuild
:: Return 0 for Windows 11 servicing baselines that include/supersede KB5132061:
:: 24H2 build 26100.9974+, 25H2 build 26200.9974+, 26H2 build 26300.9974+.
:: Return 1 for older/other builds or when build data cannot be read.
setlocal EnableExtensions EnableDelayedExpansion
set "ContextMenuBuild="
set "ContextMenuUBR="
for /f "tokens=3" %%A in ('REG QUERY "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuildNumber 2^>nul ^| findstr /I /C:"CurrentBuildNumber"') do set "ContextMenuBuild=%%A"
for /f "tokens=3" %%A in ('REG QUERY "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v UBR 2^>nul ^| findstr /I /C:"UBR"') do set /a "ContextMenuUBR=%%A"
if not defined ContextMenuBuild (endlocal & exit /b 1)
if not defined ContextMenuUBR (endlocal & exit /b 1)
set "ContextMenuEligible=0"
set /a "ContextMenuBuildNumber=ContextMenuBuild"
if !ContextMenuBuildNumber! EQU 26100 if !ContextMenuUBR! GEQ 9974 set "ContextMenuEligible=1"
if !ContextMenuBuildNumber! EQU 26200 if !ContextMenuUBR! GEQ 9974 set "ContextMenuEligible=1"
if !ContextMenuBuildNumber! EQU 26300 if !ContextMenuUBR! GEQ 9974 set "ContextMenuEligible=1"
if !ContextMenuBuildNumber! GTR 26300 set "ContextMenuEligible=1"
if "!ContextMenuEligible!"=="1" (endlocal & set "TBOK_CONTEXT_MENU_ELIGIBLE=1" & exit /b 0)
endlocal & set "TBOK_CONTEXT_MENU_ELIGIBLE=0" & exit /b 1

:RestartExplorerAfterContextMenuChange
:: Restart Explorer once after current loaded-user processing so the classic
:: context-menu COM overrides take effect. Skip remote/noninteractive sessions.
if defined TBOK_REMOTE_EXECUTION (
    call :LOG NOTICE: Explorer restart skipped during remote execution; the context-menu change will apply at next sign-in or Explorer restart.
    exit /b 0
)
if defined TBOK_NONINTERACTIVE (
    call :LOG NOTICE: Explorer restart skipped during noninteractive execution; the context-menu change will apply at next sign-in or Explorer restart.
    exit /b 0
)
tasklist.exe /FI "IMAGENAME eq explorer.exe" 2>nul | findstr /I /C:"explorer.exe" >nul
if errorlevel 1 (
    call :LOG NOTICE: Explorer was not running; no restart was required.
    exit /b 0
)
call :LOG Restarting Explorer once to activate the context-menu change...
"%SystemRoot%\System32\taskkill.exe" /F /IM explorer.exe >>"%LOGFILE%" 2>&1
if errorlevel 1 (
    call :LOG WARNING: Explorer could not be terminated; the change will apply at the next Explorer restart or sign-in.
    exit /b 1
)
start "" "%SystemRoot%\explorer.exe"
if errorlevel 1 (
    call :LOG WARNING: Explorer did not restart automatically; start Explorer manually or sign out and back in.
    exit /b 1
)
call :LOG Explorer restarted successfully after the context-menu change.
exit /b 0

:RecordTBOKCreatedPowerScheme
setlocal DisableDelayedExpansion
set "CREATED_SCHEME=%~1"
set "EXT_STATE=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\extended-state.clixml"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "$s=Import-Clixml $env:EXT_STATE;if($s.PowerSchemes -notcontains $env:CREATED_SCHEME -and @($s.TBOKCreatedPowerSchemes) -notcontains $env:CREATED_SCHEME){$s.TBOKCreatedPowerSchemes=@($s.TBOKCreatedPowerSchemes)+$env:CREATED_SCHEME;$s|Export-Clixml $env:EXT_STATE -Depth 8 -Force}" >>"%LOGFILE%" 2>&1
set "RC=%ERRORLEVEL%"
endlocal
if not "%RC%"=="0" exit /b %RC%
if defined TBOK_DEFER_MANIFEST_INTEGRITY exit /b 0
REM Fix12: Gaming saves the baseline once in its finalize step.
if /I "%TBOK_CAPTURE_OP%"=="GAMING" exit /b 0
call :UpdateManifestIntegrity
exit /b %ERRORLEVEL%

:: Apply queued scheduled-task changes in one PowerShell session.

:ApplyTaskPlan
setlocal DisableDelayedExpansion

if not defined TBOK_TASK_PLAN (
    endlocal
    call :LOG ERROR: Scheduled-task plan file has not been initialized.
    exit /b 3
)
if not exist "%TBOK_TASK_PLAN%" (
    endlocal
    call :LOG No scheduled tasks were queued.
    exit /b 0
)
for %%F in ("%TBOK_TASK_PLAN%") do set "TBOK_TASK_PLAN_SIZE=%%~zF"

if "%TBOK_TASK_PLAN_SIZE%"=="0" (
    del /q "%TBOK_TASK_PLAN%" >nul 2>&1
    endlocal
    call :LOG No scheduled tasks were queued.
    exit /b 0
)
call :CaptureTaskPlanState
if errorlevel 1 (endlocal&call :LOG CRITICAL: Batched original task-state capture failed. Task plan was not applied.&exit /b 1)
call :Status "      Applying scheduled-task changes..."

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$failureCount = 0;$requestCount = 0;$disabledCount = 0;$alreadyDisabledCount = 0;$notInstalledCount = 0;$duplicateCount = 0;$seen = @{};" ^
    "$lines = @(Get-Content -LiteralPath $env:TBOK_TASK_PLAN -ErrorAction Stop);" ^
    "$installedTasks = @(Get-ScheduledTask -ErrorAction Stop);" ^
    "foreach ($line in $lines) {" ^
    "    if ($null -eq $line -or $line.Trim().Length -eq 0) { continue };" ^
    "    $requestCount++;$parts = $line.Split('|', 2);" ^
    "    if ($parts.Count -ne 2) {" ^
    "        Write-Output ('ERROR: Invalid task plan entry: ' + $line);" ^
    "        $failureCount++;" ^
    "        continue;" ^
    "    };" ^
    "    $path = $parts[0].Trim();" ^
    "    $name = $parts[1].Trim();" ^
    "    $key=($path+$name).ToLowerInvariant();if($seen.ContainsKey($key)){Write-Output ('DUPLICATE: '+$path+$name);$duplicateCount++;continue};$seen[$key]=$true;" ^
    "    $tasks = @($installedTasks | Where-Object { $_.TaskPath -eq $path -and $_.TaskName -eq $name });" ^
    "    if ($tasks.Count -eq 0) {" ^
    "        Write-Output ('NOT INSTALLED: ' + $path + $name);$notInstalledCount++;" ^
    "        continue;" ^
    "    };" ^
    "    foreach ($task in $tasks) {" ^
    "        try {" ^
    "            if ($task.State -eq 'Disabled') {" ^
    "                Write-Output ('ALREADY DISABLED: ' + $task.TaskPath + $task.TaskName);$alreadyDisabledCount++;" ^
    "            } else {" ^
    "                $task | Disable-ScheduledTask -ErrorAction Stop | Out-Null;" ^
    "                Write-Output ('DISABLED: ' + $task.TaskPath + $task.TaskName);$disabledCount++;" ^
    "            };" ^
    "        } catch {" ^
    "            Write-Output ('ERROR: Failed to disable ' + $task.TaskPath + $task.TaskName + ': ' + $_.Exception.Message);" ^
    "            $failureCount++;" ^
    "        };" ^
    "    };" ^
    "};" ^
    "Write-Output '';Write-Output 'Scheduled-task plan summary:';Write-Output ('  Requests: '+$requestCount);Write-Output ('  Disabled: '+$disabledCount);Write-Output ('  Already disabled: '+$alreadyDisabledCount);Write-Output ('  Not installed: '+$notInstalledCount);Write-Output ('  Duplicate requests: '+$duplicateCount);Write-Output ('  Failed: '+$failureCount);" ^
    "if ($failureCount -gt 0) { exit 1 } else { exit 0 }" >>"%LOGFILE%" 2>&1

set "TaskPlanRC=%ERRORLEVEL%"

if exist "%TBOK_TASK_PLAN%" (
    del /q "%TBOK_TASK_PLAN%" >nul 2>&1
)
endlocal & exit /b %TaskPlanRC%



:AssessAndRepairNetworkPerformance
:: Measured network remediation.
::
:: This helper:
::   1. Audits TCP receive-window autotuning.
::   2. Audits RSS across connected physical adapters.
::   3. Restores TCP autotuning to Normal only when it is Disabled,
::      HighlyRestricted, or Restricted.
::   4. Enables RSS only on connected physical adapters for which
::      Get-NetAdapterRss returns an RSS configuration.
::   5. Does not modify NIC advanced offload properties.
::   6. Sets NetworkThrottlingIndex to 0xffffffff. While a multimedia app is
::      playing, MMCSS otherwise caps non-multimedia network packet processing
::      at about 10 per millisecond. Removing the cap raises transfer throughput
::      on fast connections; it does not lower latency or ping.
::   7. Sets IRPStackSize to 30. Affects this PC only when it shares files or
::      printers over SMB.
::
:: Return codes:
:: 0 = Audit completed and all required corrections succeeded.
:: 1 = One or more required corrections failed.

setlocal DisableDelayedExpansion

set "TBOK_NETWORK_REPORT=%TEMP%\TBOK-Network-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"

call :LOG Auditing TCP and physical network-adapter performance configuration...

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference = 'Stop';" ^
    "$failure = $false;" ^
    "$changeCount = 0;" ^
    "try {" ^
    "    $tcpSettings = @(Get-NetTCPSetting -ErrorAction Stop);" ^
    "    $internet = @($tcpSettings | Where-Object { $_.SettingName -eq 'Internet' } | Select-Object -First 1);" ^
    "    if ($internet.Count -eq 0) {" ^
    "        throw 'The Internet TCP settings profile was not returned.';" ^
    "    };" ^
    "    $currentAutoTuning = [string]$internet[0].AutoTuningLevelLocal;" ^
    "    Write-Output ('TCP Internet profile AutoTuningLevelLocal=' + $currentAutoTuning);" ^
    "    if ($currentAutoTuning -in @('Disabled','HighlyRestricted','Restricted')) {" ^
    "        Write-Output ('CHANGING: TCP receive-window autotuning from ' + $currentAutoTuning + ' to Normal.');" ^
    "        Set-NetTCPSetting -SettingName Internet -AutoTuningLevelLocal Normal -ErrorAction Stop;" ^
    "        $changeCount++;" ^
    "    } elseif ($currentAutoTuning -eq 'Normal') {" ^
    "        Write-Output 'MATCH: TCP receive-window autotuning is already Normal.';" ^
    "    } else {" ^
    "        Write-Output ('NOTICE: TCP receive-window autotuning is ' + $currentAutoTuning + '; it was left unchanged.');" ^
    "    };" ^
    "} catch {" ^
    "    Write-Output ('ERROR: TCP settings audit or correction failed: ' + $_.Exception.Message);" ^
    "    $failure = $true;" ^
    "};" ^
    "try {" ^
    "    $adapters = @(" ^
    "        Get-NetAdapter -Physical -ErrorAction Stop |" ^
    "            Where-Object { $_.Status -eq 'Up' }" ^
    "    );" ^
    "    if ($adapters.Count -eq 0) {" ^
    "        Write-Output 'NOTICE: No connected physical network adapters were found.';" ^
    "    };" ^
    "    foreach ($adapter in $adapters) {" ^
    "        Write-Output ('Adapter=' + $adapter.Name + '; InterfaceDescription=' + $adapter.InterfaceDescription + '; LinkSpeed=' + $adapter.LinkSpeed);" ^
    "        $rss = $null;" ^
    "        try {" ^
    "            $rss = Get-NetAdapterRss -Name $adapter.Name -ErrorAction Stop;" ^
    "        } catch {" ^
    "            Write-Output ('NOTICE: RSS configuration is unavailable for ' + $adapter.Name + ': ' + $_.Exception.Message);" ^
    "            continue;" ^
    "        };" ^
    "        Write-Output ('RSS ' + $adapter.Name + ': Enabled=' + $rss.Enabled + '; NumberOfReceiveQueues=' + $rss.NumberOfReceiveQueues + '; Profile=' + $rss.Profile);" ^
    "        if (-not $rss.Enabled) {" ^
    "            try {" ^
    "                Write-Output ('CHANGING: Enabling RSS on ' + $adapter.Name + '.');" ^
    "                Set-NetAdapterRss -Name $adapter.Name -Enabled $true -NoRestart -ErrorAction Stop;" ^
    "                $changeCount++;" ^
    "            } catch {" ^
    "                Write-Output ('ERROR: RSS could not be enabled on ' + $adapter.Name + ': ' + $_.Exception.Message);" ^
    "                $failure = $true;" ^
    "            };" ^
    "        } else {" ^
    "            Write-Output ('MATCH: RSS is already enabled on ' + $adapter.Name + '.');" ^
    "        };" ^
    "    };" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Physical adapter audit failed: ' + $_.Exception.Message);" ^
    "    $failure = $true;" ^
    "};" ^
    "Write-Output ('Network remediation changes applied=' + $changeCount);" ^
    "if ($failure) { exit 1 } else { exit 0 }" >"%TBOK_NETWORK_REPORT%" 2>&1

set "NetworkAuditRC=%ERRORLEVEL%"

if exist "%TBOK_NETWORK_REPORT%" (
    type "%TBOK_NETWORK_REPORT%" >>"%LOGFILE%"
    del /q "%TBOK_NETWORK_REPORT%" >nul 2>&1
)

REM Perf3-Fix5: measured network registry targets. Each value is read first;
REM matching values are logged as MATCH and left untouched, and original values
REM are captured for Undo before any write.
call :LOG Removing the MMCSS network packet cap during media playback - NetworkThrottlingIndex target 0xffffffff - raises throughput, not ping
call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex" "REG_DWORD" "0xffffffff" "NetworkThrottlingIndex"
if errorlevel 1 set "NetworkAuditRC=1"
call :LOG Auditing server IRP stack size - IRPStackSize target 30 - MS default is 15 - do not set above 32 for stability
call :SetAllControlSetValues "Services\LanmanServer\Parameters" "IRPStackSize" "REG_DWORD" "30" "IRPStackSize"
if errorlevel 1 set "NetworkAuditRC=1"

if not "%NetworkAuditRC%"=="0" (
    endlocal
    call :LOG WARNING: The measured network audit completed with one or more failures.
    exit /b 1
)

endlocal
call :LOG Measured network audit and remediation completed successfully.
exit /b 0

:ExecuteBatchedRegistryAudit
setlocal EnableExtensions DisableDelayedExpansion
if not exist "%TBOK_REG_AUDIT_PLAN%" (endlocal&exit /b 2)
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$prefix='::TBOK-REGISTRY-AUDIT-PS::';$payload=foreach($line in [IO.File]::ReadLines($env:TBOK_SCRIPT_PATH)){if($line.StartsWith($prefix,[StringComparison]::Ordinal)){$line.Substring($prefix.Length)}};if(-not$payload){throw'Embedded TBOK-REGISTRY-AUDIT-PS payload was not found.'};& ([ScriptBlock]::Create(($payload-join[Environment]::NewLine)));exit 0"
set "BatchRC=%ERRORLEVEL%"
endlocal & set "RegistryBatchRC=%BatchRC%"
if not "%RegistryBatchRC%"=="0" exit /b %RegistryBatchRC%
if not exist "%TBOK_REG_AUDIT_RESULTS%" exit /b 3
for /f "usebackq tokens=1-7 delims=|" %%A in ("%TBOK_REG_AUDIT_RESULTS%") do (
    set /a "TBOK_AUDIT_REGISTRY_CHECKS+=1" >nul 2>&1
    if /I "%%A"=="PASS" call :AuditRecordPass "%%B matches target."
    if /I "%%A"=="CHANGE" (
        if /I "%%E"=="REVIEW" (
            call :AuditRecordReview "%%B" "Current: %%C; local target: %%D. This machine-policy value may be externally enforced; review Group Policy or device management before rerunning Optimize."
        ) else (
            set /a "TBOK_AUDIT_REGISTRY_CHANGES+=1" >nul 2>&1
            call :AuditRecordChange "%%B" "%%C" "%%D" "%%E" "%%F"
        )
    )
    if /I "%%A"=="UNKNOWN" call :AuditRecordUnknown "%%B" "%%G"
)
exit /b 0

:BuildAppxInventoriesParallel
:: Build installed and provisioned AppX inventories concurrently in one PowerShell process.
:: A two-runspace pool avoids serial package-provider startup while keeping AppX mutation serialized.
setlocal EnableExtensions DisableDelayedExpansion
set "AppxInventoryFile=%TEMP%\TBOK-AppxInventory-%COMPUTERNAME%.txt"
set "AppxUserInventoryFile=%TEMP%\TBOK-AppxUserInventory-%COMPUTERNAME%.txt"
set "ProvisionedInventoryFile=%TEMP%\TBOK-ProvisionedAppxInventory-%COMPUTERNAME%.txt"
set "AppxParallelStatus=%TEMP%\TBOK-AppxParallel-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
for %%F in ("%AppxInventoryFile%" "%AppxUserInventoryFile%" "%ProvisionedInventoryFile%" "%AppxParallelStatus%") do if exist "%%~fF" del /q "%%~fF" >nul 2>&1
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';$pool=[RunspaceFactory]::CreateRunspacePool(1,2);$pool.Open();" ^
    "$installed=[PowerShell]::Create();$installed.RunspacePool=$pool;[void]$installed.AddScript({param($all,$users)$ErrorActionPreference='Stop';try{Get-AppxPackage -AllUsers -ErrorAction Stop|ForEach-Object{$_.Name+'|'+$_.PackageFullName}|Set-Content -LiteralPath $all -Encoding UTF8;'INSTALLED_MODE=ALLUSERS'}catch{$profileKey='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList';$failed=$false;Get-ChildItem -LiteralPath $profileKey -ErrorAction Stop|Where-Object{$_.PSChildName-match'^S-1-(5-21|12-1)-'}|ForEach-Object{$sid=$_.PSChildName;try{Get-AppxPackage -User $sid -ErrorAction Stop|ForEach-Object{$sid+'|'+$_.Name+'|'+$_.PackageFullName}}catch{$failed=$true}}|Set-Content -LiteralPath $users -Encoding UTF8;if($failed){throw'One or more per-user AppX inventories failed'};'INSTALLED_MODE=PERUSER'}}).AddArgument($env:AppxInventoryFile).AddArgument($env:AppxUserInventoryFile);" ^
    "$provisioned=[PowerShell]::Create();$provisioned.RunspacePool=$pool;[void]$provisioned.AddScript({param($path)$ErrorActionPreference='Stop';Get-AppxProvisionedPackage -Online -ErrorAction Stop|ForEach-Object{$_.DisplayName+'|'+$_.PackageName}|Set-Content -LiteralPath $path -Encoding UTF8;'PROVISIONED_OK=1'}).AddArgument($env:ProvisionedInventoryFile);" ^
    "$ih=$installed.BeginInvoke();$ph=$provisioned.BeginInvoke();$failed=$false;try{$io=@($installed.EndInvoke($ih));$io|Set-Content -LiteralPath $env:AppxParallelStatus -Encoding ASCII}catch{Add-Content -LiteralPath $env:AppxParallelStatus -Value ('INSTALLED_ERROR='+$_.Exception.Message) -Encoding UTF8;$failed=$true};try{$po=@($provisioned.EndInvoke($ph));$po|Add-Content -LiteralPath $env:AppxParallelStatus -Encoding ASCII}catch{Add-Content -LiteralPath $env:AppxParallelStatus -Value ('PROVISIONED_ERROR='+$_.Exception.Message) -Encoding UTF8;$failed=$true};$installed.Dispose();$provisioned.Dispose();$pool.Close();$pool.Dispose();if($failed){exit 1}else{exit 0}" >>"%LOGFILE%" 2>&1
set "ParallelRC=%ERRORLEVEL%"
set "InstalledMode="
set "ProvisionedOK=0"
if exist "%AppxParallelStatus%" for /f "usebackq tokens=1,* delims==" %%A in ("%AppxParallelStatus%") do (
    if /I "%%A"=="INSTALLED_MODE" set "InstalledMode=%%B"
    if /I "%%A"=="PROVISIONED_OK" set "ProvisionedOK=%%B"
    if /I "%%A"=="INSTALLED_ERROR" >>"%LOGFILE%" echo([%DATE% %TIME%] WARNING: Installed AppX inventory: %%B
    if /I "%%A"=="PROVISIONED_ERROR" >>"%LOGFILE%" echo([%DATE% %TIME%] WARNING: Provisioned AppX inventory: %%B
)
if exist "%AppxParallelStatus%" del /q "%AppxParallelStatus%" >nul 2>&1
if /I "%InstalledMode%"=="ALLUSERS" (
    set "FinalInstalled=%AppxInventoryFile%"
    set "FinalUser="
    set "AllUsersUnavailable="
) else if /I "%InstalledMode%"=="PERUSER" (
    set "FinalInstalled="
    set "FinalUser=%AppxUserInventoryFile%"
    set "AllUsersUnavailable=1"
) else (
    set "FinalInstalled="
    set "FinalUser="
    set "AllUsersUnavailable=1"
)
if "%ProvisionedOK%"=="1" (set "FinalProvisioned=%ProvisionedInventoryFile%") else (set "FinalProvisioned=")
endlocal & (
    set "TBOK_APPX_INVENTORY=%FinalInstalled%"
    set "TBOK_APPX_USER_INVENTORY=%FinalUser%"
    set "TBOK_APPX_ALLUSERS_UNAVAILABLE=%AllUsersUnavailable%"
    set "TBOK_PROVISIONED_APPX_INVENTORY=%FinalProvisioned%"
    exit /b %ParallelRC%
)
:BuildAppxInventory
call :BuildAppxInventoriesParallel
if defined TBOK_APPX_INVENTORY exit /b 0
if defined TBOK_APPX_USER_INVENTORY exit /b 0
exit /b 1
:BuildProvisionedAppxInventory
if defined TBOK_PROVISIONED_APPX_INVENTORY exit /b 0
call :BuildAppxInventoriesParallel
if defined TBOK_PROVISIONED_APPX_INVENTORY exit /b 0
exit /b 1
:BuildRemoteController
:: Validate that the embedded PowerShell remote controller exists in this batch
:: file. The controller is executed directly from memory by :RunRemoteController;
:: no external temporary .ps1 or intermediate payload file is created.
set "TBOK_REMOTE_CONTROLLER_READY=0"
set "TBOK_REMOTE_FIND_RC=1"

if not exist "%TBOK_SCRIPT_PATH%" (
    echo ERROR: The running script file could not be found.
    echo Script path: %TBOK_SCRIPT_PATH%
    exit /b 1
)
for %%# in ("%TBOK_SCRIPT_PATH%") do if %%~z# LSS 1 (
    echo ERROR: The running script file is empty.
    echo Script path: %TBOK_SCRIPT_PATH%
    exit /b 1
)
set "TBOK_REMOTE_CONTROLLER_READY=1"
exit /b 0

:InvalidateSessionInventory
if defined TBOK_SESSION_INVENTORY if exist "%TBOK_SESSION_INVENTORY%" del /q "%TBOK_SESSION_INVENTORY%" >nul 2>&1
exit /b 0

:BuildCleanupProfileInventory
setlocal EnableExtensions DisableDelayedExpansion
set "OUT=%TEMP%\TBOK-CleanupProfiles-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ProgressPreference='SilentlyContinue';Get-ChildItem -LiteralPath ($env:SystemDrive+'\Users') -Directory -Force -ErrorAction SilentlyContinue|Where-Object{$_.Name-notin@('Public','Default','Default User','All Users')}|ForEach-Object{$_.FullName}" >"%OUT%" 2>>"%LOGFILE%"
if errorlevel 1 (if exist "%OUT%" del /q "%OUT%" >nul 2>&1&endlocal&exit /b 1)
endlocal&set "TBOK_CLEANUP_PROFILE_INVENTORY=%OUT%"&exit /b 0

:DiscoverPagefileState
setlocal DisableDelayedExpansion
set "PF=%TEMP%\TBOK-PagefileDiscovery-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$cs=Get-CimInstance Win32_ComputerSystem;$set=@(Get-CimInstance Win32_PageFileSetting -EA SilentlyContinue);$use=@(Get-CimInstance Win32_PageFileUsage -EA SilentlyContinue);'AUTO='+[int][bool]$cs.AutomaticManagedPagefile;'SET_COUNT='+$set.Count;'USE_COUNT='+$use.Count;$x=$null;if($set.Count){$x=$set|Where-Object Name -Like ($env:SystemDrive+'\*')|Select-Object -First 1;if(-not$x){$x=$set|Sort-Object Name|Select-Object -First 1};'NAME='+$x.Name;'INITIAL='+$x.InitialSize;'MAXIMUM='+$x.MaximumSize}elseif($use.Count-eq1){$u=$use|Select-Object -First 1;'NAME='+$u.Name;'INITIAL=0';'MAXIMUM='+$u.AllocatedBaseSize}else{'NAME='+$env:SystemDrive+'\pagefile.sys';'INITIAL=0';'MAXIMUM=0'};if($use.Count){'ACTIVE='+($use|Select -First 1).Name};$name=if($x){$x.Name}elseif($use.Count-eq1){($use|Select -First 1).Name}else{$env:SystemDrive+'\pagefile.sys'};$root=[IO.Path]::GetPathRoot($name).TrimEnd('\');$disk=Get-CimInstance Win32_LogicalDisk -Filter ('DeviceID='''+$root+'''') -EA Stop;'FREE_MB='+[math]::Floor([double]$disk.FreeSpace/1MB)" >"%PF%" 2>>"%LOGFILE%"
set "RC=%ERRORLEVEL%"
if "%RC%"=="0" for /f "usebackq tokens=1,* delims==" %%A in ("%PF%") do set "TBOK_PAGEFILE_%%A=%%B"
if exist "%PF%" del /q "%PF%" >nul 2>&1
endlocal & (
    set "TBOK_PAGEFILE_AUTO=%TBOK_PAGEFILE_AUTO%"
    set "TBOK_PAGEFILE_SET_COUNT=%TBOK_PAGEFILE_SET_COUNT%"
    set "TBOK_PAGEFILE_USE_COUNT=%TBOK_PAGEFILE_USE_COUNT%"
    set "TBOK_PAGEFILE_NAME=%TBOK_PAGEFILE_NAME%"
    set "TBOK_PAGEFILE_INITIAL=%TBOK_PAGEFILE_INITIAL%"
    set "TBOK_PAGEFILE_MAXIMUM=%TBOK_PAGEFILE_MAXIMUM%"
    set "TBOK_PAGEFILE_ACTIVE=%TBOK_PAGEFILE_ACTIVE%"
    set "TBOK_PAGEFILE_FREE_MB=%TBOK_PAGEFILE_FREE_MB%"
    exit /b %RC%
)

:CaptureGamingPowerPreferences
:: Capture user-facing power preferences from the currently active scheme
:: before Gaming activates Ultimate Performance on desktops or switches a
:: laptop to the Balanced plan.
::
:: Preserved:
::   Display idle timeout
::   Console-lock display timeout
::   Sleep idle timeout
::   Lid-close action
::
:: Both AC and DC values are retained when available.
set "TBOK_POWER_SOURCE_GUID="
set "TBOK_POWER_VIDEOIDLE_AC="
set "TBOK_POWER_VIDEOIDLE_DC="
set "TBOK_POWER_VIDEOCONLOCK_AC="
set "TBOK_POWER_VIDEOCONLOCK_DC="
set "TBOK_POWER_STANDBYIDLE_AC="
set "TBOK_POWER_STANDBYIDLE_DC="
set "TBOK_POWER_LIDACTION_AC="
set "TBOK_POWER_LIDACTION_DC="
for /f "tokens=4" %%G in ('powercfg.exe /getactivescheme 2^>nul') do (
    if not defined TBOK_POWER_SOURCE_GUID set "TBOK_POWER_SOURCE_GUID=%%G"
)
if not defined TBOK_POWER_SOURCE_GUID (
    call :LOG WARNING: The currently active power scheme could not be identified.
    call :LOG Gaming will not copy display, sleep, or lid-close preferences.
    exit /b 1
)
call :LOG Preserving user power preferences from active scheme !TBOK_POWER_SOURCE_GUID!...
call :CapturePowerSettingValues "!TBOK_POWER_SOURCE_GUID!" "SUB_VIDEO" "VIDEOIDLE" "TBOK_POWER_VIDEOIDLE"
call :CapturePowerSettingValues "!TBOK_POWER_SOURCE_GUID!" "SUB_VIDEO" "VIDEOCONLOCK" "TBOK_POWER_VIDEOCONLOCK"
call :CapturePowerSettingValues "!TBOK_POWER_SOURCE_GUID!" "SUB_SLEEP" "STANDBYIDLE" "TBOK_POWER_STANDBYIDLE"
call :CapturePowerSettingValues "!TBOK_POWER_SOURCE_GUID!" "SUB_BUTTONS" "LIDACTION" "TBOK_POWER_LIDACTION"
exit /b 0

:CaptureMemorySnapshot
setlocal DisableDelayedExpansion

set "TBOK_MEMORY_LABEL=%~1"
if not defined TBOK_MEMORY_LABEL (
    set "TBOK_MEMORY_LABEL=UNLABELED"
)
set "TBOK_MEMORY_FILE=%TEMP%\TBOK-Memory-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference = 'Stop';" ^
    "try {" ^
    "    $label = $env:TBOK_MEMORY_LABEL;" ^
    "    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop;" ^
    "    $memory = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Memory -ErrorAction Stop;" ^
    "    $physicalModules = @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop);" ^
    "    $totalInstalledBytes = [double]0;" ^
    "    foreach ($physicalModule in $physicalModules) {" ^
    "        $totalInstalledBytes += [double]$physicalModule.Capacity;" ^
    "    };" ^
    "    if ($totalInstalledBytes -le 0) {" ^
    "        throw 'Installed physical memory could not be determined.';" ^
    "    };" ^
    "    $totalVisibleBytes = [double]$os.TotalVisibleMemorySize * 1KB;" ^
    "    $availableBytes = [double]$memory.AvailableBytes;" ^
    "    $usedVisibleBytes = $totalVisibleBytes - $availableBytes;" ^
    "    $hardwareReservedBytes = $totalInstalledBytes - $totalVisibleBytes;" ^
    "    if ($hardwareReservedBytes -lt 0) {" ^
    "        $hardwareReservedBytes = 0;" ^
    "    };" ^
    "    $committedBytes = [double]$memory.CommittedBytes;" ^
    "    $commitLimitBytes = [double]$memory.CommitLimit;" ^
    "    $physicalUsedPercent = if ($totalVisibleBytes -gt 0) {" ^
    "        100 * $usedVisibleBytes / $totalVisibleBytes;" ^
    "    } else {" ^
    "        0;" ^
    "    };" ^
    "    $commitUsedPercent = if ($commitLimitBytes -gt 0) {" ^
    "        100 * $committedBytes / $commitLimitBytes;" ^
    "    } else {" ^
    "        0;" ^
    "    };" ^
    "    $currentProcessId = $PID;" ^
    "    $processes = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $currentProcessId });" ^
    "    $svchost = @($processes | Where-Object { $_.ProcessName -eq 'svchost' });" ^
    "    $svchostWorkingSet = ($svchost | Measure-Object -Property WorkingSet64 -Sum).Sum;" ^
    "    $svchostPrivate = ($svchost | Measure-Object -Property PrivateMemorySize64 -Sum).Sum;" ^
    "    if ($null -eq $svchostWorkingSet) {" ^
    "        $svchostWorkingSet = 0;" ^
    "    };" ^
    "    if ($null -eq $svchostPrivate) {" ^
    "        $svchostPrivate = 0;" ^
    "    };" ^
    "    $compressionProcesses = @(Get-Process -Name 'Memory Compression' -ErrorAction SilentlyContinue);" ^
    "    $compressionWorkingSet = ($compressionProcesses | Measure-Object -Property WorkingSet64 -Sum).Sum;" ^
    "    if ($null -eq $compressionWorkingSet) {" ^
    "        $compressionWorkingSet = 0;" ^
    "    };" ^
    "    Write-Output '================================================================';" ^
    "    Write-Output ('MEMORY SNAPSHOT: ' + $label);" ^
    "    Write-Output ('Captured: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'));" ^
    "    Write-Output '================================================================';" ^
    "    Write-Output ('Installed physical memory : {0:N2} GB' -f ($totalInstalledBytes / 1GB));" ^
    "    Write-Output ('Usable physical memory    : {0:N2} GB' -f ($totalVisibleBytes / 1GB));" ^
    "    Write-Output ('Physical memory in use    : {0:N2} GB {1:N1} percent' -f ($usedVisibleBytes / 1GB), $physicalUsedPercent);" ^
    "    Write-Output ('Available physical memory : {0:N2} GB' -f ($availableBytes / 1GB));" ^
    "    Write-Output ('Hardware reserved memory  : {0:N0} MB' -f ($hardwareReservedBytes / 1MB));" ^
    "    Write-Output ('Committed memory          : {0:N2} GB' -f ($committedBytes / 1GB));" ^
    "    Write-Output ('Commit limit              : {0:N2} GB' -f ($commitLimitBytes / 1GB));" ^
    "    Write-Output ('Commit utilization        : {0:N1} percent' -f $commitUsedPercent);" ^
    "    Write-Output ('System cache              : {0:N0} MB' -f ([double]$memory.CacheBytes / 1MB));" ^
    "    Write-Output ('Paged pool                : {0:N0} MB' -f ([double]$memory.PoolPagedBytes / 1MB));" ^
    "    Write-Output ('Nonpaged pool             : {0:N0} MB' -f ([double]$memory.PoolNonpagedBytes / 1MB));" ^
    "    Write-Output ('Memory compression        : {0:N0} MB' -f ([double]$compressionWorkingSet / 1MB));" ^
    "    Write-Output ('Running processes         : ' + $processes.Count);" ^
    "    Write-Output ('svchost process count     : ' + $svchost.Count);" ^
    "    Write-Output ('svchost working set       : {0:N0} MB' -f ([double]$svchostWorkingSet / 1MB));" ^
    "    Write-Output ('svchost private memory    : {0:N0} MB' -f ([double]$svchostPrivate / 1MB));" ^
    "    Write-Output '';" ^
    "    Write-Output 'Top processes by working set:';" ^
    "    $topProcesses = @($processes | Sort-Object -Property WorkingSet64 -Descending | Select-Object -First 10);" ^
    "    foreach ($process in $topProcesses) {" ^
    "        Write-Output ('  {0,-28} PID={1,-7} WorkingSet={2,7:N0} MB Private={3,7:N0} MB' -f $process.ProcessName, $process.Id, ($process.WorkingSet64 / 1MB), ($process.PrivateMemorySize64 / 1MB));" ^
    "    };" ^
    "    Write-Output '================================================================';" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Memory snapshot failed: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >"%TBOK_MEMORY_FILE%" 2>&1

set "TBOK_MEMORY_RC=%ERRORLEVEL%"

if exist "%TBOK_MEMORY_FILE%" (
    for /f "usebackq delims=" %%M in ("%TBOK_MEMORY_FILE%") do (
        call :LOG %%M
        for /f "tokens=1,* delims=:" %%P in ("%%M") do (
            if "%%P"=="Physical memory in use    " set "TBOK_MEM_USE=%%Q"
            if "%%P"=="Commit utilization        " set "TBOK_MEM_COMMIT=%%Q"
        )
    )
    del /q "%TBOK_MEMORY_FILE%" >nul 2>&1
)
if defined TBOK_MEM_USE if /I "%TBOK_MEMORY_LABEL:~0,6%"=="BEFORE" echo(%CLR_STATUS%      Memory in use:%TBOK_MEM_USE%; commit:%TBOK_MEM_COMMIT%%CLR_RESET%
if not "%TBOK_MEMORY_RC%"=="0" (
    for %%R in ("%TBOK_MEMORY_RC%") do (
        endlocal
        call :LOG WARNING: Memory snapshot "%~1" failed with exit code %%~R.
        exit /b 1
    )
)

endlocal
exit /b 0

:CapturePowerSettingValues
:: Usage:
:: call :CapturePowerSettingValues "SchemeGUID" "SubgroupAlias" "SettingAlias" "VariablePrefix"
setlocal EnableExtensions EnableDelayedExpansion
set "PowerScheme=%~1"
set "PowerSubgroup=%~2"
set "PowerSetting=%~3"
set "PowerVariable=%~4"
set "PowerAC="
set "PowerDC="
for /f "tokens=1,* delims=:" %%A in ('powercfg.exe /query "!PowerScheme!" "!PowerSubgroup!" "!PowerSetting!" 2^>nul ^| findstr /I /C:"Current AC Power Setting Index" /C:"Current DC Power Setting Index"') do (
    set "PowerLine=%%A"
    set "PowerValue=%%B"
    for /f "tokens=*" %%V in ("!PowerValue!") do set "PowerValue=%%V"
    echo(!PowerLine! | findstr /I /C:"Current AC Power Setting Index" >nul
    if not errorlevel 1 set "PowerAC=!PowerValue!"
    echo(!PowerLine! | findstr /I /C:"Current DC Power Setting Index" >nul
    if not errorlevel 1 set "PowerDC=!PowerValue!"
)
endlocal & (
    set "%~4_AC=%PowerAC%"
    set "%~4_DC=%PowerDC%"
)
exit /b 0

:CheckBitLockerBeforeLegacyBoot
set "TBOK_BITLOCKER_STATUS=Unknown"
set "TBOK_BITLOCKER_RESULT=%TEMP%\TBOK-BitLocker-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
set "TBOK_BITLOCKER_ERROR=%TEMP%\TBOK-BitLocker-Error-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
pushd "%SystemRoot%\System32" >nul 2>&1
set "TBOK_BITLOCKER_PUSHD_RC=!ERRORLEVEL!"
if not "!TBOK_BITLOCKER_PUSHD_RC!"=="0" (
    call :LOG ERROR: BitLocker query could not establish %SystemRoot%\System32 as its working directory. PUSHD exit code !TBOK_BITLOCKER_PUSHD_RC!.
) else (
    "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "try{(Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop).ProtectionStatus.ToString()}catch{[Console]::Error.WriteLine($_.Exception.Message);'Unknown'}" >"!TBOK_BITLOCKER_RESULT!" 2>"!TBOK_BITLOCKER_ERROR!"
    set "TBOK_BITLOCKER_QUERY_RC=!ERRORLEVEL!"
    popd >nul 2>&1
    if exist "!TBOK_BITLOCKER_ERROR!" for %%# in ("!TBOK_BITLOCKER_ERROR!") do if %%~z# GTR 0 (
        call :LOG WARNING: BitLocker query diagnostic output follows. Exit code !TBOK_BITLOCKER_QUERY_RC!.
        type "!TBOK_BITLOCKER_ERROR!" >>"%LOGFILE%"
    )
)
if exist "!TBOK_BITLOCKER_RESULT!" set /p "TBOK_BITLOCKER_STATUS="<"!TBOK_BITLOCKER_RESULT!"
if exist "!TBOK_BITLOCKER_RESULT!" del /q "!TBOK_BITLOCKER_RESULT!" >nul 2>&1
if exist "!TBOK_BITLOCKER_ERROR!" del /q "!TBOK_BITLOCKER_ERROR!" >nul 2>&1
set "TBOK_BITLOCKER_RESULT="
set "TBOK_BITLOCKER_ERROR="
set "TBOK_BITLOCKER_PUSHD_RC="
set "TBOK_BITLOCKER_QUERY_RC="
if /I "!TBOK_BITLOCKER_STATUS!"=="On" call :LOG WARNING: BitLocker protection is active on %SystemDrive%.
if /I "!TBOK_BITLOCKER_STATUS!"=="Unknown" call :LOG WARNING: BitLocker status could not be determined. Legacy boot policy will be left unchanged.
exit /b 0

:CheckPowerShellRequirements
setlocal DisableDelayedExpansion

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "$v=$PSVersionTable.PSVersion;" ^
    "if($v -lt [version]'5.1'){exit 11};" ^
    "$edition=$PSVersionTable.PSEdition;" ^
    "if($edition -and $edition -ne 'Desktop'){exit 12};" ^
    "$required=@('Get-CimInstance','Invoke-CimMethod','New-PSSession','Invoke-Command','Copy-Item','Start-Process','Get-Process','Wait-Process');" ^
    "foreach($name in $required){" ^
    "    if(-not(Get-Command $name -ErrorAction SilentlyContinue)){" ^
    "        exit 13" ^
    "    }" ^
    "};" ^
    "exit 0" >nul 2>&1

set "PowerShellRequirementRC=%ERRORLEVEL%"

if not "%PowerShellRequirementRC%"=="0" (
    endlocal
    exit /b %PowerShellRequirementRC%
)

endlocal
exit /b 0

:CleanupBranchCache
setlocal DisableDelayedExpansion

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $command=Get-Command -Name Clear-BCCache -ErrorAction SilentlyContinue;" ^
    "    if($null -eq $command){" ^
    "        Write-Output 'NOTICE: BranchCache cleanup command is unavailable.';" ^
    "        exit 0;" ^
    "    };" ^
    "    Clear-BCCache -Force -ErrorAction Stop;" ^
    "    Write-Output 'BranchCache content was cleared successfully.';" ^
    "    exit 0;" ^
    "} catch {" ^
    "    if($_.Exception.Message -match 'Invalid class|not found|not recognized'){Write-Output ('NOTICE: BranchCache cleanup is unsupported on this system: '+$_.Exception.Message);exit 0};" ^
    "    Write-Output ('ERROR: BranchCache cleanup failed: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

set "BranchCacheRC=%ERRORLEVEL%"

if not "%BranchCacheRC%"=="0" (
    endlocal
    call :LOG WARNING: BranchCache cleanup did not complete successfully.
    exit /b 1
)
endlocal
call :LOG BranchCache cleanup processing completed.
exit /b 0

:CleanupDeliveryOptimizationCache
:: Return codes:
:: 0 = Cache cleanup succeeded, or no supported cmdlet was available.
:: 1 = Supported cmdlet was present but cleanup failed.

setlocal DisableDelayedExpansion

call :LOG Evaluating Delivery Optimization cache cleanup support...

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference = 'Stop';" ^
    "try {" ^
    "    $command = Get-Command -Name Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue;" ^
    "    if ($null -eq $command) {" ^
    "        Write-Output 'NOTICE: Delete-DeliveryOptimizationCache is unavailable on this Windows installation.';" ^
    "        Write-Output 'NOTICE: Delivery Optimization internal cache directories were not modified.';" ^
    "        exit 0;" ^
    "    };" ^
    "    $beforeBytes = 0;" ^
    "    try {" ^
    "        $jobs = @(Get-DeliveryOptimizationStatus -ErrorAction Stop);" ^
    "        $measurement = $jobs | Measure-Object -Property FileSizeInCache -Sum;" ^
    "        if ($null -ne $measurement.Sum) { $beforeBytes = [double]$measurement.Sum };" ^
    "    } catch {" ^
    "        Write-Output ('NOTICE: Delivery Optimization cache size could not be measured before cleanup: ' + $_.Exception.Message);" ^
    "    };" ^
    "    Write-Output ('Delivery Optimization reported cache before cleanup: {0:N2} MB' -f ($beforeBytes / 1MB));" ^
    "    Delete-DeliveryOptimizationCache -Force -ErrorAction Stop;" ^
    "    Write-Output 'Delivery Optimization cache cleanup completed through Delete-DeliveryOptimizationCache.';" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Delivery Optimization cache cleanup failed: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

set "DeliveryOptimizationCleanupRC=%ERRORLEVEL%"

if not "%DeliveryOptimizationCleanupRC%"=="0" (
    endlocal
    call :LOG WARNING: Delivery Optimization cache cleanup did not complete successfully.
    exit /b 1
)

endlocal
call :LOG Delivery Optimization cache cleanup processing completed.
exit /b 0

:CleanupTemporaryPlans
if defined TBOK_SERVICE_PLAN (
    if exist "%TBOK_SERVICE_PLAN%" (
        del /q "%TBOK_SERVICE_PLAN%" >nul 2>&1
    )
)
if defined TBOK_TASK_PLAN (
    if exist "%TBOK_TASK_PLAN%" (
        del /q "%TBOK_TASK_PLAN%" >nul 2>&1
    )
)
if defined TBOK_APPX_INVENTORY (
    if exist "%TBOK_APPX_INVENTORY%" (
        del /q "%TBOK_APPX_INVENTORY%" >nul 2>&1
    )
)
if defined TBOK_APPX_USER_INVENTORY (
    if exist "%TBOK_APPX_USER_INVENTORY%" (
        del /q "%TBOK_APPX_USER_INVENTORY%" >nul 2>&1
    )
)
if defined TBOK_PROVISIONED_APPX_INVENTORY (
    if exist "%TBOK_PROVISIONED_APPX_INVENTORY%" (
        del /q "%TBOK_PROVISIONED_APPX_INVENTORY%" >nul 2>&1
    )
)
set "TBOK_PROVISIONED_APPX_INVENTORY="

exit /b 0

:: ConfigureCoreParkingForGaming removed in r12b: no active call path; laptop-safe policy preserves Core Parking.

:ConfigureHAGSIfSupported
:: HwSchMode=2 requests HAGS; Windows and the display driver decide activation.
:: SetRegistryValue captures the existing value/type/absence for /UNDO before writing.
call :LOG Ensuring HAGS registry request is enabled - HwSchMode=2.
call :SetRegistryValue "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" "REG_DWORD" "2" "HAGS registry request"
if errorlevel 1 (call :LOG ERROR: Could not ensure the HAGS registry request is enabled.&exit /b 1)
call :LOG HAGS registry key is set to enabled. Hardware activation is not claimed.
exit /b 0

:: Configure SysMain and the MMAgent features supported by current Windows builds.
:: SysMain must be Automatic and Running before MMAgent is configured.
:: Memory Compression, Page Combining, OperationAPI and Application PreLaunch are
:: controlled through MMAgent. Application launch Prefetch is controlled through
:: EnablePrefetcher under PrefetchParameters. The legacy EnableSuperfetch value is
:: read for information only and is not changed.
:ConfigureMemoryFeatures
call :LOG Configuring SysMain and MMAgent for the resolved memory and storage profile...
call :LOG Memory profile: !TBOK_MMAGENT_POLICY!
call :LOG SysMain target: Automatic
call :LOG MemoryCompression target: Enabled
call :LOG PageCombining target: Enabled
call :LOG OperationAPI target: Enable when supported; otherwise preserve and report unsupported

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$failure = $false;" ^
    "try {" ^
    "    Set-Service -Name SysMain -StartupType Automatic -ErrorAction Stop;" ^
    "    $sysMain = Get-Service -Name SysMain -ErrorAction Stop;" ^
    "    if ($sysMain.Status -ne 'Running') {" ^
    "        Write-Output 'SysMain is not running. Starting SysMain before MMAgent configuration...';" ^
    "        Start-Service -Name SysMain -ErrorAction Stop;" ^
    "        $sysMain.WaitForStatus('Running', (New-TimeSpan -Seconds 15));" ^
    "    };" ^
    "    $sysMain = Get-Service -Name SysMain -ErrorAction Stop;" ^
    "    Write-Output ('SysMain startup target=Automatic; Status=' + $sysMain.Status);" ^
    "    if ($sysMain.Status -ne 'Running') {" ^
    "        throw 'SysMain did not reach the Running state.';" ^
    "    };" ^
    "} catch {" ^
    "    Write-Output ('ERROR: SysMain could not be prepared for MMAgent: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "};" ^
    "try {" ^
    "    Enable-MMAgent -MemoryCompression -ErrorAction Stop;" ^
    "    Write-Output 'APPLIED: Memory compression enable was requested.';" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Memory compression could not be enabled: ' + $_.Exception.Message);" ^
    "    $failure = $true;" ^
    "};" ^
    "try {" ^
    "    Enable-MMAgent -PageCombining -ErrorAction Stop;" ^
    "    Write-Output 'APPLIED: Page combining enable was requested.';" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Page combining could not be enabled: ' + $_.Exception.Message);" ^
    "    $failure = $true;" ^
    "};" ^
    "$operationRequired=$false;$operationEnableSucceeded=$false;" ^
    "try {" ^
    "    $enableCommand=Get-Command Enable-MMAgent -ErrorAction Stop;" ^
    "    if($enableCommand.Parameters.ContainsKey('OperationAPI')){" ^
    "        Enable-MMAgent -OperationAPI -ErrorAction Stop;" ^
    "        Write-Output 'APPLIED: OperationAPI enable was requested.';$operationEnableSucceeded=$true;$operationRequired=$true;" ^
    "    }else{" ^
    "        Write-Output 'NOTICE: This Windows build does not expose the Enable-MMAgent -OperationAPI parameter; the setting was preserved.';" ^
    "    };" ^
    "} catch {" ^
    "    if($_.Exception.Message -match 'not supported'){Write-Output 'NOTICE: OperationAPI is unsupported on this Windows build and was preserved.';$operationRequired=$false}else{Write-Output ('WARNING: OperationAPI could not be evaluated: '+$_.Exception.Message);$operationRequired=$false};" ^
    "};" ^
    "try {" ^
    "    $final = Get-MMAgent -ErrorAction Stop;" ^
    "    $sysMain = Get-Service -Name SysMain -ErrorAction Stop;" ^
    "    Write-Output ('Final SysMainStatus=' + $sysMain.Status);" ^
    "    Write-Output ('Final MemoryCompression=' + $final.MemoryCompression);" ^
    "    Write-Output ('Final PageCombining=' + $final.PageCombining);" ^
    "    $operationProperty=$final.PSObject.Properties['OperationAPI'];" ^
    "    if($null -ne $operationProperty){Write-Output ('Final OperationAPI=' + $operationProperty.Value)}else{Write-Output 'Final OperationAPI=Unavailable on this Windows build'};" ^
    "    if ($sysMain.Status -ne 'Running') {" ^
    "        Write-Output 'ERROR: SysMain is not running after MMAgent configuration.';" ^
    "        $failure = $true;" ^
    "    };" ^
    "    if (-not $final.MemoryCompression) {" ^
    "        Write-Output 'ERROR: MemoryCompression is not enabled.';" ^
    "        $failure = $true;" ^
    "    };" ^
    "    if (-not $final.PageCombining) {" ^
    "        Write-Output 'ERROR: PageCombining is not enabled.';" ^
    "        $failure = $true;" ^
    "    };" ^
    "    if($operationRequired -and $null -ne $operationProperty -and -not $operationProperty.Value){" ^
    "        Write-Output 'ERROR: OperationAPI was supported and requested but is not enabled.';" ^
    "        $failure = $true;" ^
    "    };" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Final SysMain or MMAgent state could not be verified: ' + $_.Exception.Message);" ^
    "    $failure = $true;" ^
    "};" ^
    "Write-Output 'NOTICE: A restart is required to validate the persistent SysMain and MMAgent state.';" ^
    "if ($failure) { exit 1 } else { exit 0 }" ^
    >>"%LOGFILE%" 2>&1

set "MemoryFeaturesRC=!ERRORLEVEL!"

if not "!MemoryFeaturesRC!"=="0" (
    call :LOG WARNING: SysMain or MMAgent configuration completed with one or more failures.
    exit /b 1
)

call :LOG SysMain is Automatic and Running.
call :LOG SysMain, Memory Compression, and Page Combining configuration completed successfully. OperationAPI is best-effort and build-dependent.
exit /b 0

:ConfigureProcessorBoostMode
setlocal EnableDelayedExpansion
set "BoostAC=%~1"
set "BoostDC=%~2"
set "BoostDescription=%~3"

"%SystemRoot%\System32\powercfg.exe" -attributes SUB_PROCESSOR PERFBOOSTMODE -ATTRIB_HIDE >>"%LOGFILE%" 2>&1
set "BoostAttributeRC=!ERRORLEVEL!"

"%SystemRoot%\System32\powercfg.exe" -setacvalueindex SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE !BoostAC! >>"%LOGFILE%" 2>&1
set "BoostACRC=!ERRORLEVEL!"

"%SystemRoot%\System32\powercfg.exe" -setdcvalueindex SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE !BoostDC! >>"%LOGFILE%" 2>&1
set "BoostDCRC=!ERRORLEVEL!"

"%SystemRoot%\System32\powercfg.exe" -setactive SCHEME_CURRENT >>"%LOGFILE%" 2>&1
set "BoostActivateRC=!ERRORLEVEL!"

if not "!BoostAttributeRC!!BoostACRC!!BoostDCRC!!BoostActivateRC!"=="0000" (
    endlocal
    call :LOG WARNING: Processor Performance Boost Mode configuration did not complete successfully.
    exit /b 1
)
endlocal
call :LOG Processor Performance Boost Mode configured: %~3.
exit /b 0

:DetectWindowsInsiderState
:: Detect active Windows Insider enrollment or an explicit preview-build policy.
:: Return codes:
::   0 = Windows Insider or preview-build servicing is active; protected changes must be skipped.
::   1 = No active Insider enrollment indicators were found.
::   2 = Detection failed or returned an indeterminate result; protected changes must be skipped fail-safe.
if defined TBOK_INSIDER_STATE_CHECKED (
    if /I "!TBOK_WINDOWS_INSIDER_STATE!"=="Active" (set "TBOK_WINDOWS_INSIDER=TRUE"&exit /b 0)
    if /I "!TBOK_WINDOWS_INSIDER_STATE!"=="NotActive" (set "TBOK_WINDOWS_INSIDER=FALSE"&exit /b 1)
    set "TBOK_WINDOWS_INSIDER=UNKNOWN"
    exit /b 2
)
set "TBOK_INSIDER_STATE_CHECKED=1"
set "TBOK_WINDOWS_INSIDER_STATE=Unknown"
set "TBOK_WINDOWS_INSIDER=UNKNOWN"
set "TBOK_WINDOWS_INSIDER_REASON=Detection did not return a result"
set "TBOK_INSIDER_REPORT=%TEMP%\TBOK-InsiderState-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "$active=$false;$evidence=[Collections.Generic.List[string]]::new();" ^
    "try {" ^
    "  $app='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\WindowsSelfHost\Applicability';" ^
    "  if(Test-Path -LiteralPath $app){$v=Get-ItemProperty -LiteralPath $app -ErrorAction Stop;foreach($n in @('BranchName','ContentType','Ring')){$x=[string]$v.$n;if(-not [string]::IsNullOrWhiteSpace($x)){$active=$true;$evidence.Add('Applicability.'+$n+'='+$x)}}};" ^
    "  $ui='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\WindowsSelfHost\UI\Selection';" ^
    "  if(Test-Path -LiteralPath $ui){$v=Get-ItemProperty -LiteralPath $ui -ErrorAction Stop;foreach($n in @('UIBranch','UIContentType','UIRing')){$x=[string]$v.$n;if(-not [string]::IsNullOrWhiteSpace($x)){$active=$true;$evidence.Add('UI.Selection.'+$n+'='+$x)}}};" ^
    "  $wu='Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate';" ^
    "  if(Test-Path -LiteralPath $wu){$wuProps=Get-ItemProperty -LiteralPath $wu -ErrorAction SilentlyContinue;$previewProperty=$wuProps.PSObject.Properties['ManagePreviewBuilds'];if($previewProperty -and $null -ne $previewProperty.Value -and [int]$previewProperty.Value -eq 2){$active=$true;$evidence.Add('ManagePreviewBuilds=2')}};" ^
    "  if($active){'STATE=Active';'REASON='+($evidence -join '; ')}else{'STATE=NotActive';'REASON=No active WindowsSelfHost enrollment or ManagePreviewBuilds=2 policy was found'};exit 0" ^
    "} catch {'STATE=Unknown';'REASON='+$_.Exception.Message;exit 2}" ^
    >"!TBOK_INSIDER_REPORT!" 2>&1
set "TBOK_INSIDER_DETECT_RC=!ERRORLEVEL!"
if exist "!TBOK_INSIDER_REPORT!" (
    for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_INSIDER_REPORT!") do (
        if /I "%%A"=="STATE" set "TBOK_WINDOWS_INSIDER_STATE=%%B"
        if /I "%%A"=="REASON" set "TBOK_WINDOWS_INSIDER_REASON=%%B"
    )
    type "!TBOK_INSIDER_REPORT!" >>"!LOGFILE!"
    del /q "!TBOK_INSIDER_REPORT!" >nul 2>&1
)
set "TBOK_INSIDER_REPORT="
if /I "!TBOK_WINDOWS_INSIDER_STATE!"=="Active" (
    set "TBOK_WINDOWS_INSIDER=TRUE"
    call :LOG NOTICE: Windows Insider enrollment or preview-build servicing was detected.
    call :LOG NOTICE: Insider evidence: !TBOK_WINDOWS_INSIDER_REASON!.
    call :LOG NOTICE: TBOK will preserve DiagTrack, diagnostic-data policies, and related Insider prerequisites.
    exit /b 0
)
if /I "!TBOK_WINDOWS_INSIDER_STATE!"=="NotActive" (
    set "TBOK_WINDOWS_INSIDER=FALSE"
    call :LOG Windows Insider enrollment was not detected.
    exit /b 1
)
set "TBOK_WINDOWS_INSIDER=UNKNOWN"
call :LOG WARNING: Windows Insider state could not be determined: !TBOK_WINDOWS_INSIDER_REASON!.
call :LOG WARNING: Insider-sensitive optimization changes will be skipped fail-safe.
exit /b 2

:DetectEnterpriseSKU
:: Fix19: edition and management state for the diagnostic-data policy.
:: TBOK_DOMAIN_JOINED=1 for Active Directory domain members, including hybrid
:: joined PCs, and Microsoft Entra ID joined PCs. Those PCs are left to the
:: organization. All other PCs, on any edition, receive the telemetry policy.
set "TBOK_SKU_ENTERPRISE=0"
set "TBOK_SKU="
set "TBOK_DOMAIN_JOINED=0"
for /f "tokens=1,2 delims=," %%A in ('powershell.exe -NoLogo -NoProfile -NonInteractive -Command "try{$o=(Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).OperatingSystemSKU}catch{$o=0};$d=0;try{if((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).PartOfDomain){$d=1}}catch{};if(@(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\CloudDomainJoin\JoinInfo' -ErrorAction SilentlyContinue).Count -gt 0){$d=1};[string]$o+','+[string]$d" 2^>nul') do (
    set "TBOK_SKU=%%A"
    set "TBOK_DOMAIN_JOINED=%%B"
)
if not "!TBOK_DOMAIN_JOINED!"=="1" set "TBOK_DOMAIN_JOINED=0"
for %%S in (4 27 29 84 121 122 125 161 162 164) do if "!TBOK_SKU!"=="%%S" set "TBOK_SKU_ENTERPRISE=1"
exit /b 0

:DetectRemoteRequest
:: Detect /REMOTE or /REMOTELIST while preserving literal exclamation marks.
:: /REMOTE and /REMOTELIST are mutually exclusive.
setlocal EnableExtensions DisableDelayedExpansion
set "DRR_REMOTE_HOST="
set "DRR_REMOTE_LIST_FILE="
set "DRR_OPERATION_ARGS="
set "DRR_DESTINATION_FOUND=0"
set "DRR_OPERATION_FOUND=0"

:DetectRemoteRequestNext
if "%~1"=="" goto :DetectRemoteRequestComplete
if /I "%~1"=="/REMOTE" goto :DetectRemoteRequestRemote
if /I "%~1"=="/REMOTELIST" goto :DetectRemoteRequestList
if /I "%~1"=="/AUDIT" set "DRR_OPERATION_FOUND=1"
if /I "%~1"=="/OPTIMIZE" set "DRR_OPERATION_FOUND=1"
if /I "%~1"=="/CLEANUP" set "DRR_OPERATION_FOUND=1"
if /I "%~1"=="/GAMING" set "DRR_OPERATION_FOUND=1"
if /I "%~1"=="/WINGET" set "DRR_OPERATION_FOUND=1"
if /I "%~1"=="/UNDO" set "DRR_OPERATION_FOUND=1"
if defined DRR_OPERATION_ARGS (
    set "DRR_OPERATION_ARGS=%DRR_OPERATION_ARGS% %~1"
) else (
    set "DRR_OPERATION_ARGS=%~1"
)
shift
goto :DetectRemoteRequestNext

:DetectRemoteRequestRemote
if "%~2"=="" goto :DetectRemoteRequestMissingRemote
if defined DRR_REMOTE_LIST_FILE goto :DetectRemoteRequestMixed
if "%DRR_DESTINATION_FOUND%"=="1" goto :DetectRemoteRequestDuplicate
set "DRR_DESTINATION_FOUND=1"
set "DRR_REMOTE_HOST=%~2"
shift
shift
goto :DetectRemoteRequestNext

:DetectRemoteRequestList
if "%~2"=="" goto :DetectRemoteRequestMissingList
if defined DRR_REMOTE_HOST goto :DetectRemoteRequestMixed
if "%DRR_DESTINATION_FOUND%"=="1" goto :DetectRemoteRequestDuplicate
set "DRR_DESTINATION_FOUND=1"
set "DRR_REMOTE_LIST_FILE=%~2"
shift
shift
goto :DetectRemoteRequestNext

:DetectRemoteRequestMissingRemote
echo ERROR: /REMOTE requires a destination computer name.
endlocal & exit /b 2
:DetectRemoteRequestMissingList
echo ERROR: /REMOTELIST requires a computer-list file.
endlocal & exit /b 2
:DetectRemoteRequestMixed
echo ERROR: /REMOTE cannot be combined with /REMOTELIST.
endlocal & exit /b 2
:DetectRemoteRequestDuplicate
echo ERROR: A remote destination was specified more than once.
endlocal & exit /b 2

:GetSystemProfile
:: Build memory, chassis, and drive-media data in one PowerShell session.
:: Memory discovery is required. Chassis and drive detection degrade safely to Unknown.
if defined TBOK_SYSTEM_PROFILE_READY exit /b 0
set "TBOK_SYSTEM_PROFILE_READY="
set "TBOK_MEMORY_KB="
set "TBOK_MEMORY_MB="
set "TBOK_MEMORY_GB="
set "CHASSISTYPE=Unknown"
set "TBOK_DRIVETYPE=UNKNOWN"
set "TBOK_DRIVE_SUBTYPE=Unknown"
set "TBOK_DRIVE_BUS=Unknown"
set "TBOK_DRIVE_DETECTION_METHOD=None"
set "TBOK_DRIVE_DETECTION_CONFIDENCE=Low"
set "TBOK_IS_VIRTUAL=0"
set "SystemProfileFile=%TEMP%\TBOK-SystemProfile-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
call :ShowAnalysisProgress 5 "Initializing consolidated hardware profile"
call :ShowAnalysisProgress 8 "Starting hardware query"
REM Fix10: the hardware query runs in the background and reports each phase to a
REM small progress file, so the console shows real progress instead of pausing.
set "TBOK_HW_STEP=%TEMP%\TBOK-HwStep-%RANDOM%%RANDOM%.txt"
set "TBOK_HW_RC=!TBOK_HW_STEP!.rc"
if exist "!TBOK_HW_STEP!" del /q "!TBOK_HW_STEP!" >nul 2>&1
if exist "!TBOK_HW_RC!" del /q "!TBOK_HW_RC!" >nul 2>&1
call :LOG Building consolidated hardware profile...

start "" /b "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference = 'Stop';" ^
    "$hwRc=1;function P($n,$t){try{[IO.File]::WriteAllText($env:TBOK_HW_STEP,([string]$n+'|'+$t))}catch{}};" ^
    "try {" ^
    "    P 10 'Reading installed memory';" ^
    "    $memoryBytes = (Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop | Measure-Object -Property Capacity -Sum).Sum;" ^
    "    if (-not $memoryBytes -or $memoryBytes -le 0) { throw 'Installed physical memory could not be determined.' };" ^
    "    P 14 'Detecting chassis type';" ^
    "    $chassis = 'Unknown';" ^
    "    try {" ^
    "        $chassisTypes = @((Get-CimInstance -ClassName Win32_SystemEnclosure -ErrorAction Stop).ChassisTypes);" ^
    "        if ($chassisTypes -match '^(8|9|10|11|12|14|18|21|23|30|31|32)$') { $chassis = 'Laptop' }" ^
    "        elseif ($chassisTypes -match '^(3|4|5|6|7|13|15|16|24|35|36)$') { $chassis = 'Desktop' };" ^
    "    } catch { Write-Output ('WARNING=Chassis detection: ' + $_.Exception.Message) };" ^
    "    P 18 'Detecting virtualization';" ^
    "    $virtual = 0; try { $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop; $vmId = ([string]$cs.Manufacturer + ' ' + [string]$cs.Model); if ($vmId -match '(?i)VMware|VirtualBox|innotek|Virtual Machine|QEMU|KVM|Xen|Parallels|Bochs') { $virtual = 1 } } catch { Write-Output ('WARNING=Virtualization detection: ' + $_.Exception.Message) };" ^
    "P 22 'Reading system drive storage details';" ^
    "$driveType = 'UNKNOWN';$driveSubtype='Unknown';$driveBus='Unknown';$driveDetectionMethod='None';$driveConfidence='Low';$driveLetter=$env:SystemDrive.TrimEnd(':');" ^
    "try {" ^
    "    $partition=Get-Partition -DriveLetter $driveLetter -ErrorAction Stop;$disk=$partition|Get-Disk -ErrorAction Stop;$driveBus=[string]$disk.BusType;" ^
    "    P 25 'Checking physical disk media type';" ^
    "    $physicalDisks=@(Get-PhysicalDisk -ErrorAction SilentlyContinue);$matchingPhysical=@($physicalDisks|Where-Object{[string]$_.DeviceId -eq [string]$disk.Number});" ^
    "    if($matchingPhysical.Count -eq 0 -and $physicalDisks.Count -eq 1){$matchingPhysical=$physicalDisks};" ^
    "    $isRotational=([string]$disk.MediaType -eq 'HDD');$isSolidState=([string]$disk.MediaType -match 'SSD|SCM');" ^
    "    foreach($physicalDisk in $matchingPhysical){if([string]$physicalDisk.MediaType -eq 'HDD'){$isRotational=$true};if([string]$physicalDisk.MediaType -match 'SSD|SCM'){$isSolidState=$true};if($null -ne $physicalDisk.SpindleSpeed){if([uint64]$physicalDisk.SpindleSpeed -gt 0){$isRotational=$true}elseif([uint64]$physicalDisk.SpindleSpeed -eq 0){$isSolidState=$true}}};" ^
    "    $identity=([string]$disk.FriendlyName+' '+[string]$disk.Model+' '+[string]$disk.BusType);" ^
    "    if($isRotational){$driveType='HDD';$driveSubtype='Rotational';$driveDetectionMethod='StorageAPI';$driveConfidence='High'}elseif($isSolidState -or [string]$disk.BusType -eq 'NVMe' -or $identity -match '(?i)NVMe|SSD|Solid State'){$driveType='SSD';$driveSubtype='DirectSSD';$driveDetectionMethod='StorageAPI';$driveConfidence='High'};" ^
    "    Write-Output ('DETAIL=DiskNumber='+$disk.Number+'; BusType='+$disk.BusType+'; MediaType='+$disk.MediaType+'; FriendlyName='+$disk.FriendlyName);" ^
    "} catch {Write-Output ('NOTICE=Direct Storage API detection unavailable: '+$_.Exception.Message)};" ^
    "if($driveType -eq 'UNKNOWN'){P 26 'Using fallback storage detection'};" ^
    "if($driveType -eq 'UNKNOWN'){try{$diskDrives=@(Get-CimInstance Win32_DiskDrive -ErrorAction Stop);$identity=($diskDrives|ForEach-Object{[string]$_.Model+' '+[string]$_.Caption+' '+[string]$_.PNPDeviceID+' '+[string]$_.InterfaceType}) -join ' ';if($identity -match '(?i)NVMe|SSD|Solid State'){$driveType='SSD';$driveSubtype='RAIDBackedNVMe';$driveBus=if($identity -match '(?i)RAID|VMD|RST'){'RAID'}else{'Unknown'};$driveDetectionMethod='Win32DiskIdentity';$driveConfidence='Medium'}}catch{Write-Output ('NOTICE=Win32 disk identity unavailable: '+$_.Exception.Message)}};" ^
    "if($driveType -eq 'UNKNOWN'){try{$defragOutput=(& ($env:SystemRoot+'\System32\defrag.exe') $env:SystemDrive /A /V 2>&1|Out-String);if($defragOutput -match '(?im)Media type\s*[=:]\s*Solid state drive'){$driveType='SSD';$driveSubtype='RAIDBackedSSD';$driveBus='RAID';$driveDetectionMethod='DefragMediaAnalysis';$driveConfidence='High'}elseif($defragOutput -match '(?im)Media type\s*[=:]\s*Hard disk drive'){$driveType='HDD';$driveSubtype='Rotational';$driveBus='RAID';$driveDetectionMethod='DefragMediaAnalysis';$driveConfidence='High'}elseif($defragOutput -match '(?im)Invoking retrim|Retrim:'){$driveType='SSD';$driveSubtype='SSDCompatibleRAID';$driveBus='RAID';$driveDetectionMethod='DefragRetrimEvidence';$driveConfidence='High'}}catch{Write-Output ('NOTICE=Optimize Drives media analysis unavailable: '+$_.Exception.Message)}};" ^
    "    P 28 'Hardware query finished';" ^
    "    Write-Output ('MEMORY_KB={0:F0}' -f ($memoryBytes / 1KB));" ^
    "    Write-Output ('MEMORY_MB={0:F0}' -f ($memoryBytes / 1MB));" ^
    "    Write-Output ('MEMORY_GB={0:F0}' -f ($memoryBytes / 1GB));" ^
    "    Write-Output ('CHASSIS=' + $chassis);" ^
    "    Write-Output ('DRIVETYPE=' + $driveType);" ^
    "    Write-Output ('DRIVE_SUBTYPE=' + $driveSubtype);" ^
    "    Write-Output ('DRIVE_BUS=' + $driveBus);" ^
    "    Write-Output ('DRIVE_DETECTION_METHOD=' + $driveDetectionMethod);" ^
    "    Write-Output ('DRIVE_DETECTION_CONFIDENCE=' + $driveConfidence);" ^
    "    Write-Output ('IS_VIRTUAL=' + $virtual);" ^
    "    $hwRc=0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR=' + $_.Exception.Message);" ^
    "    $hwRc=1;" ^
    "};" ^
    "try{[IO.File]::WriteAllText($env:TBOK_HW_RC,[string]$hwRc)}catch{};exit $hwRc" >"%SystemProfileFile%" 2>&1
REM The query holds the result file open until it exits; poll once per second.
set "TBOK_HW_DONE="
set "TBOK_HW_LAST="
for /l %%W in (1,1,1800) do if not defined TBOK_HW_DONE (
    2>nul ( 9>>"!SystemProfileFile!" (call ) ) && set "TBOK_HW_DONE=1"
    if not defined TBOK_HW_DONE (
        set "TBOK_HW_LINE="
        if exist "!TBOK_HW_STEP!" 2>nul ( <"!TBOK_HW_STEP!" set /p "TBOK_HW_LINE=" )
        if defined TBOK_HW_LINE if not "!TBOK_HW_LINE!"=="!TBOK_HW_LAST!" (
            set "TBOK_HW_LAST=!TBOK_HW_LINE!"
            for /f "tokens=1,* delims=|" %%P in ("!TBOK_HW_LINE!") do call :ShowAnalysisProgress %%P "%%Q"
        )
        "%SystemRoot%\System32\PING.EXE" -n 2 127.0.0.1 >nul
    )
)
set "SystemProfileRC=1"
if defined TBOK_HW_DONE if exist "!TBOK_HW_RC!" set /p "SystemProfileRC="<"!TBOK_HW_RC!"
if not defined TBOK_HW_DONE call :LOG ERROR: The hardware query did not finish within 30 minutes.
if exist "!TBOK_HW_STEP!" del /q "!TBOK_HW_STEP!" >nul 2>&1
if exist "!TBOK_HW_RC!" del /q "!TBOK_HW_RC!" >nul 2>&1
set "TBOK_HW_STEP="
set "TBOK_HW_RC="
set "TBOK_HW_DONE="
set "TBOK_HW_LAST="
set "TBOK_HW_LINE="

if exist "!SystemProfileFile!" type "!SystemProfileFile!" >>"%LOGFILE%"
if not "!SystemProfileRC!"=="0" goto :GetSystemProfileFailed
call :ShowAnalysisProgress 30 "Reading hardware results"

for /f "usebackq tokens=1,* delims==" %%A in ("!SystemProfileFile!") do (
    if /I "%%A"=="MEMORY_KB" set "TBOK_MEMORY_KB=%%B"
    if /I "%%A"=="MEMORY_MB" set "TBOK_MEMORY_MB=%%B"
    if /I "%%A"=="MEMORY_GB" set "TBOK_MEMORY_GB=%%B"
    if /I "%%A"=="CHASSIS" set "CHASSISTYPE=%%B"
    if /I "%%A"=="DRIVETYPE" set "TBOK_DRIVETYPE=%%B"
    if /I "%%A"=="DRIVE_SUBTYPE" set "TBOK_DRIVE_SUBTYPE=%%B"
    if /I "%%A"=="DRIVE_BUS" set "TBOK_DRIVE_BUS=%%B"
    if /I "%%A"=="DRIVE_DETECTION_METHOD" set "TBOK_DRIVE_DETECTION_METHOD=%%B"
    if /I "%%A"=="DRIVE_DETECTION_CONFIDENCE" set "TBOK_DRIVE_DETECTION_CONFIDENCE=%%B"
    if /I "%%A"=="IS_VIRTUAL" set "TBOK_IS_VIRTUAL=%%B"
)

if not defined TBOK_MEMORY_KB goto :GetSystemProfileFailed
if not defined TBOK_MEMORY_MB goto :GetSystemProfileFailed
if not defined TBOK_MEMORY_GB goto :GetSystemProfileFailed
if /I not "!TBOK_DRIVETYPE!"=="HDD" if /I not "!TBOK_DRIVETYPE!"=="SSD" set "TBOK_DRIVETYPE=UNKNOWN"

if exist "!SystemProfileFile!" del /q "!SystemProfileFile!" >nul 2>&1
set "SystemProfileFile="
call :ShowAnalysisProgress 35 "Installed memory detected"
call :ShowAnalysisProgress 45 "Classifying chassis profile"
call :ShowAnalysisProgress 55 "Chassis profile detected"
call :ShowAnalysisProgress 65 "Resolving system-drive media type"
call :ShowAnalysisProgress 75 "System drive profile detected"
call :ShowAnalysisProgress 80 "Validating consolidated hardware fields"
call :LOG Installed physical memory: !TBOK_MEMORY_MB! MB
call :LOG Chassis profile: !CHASSISTYPE!
call :LOG Storage profile: !TBOK_DRIVETYPE!
call :LOG Storage subtype: !TBOK_DRIVE_SUBTYPE!
call :LOG Storage controller or bus: !TBOK_DRIVE_BUS!
call :LOG Storage detection method: !TBOK_DRIVE_DETECTION_METHOD!
call :LOG Storage detection confidence: !TBOK_DRIVE_DETECTION_CONFIDENCE!
if "!TBOK_IS_VIRTUAL!"=="1" (call :LOG Platform: Virtual machine) else (call :LOG Platform: Physical or undetermined)
call :ShowAnalysisProgress 85 "Hardware profile complete"
set "TBOK_SYSTEM_PROFILE_READY=1"
exit /b 0

:GetSystemProfileFailed
if exist "!SystemProfileFile!" (
    for /f "tokens=1,* delims==" %%A in ('findstr /B /C:"ERROR=" "!SystemProfileFile!" 2^>nul') do (
        call :LOG Hardware profile error: %%B
    )
    del /q "!SystemProfileFile!" >nul 2>&1
)
set "SystemProfileFile="
call :LOG ERROR: The consolidated hardware profile could not be completed.
exit /b 1

::::::::::::::::::::::::::::: SECTION START Begin Helpers for Control Sets mapping::::::::::::::::::::::::::::
:::::::This is used to match working -current, and -default sets for changed values persist
::Last Known Good is meant to represent a control set associated with a previously successful boot
:: LastKnownGood is intentionally preserved as a recovery control set.
::Microsoft's Azure recovery procedure is a good example. It deliberately changes Current, Default, Failed, and LastKnownGood mappings to recover an unbootable Windows
:InitializeControlSetTargets
set "TBOK_CS_CURRENT="
set "TBOK_CS_DEFAULT="
set "TBOK_CS_CURRENT_NUMBER="
set "TBOK_CS_DEFAULT_NUMBER="

for /f "tokens=3" %%A in ('REG query "HKLM\SYSTEM\Select" /v Current /reg:64 2^>nul ^| findstr /I /C:"Current"') do (
    set /a "TBOK_CS_CURRENT_NUMBER=%%A"
)
for /f "tokens=3" %%A in ('REG query "HKLM\SYSTEM\Select" /v Default /reg:64 2^>nul ^| findstr /I /C:"Default"') do (
    set /a "TBOK_CS_DEFAULT_NUMBER=%%A"
)
if defined TBOK_CS_CURRENT_NUMBER (
    if !TBOK_CS_CURRENT_NUMBER! GTR 0 (
        set "TBOK_CS_PADDED=00!TBOK_CS_CURRENT_NUMBER!"
        set "TBOK_CS_CURRENT=ControlSet!TBOK_CS_PADDED:~-3!"
    )
)
if defined TBOK_CS_DEFAULT_NUMBER (
    if !TBOK_CS_DEFAULT_NUMBER! GTR 0 (
        set "TBOK_CS_PADDED=00!TBOK_CS_DEFAULT_NUMBER!"
        set "TBOK_CS_DEFAULT=ControlSet!TBOK_CS_PADDED:~-3!"
    )
)

set "TBOK_CS_PADDED="

if not defined TBOK_CS_CURRENT (
    call :LOG ERROR: The Current control-set mapping could not be determined.
    exit /b 1
)

if not defined TBOK_CS_DEFAULT (
    call :LOG ERROR: The Default control-set mapping could not be determined.
    exit /b 1
)

call :LOG Control-set role mappings:
call :LOG Current: !TBOK_CS_CURRENT!
call :LOG Default: !TBOK_CS_DEFAULT!
call :LOG LastKnownGood is intentionally preserved and is not a TBOK write target.

exit /b 0

:InitializeTemporaryPlans
set "TBOK_SERVICE_PLAN=%TEMP%\TBOK-ServicePlan-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
set "TBOK_TASK_PLAN=%TEMP%\TBOK-TaskPlan-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"

if exist "!TBOK_SERVICE_PLAN!" (
    del /q "!TBOK_SERVICE_PLAN!" >nul 2>&1
)
if exist "!TBOK_TASK_PLAN!" (
    del /q "!TBOK_TASK_PLAN!" >nul 2>&1
)
exit /b 0

:IsProfileHiveLoaded
setlocal DisableDelayedExpansion
set "TBOK_PROFILE_CHECK=%~1"

if not defined TBOK_PROFILE_CHECK (
    endlocal
    exit /b 2
)

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $target = [IO.Path]::GetFullPath($env:TBOK_PROFILE_CHECK).TrimEnd([char]92);" ^
    "    $profile = Get-CimInstance -ClassName Win32_UserProfile -ErrorAction Stop | Where-Object { $_.Loaded -and $_.LocalPath -and ([IO.Path]::GetFullPath($_.LocalPath).TrimEnd([char]92) -ieq $target) } | Select-Object -First 1;" ^
    "    if ($null -ne $profile) { exit 0 } else { exit 1 };" ^
    "} catch {" ^
    "    exit 2;" ^
    "}" >nul 2>&1

set "ProfileLoadedRC=%ERRORLEVEL%"
endlocal & exit /b %ProfileLoadedRC%

:IsServiceProfile
setlocal DisableDelayedExpansion
set "TBOK_SERVICE_PROFILE_NAME=%~1"
set "TBOK_SERVICE_PROFILE_PATH=%~2"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$n=$env:TBOK_SERVICE_PROFILE_NAME;if($n -match '(?i)^(?:\.NET.*|DefaultAppPool|WsiAccount|systemprofile|LocalService|NetworkService|Public)$'){exit 0};try{$p=Get-CimInstance -ClassName Win32_UserProfile -ErrorAction Stop|Where-Object{$_.LocalPath -ieq $env:TBOK_SERVICE_PROFILE_PATH}|Select-Object -First 1;if($p -and $p.Special){exit 0}else{exit 1}}catch{exit 1}" >nul 2>&1
set "ServiceProfileRC=%ERRORLEVEL%"
endlocal & exit /b %ServiceProfileRC%

:IsServiceSID
setlocal DisableDelayedExpansion
set "TBOK_SERVICE_PROFILE_SID=%~1"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$s=$env:TBOK_SERVICE_PROFILE_SID;try{$p=Get-CimInstance -ClassName Win32_UserProfile -ErrorAction Stop|Where-Object{$_.SID -eq $s}|Select-Object -First 1;if($p -and $p.Special){exit 0}else{exit 1}}catch{exit 1}" >nul 2>&1
set "ServiceSIDRC=%ERRORLEVEL%"
endlocal & exit /b %ServiceSIDRC%

:OptimizeSystemVolume
setlocal EnableExtensions DisableDelayedExpansion
set "Volume=%SystemDrive%"
if not defined Volume set "Volume=C:"
call :LOG Running Windows media-aware optimization for %Volume% through DEFRAG /O...
"%SystemRoot%\System32\defrag.exe" "%Volume%" /O /U /V >>"%LOGFILE%" 2>&1
set "OptimizeVolumeRC=%ERRORLEVEL%"
if not "%OptimizeVolumeRC%"=="0" (endlocal&call :LOG WARNING: Windows media-aware volume optimization returned exit code %OptimizeVolumeRC%.&exit /b %OptimizeVolumeRC%)
endlocal&call :LOG Windows media-aware system-volume optimization completed successfully.&exit /b 0

:PrepareApplicationForCleanup
:: Usage:
:: call :PrepareApplicationForCleanup "process.exe" "Application Name"
::
:: Return codes:
:: 0 = Cleanup can proceed.
::     Application was not running, or this is a noninteractive session.
:: 2 = Interactive session; running application was terminated successfully.
:: 3 = Interactive session; application could not be terminated.
setlocal DisableDelayedExpansion

set "CleanupProcess=%~1"
set "CleanupApplication=%~2"

if not defined CleanupProcess (
    endlocal
    exit /b 3
)
if not defined CleanupApplication (
    set "CleanupApplication=%~1"
)
tasklist.exe /FI "IMAGENAME eq %CleanupProcess%" 2>nul | find /I "%CleanupProcess%" >nul
if errorlevel 1 (
    endlocal
    exit /b 0
)
if defined TBOK_NONINTERACTIVE (
    endlocal
    call :LOG NOTICE: %~2 is running. Noninteractive mode will not terminate it; unlocked cache files will still be cleaned.
    exit /b 0
)
call :LOG Closing %~2 before cache cleanup...
"%SystemRoot%\System32\taskkill.exe" /F /IM "%~1" >nul 2>&1
set "TaskKillRC=%ERRORLEVEL%"
if not "%TaskKillRC%"=="0" (
    endlocal
    call :LOG WARNING: %~2 could not be closed. Cleanup will continue and remove only files that are not locked.
    exit /b 3
)
endlocal
call :LOG %~2 was closed successfully.
exit /b 2

:PrepareRollbackProtection
if /I "!TBOK_RESTORE_CONTEXT!"=="GAMING" (set "TBOK_RESTORE_DESCRIPTION=TBOK Before Gaming Optimizations") else (set "TBOK_RESTORE_DESCRIPTION=System Before TBOK Windows Optimizer")
set "TBOK_RP_REUSED="
if /I "!TBOK_RESTORE_CONTEXT!"=="GAMING" (
    call :FindTodaysTbokRestorePoint
    if not errorlevel 1 (
        call :Status "      Reusing the TBOK restore point created earlier today."
        call :LOG NOTICE: A TBOK restore point from today already exists, so Gaming reuses it instead of creating another.
        set "TBOK_RP_REUSED=1"
        set "TBOK_RESTORE_POINT_FAILED=0"
        exit /b 0
    )
)
call :LOG Before anything is modified - attempting restore point !TBOK_RESTORE_DESCRIPTION!.
REM Fix13: Group Policy DisableSR=1 makes every restore-point attempt fail, so skip it.
"%SystemRoot%\System32\reg.exe" query "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore" /v DisableSR 2>nul | "%SystemRoot%\System32\findstr.exe" /I /R /C:"DisableSR  *REG_DWORD  *0x1$" >nul
if not errorlevel 1 (
    call :Status "      System Restore is turned off by Group Policy on this PC. The Undo package is the rollback method."
    call :LOG NOTICE: Group Policy DisableSR=1 turns off System Restore. The restore point was skipped; the validated Undo package remains the rollback method.
    set "TBOK_RESTORE_POINT_FAILED=1"
    exit /b 1
)
call :LOG Ensuring System Restore is enabled on %SystemDrive%...

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try { Enable-ComputerRestore -Drive ($env:SystemDrive + '\') -ErrorAction Stop; exit 0 } catch { Write-Output ('ERROR: ' + $_.Exception.Message); exit 1 }" ^
    >>"%LOGFILE%" 2>&1

set "RestoreEnableRC=!ERRORLEVEL!"
if not "!RestoreEnableRC!"=="0" (
    call :LOG WARNING: System Restore could not be enabled.
) else (
    call :LOG System Restore enablement command completed successfully.
)

set "TBOK_RESTORE_SERVICE_STATE=%TEMP%\TBOK-RestoreServices-%RANDOM%-%RANDOM%.clixml"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ProgressPreference='SilentlyContinue';@(Get-CimInstance Win32_Service|Where-Object Name -in @('Schedule','EventSystem','COMSysApp','VSS','swprv','srservice')|Select Name,StartMode,State)|Export-Clixml -LiteralPath $env:TBOK_RESTORE_SERVICE_STATE" >>"%LOGFILE%" 2>&1
if errorlevel 1 (call :LOG WARNING: Restore-support service baseline could not be captured.&set "RestorePointRC=1"&goto :RestorePointAttemptComplete)
call :Status "      Checking System Restore availability..."
call :LOG Checking restore-point support services...
set "TBOK_COMSYSAPP_WAS_RUNNING=0"
"%SystemRoot%\System32\sc.exe" query COMSysApp 2>nul | findstr /R /C:"STATE *: *4 " >nul
if not errorlevel 1 set "TBOK_COMSYSAPP_WAS_RUNNING=1"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "try {" ^
    "    $requiredServices = @('Schedule','EventSystem','COMSysApp','VSS','swprv'); if (Get-Service -Name 'srservice' -ErrorAction SilentlyContinue) { $requiredServices += 'srservice' };" ^
    "    foreach ($serviceName in $requiredServices) {" ^
    "        $serviceInfo = Get-CimInstance -ClassName Win32_Service -Filter ('Name=''' + $serviceName + '''') -ErrorAction Stop;" ^
    "        if ($null -eq $serviceInfo) {" ^
    "            throw ($serviceName + ' service was not found.');" ^
    "        };" ^
    "        Write-Output ($serviceName + ': State=' + $serviceInfo.State + '; StartMode=' + $serviceInfo.StartMode);" ^
    "        if ($serviceInfo.StartMode -eq 'Disabled') {" ^
    "            Write-Output ('Changing ' + $serviceName + ' from Disabled to Manual...');" ^
    "            $scOutput = @(& sc.exe config $serviceName start= demand 2>&1);" ^
    "            $scRC = $LASTEXITCODE;" ^
    "            $scOutput | ForEach-Object { Write-Output $_ };" ^
    "            if ($scRC -ne 0) {" ^
    "                throw ('sc.exe config failed for ' + $serviceName + ' with exit code ' + $scRC);" ^
    "            };" ^
    "        };" ^
    "    };" ^
    "    foreach ($serviceName in $requiredServices) {" ^
    "        $service = Get-Service -Name $serviceName -ErrorAction Stop;" ^
    "        if ($service.Status -ne 'Running') {" ^
    "            Write-Output ('Starting ' + $serviceName + ' service...');" ^
    "            Start-Service -Name $serviceName -ErrorAction Stop;" ^
    "            $service.WaitForStatus('Running', (New-TimeSpan -Seconds 20));" ^
    "        };" ^
    "        $service = Get-Service -Name $serviceName -ErrorAction Stop;" ^
    "        if ($service.Status -ne 'Running') {" ^
    "            throw ($serviceName + ' did not reach the Running state.');" ^
    "        };" ^
    "        Write-Output ($serviceName + ' is running.');" ^
    "    };" ^
    "    Write-Output 'Restore-point support services are prepared.';" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

set "VssRC=!ERRORLEVEL!"
if not "!VssRC!"=="0" (
    call :LOG WARNING: Volume Shadow Copy service could not be prepared.
)

call :LOG Setting restore-point creation frequency override...
set "RestoreFrequencyExisted=0"
set "RestoreFrequencyValue="

for /f "tokens=3" %%A in ('REG query "HKLM\Software\Microsoft\Windows NT\CurrentVersion\SystemRestore" /v SystemRestorePointCreationFrequency /reg:64 2^>nul ^| findstr /I "SystemRestorePointCreationFrequency"') do (
    set "RestoreFrequencyExisted=1"
    set "RestoreFrequencyValue=%%A"
)
"%SystemRoot%\System32\reg.exe" add "HKLM\Software\Microsoft\Windows NT\CurrentVersion\SystemRestore" ^
    /v SystemRestorePointCreationFrequency /t REG_DWORD /d 0 /f ^
    /reg:64 ^
    >>"%LOGFILE%" 2>&1
if errorlevel 1 (
    call :LOG WARNING: Could not set SystemRestorePointCreationFrequency.
)
call :LOG Checking shadow-storage configuration for %SystemDrive%...
vssadmin.exe list shadowstorage /for=%SystemDrive% >>"%LOGFILE%" 2>&1
set "ShadowStorageRC=!ERRORLEVEL!"
if not "!ShadowStorageRC!"=="0" (
    call :LOG NOTICE: System Restore is enabled, but no usable shadow-storage association was returned for %SystemDrive%.
    call :LOG NOTICE: Restore-point creation will be skipped to avoid a known Checkpoint-Computer failure.
    call :LOG NOTICE: TBOK  Undo Script file will still be generated.
    set "RestorePointRC=1"
    goto :RestorePointAttemptComplete
)

call :Status "      Creating a System Restore point. This can take a minute..."
call :LOG Creating restore point...
if defined TBOK_RP_ASYNC goto :PrepareRollbackProtectionLaunch
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    Checkpoint-Computer -Description $env:TBOK_RESTORE_DESCRIPTION -RestorePointType MODIFY_SETTINGS -ErrorAction Stop;" ^
    "    Write-Output 'Restore point command completed successfully.';" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: ' + $_.Exception.Message);" ^
    "    Write-Output ('Exception type: ' + $_.Exception.GetType().FullName);" ^
    "    Write-Output ('Fully qualified error: ' + $_.FullyQualifiedErrorId);" ^
    "    Write-Output ('Category: ' + $_.CategoryInfo);" ^
    "    if ($_.InvocationInfo) {" ^
    "        Write-Output ('Command: ' + $_.InvocationInfo.MyCommand);" ^
    "        Write-Output ('Position: ' + $_.InvocationInfo.PositionMessage);" ^
    "    };" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

set "RestorePointRC=!ERRORLEVEL!"
goto :PrepareRollbackProtectionCheckpointDone

:PrepareRollbackProtectionLaunch
REM Fix9: the restore point is created in the background while the read-only
REM original-state capture runs. :PrepareRollbackProtectionFinish waits for it
REM before any setting is changed.
set "TBOK_RP_OUT=%TEMP%\TBOK-RestorePoint-%RANDOM%%RANDOM%.log"
set "TBOK_RP_RCFILE=!TBOK_RP_OUT!.rc"
if exist "!TBOK_RP_RCFILE!" del /q "!TBOK_RP_RCFILE!" >nul 2>&1
start "" /b "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ProgressPreference='SilentlyContinue';$rc=1;$out=@();try{Checkpoint-Computer -Description $env:TBOK_RESTORE_DESCRIPTION -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction SilentlyContinue -WarningVariable cpw;$out+='Restore point command completed successfully.';$rc=0}catch{$out+=('ERROR: '+$_.Exception.Message);$out+=('Exception type: '+$_.Exception.GetType().FullName);$out+=('Fully qualified error: '+$_.FullyQualifiedErrorId)};foreach($w in @($cpw)){if($w){$out+=('WARNING: '+$w)}};try{$out|Set-Content -LiteralPath $env:TBOK_RP_OUT}catch{};[string]$rc|Set-Content -LiteralPath ($env:TBOK_RP_RCFILE+'.tmp');Move-Item -LiteralPath ($env:TBOK_RP_RCFILE+'.tmp') -Destination $env:TBOK_RP_RCFILE -Force"
set "TBOK_RP_PENDING=1"
exit /b 9

:PrepareRollbackProtectionFinish
REM Waits up to 30 minutes for the background restore point, one second at a time.
call :Status "      Finishing the System Restore point..."
for /l %%W in (1,1,1800) do if not exist "!TBOK_RP_RCFILE!" "%SystemRoot%\System32\PING.EXE" -n 2 127.0.0.1 >nul
set "RestorePointRC=1"
if exist "!TBOK_RP_RCFILE!" set /p "RestorePointRC="<"!TBOK_RP_RCFILE!"
if exist "!TBOK_RP_OUT!" type "!TBOK_RP_OUT!" >>"%LOGFILE%"
if not exist "!TBOK_RP_RCFILE!" call :LOG WARNING: The restore point did not finish within 30 minutes.
if exist "!TBOK_RP_OUT!" del /q "!TBOK_RP_OUT!" >nul 2>&1
if exist "!TBOK_RP_RCFILE!" del /q "!TBOK_RP_RCFILE!" >nul 2>&1
if not "!RestorePointRC!"=="0" set "RestorePointRC=1"
set "TBOK_RP_PENDING="
set "TBOK_RP_OUT="
set "TBOK_RP_RCFILE="

:PrepareRollbackProtectionCheckpointDone
if "!RestorePointRC!"=="0" call :RecordOriginalTBOKRestorePoint
if not "!RestorePointRC!"=="0" call :LogRestorePointDiagnostics

:RestorePointAttemptComplete
if "!TBOK_COMSYSAPP_WAS_RUNNING!"=="0" (
    "%SystemRoot%\System32\sc.exe" query COMSysApp 2>nul | findstr /R /C:"STATE *: *4 " >nul
    if not errorlevel 1 (
        net.exe stop COMSysApp >nul 2>&1
        if errorlevel 1 (
            call :LOG WARNING: COMSysApp was stopped before rollback preparation but could not be returned to the stopped state.
        ) else (
            call :LOG Restored COMSysApp to its pre-run stopped state.
        )
    )
)
set "TBOK_COMSYSAPP_WAS_RUNNING="
if exist "!TBOK_RESTORE_SERVICE_STATE!" powershell.exe -NoLogo -NoProfile -NonInteractive -Command "$items=Import-Clixml -LiteralPath $env:TBOK_RESTORE_SERVICE_STATE;foreach($i in $items){$m=switch($i.StartMode){'Auto'{'auto'}'Manual'{'demand'}'Disabled'{'disabled'}default{'demand'}};& sc.exe config $i.Name start= $m|Out-Null;if($i.State-eq'Running'){Start-Service $i.Name -ErrorAction SilentlyContinue}else{Stop-Service $i.Name -Force -ErrorAction SilentlyContinue}}" >>"%LOGFILE%" 2>&1
if exist "!TBOK_RESTORE_SERVICE_STATE!" del /q "!TBOK_RESTORE_SERVICE_STATE!" >nul 2>&1
set "TBOK_RESTORE_SERVICE_STATE="

call :RestorePointFrequency
set "RestoreFrequencyRC=!ERRORLEVEL!"

if not "!RestoreFrequencyRC!"=="0" (
    call :LOG WARNING: Restore-point creation frequency cleanup did not complete successfully.
)
if "!RestorePointRC!"=="0" (
    set "TBOK_RESTORE_POINT_FAILED=0"
    call :Status "      Restore point created."
    exit /b 0
)
set "TBOK_RESTORE_POINT_FAILED=1"
call :LOG WARNING: Could not create a restore point.
call :LOG INFOGREEN: The generated TBOK Undo Script will provide precise rollback for supported changes.
call :LOG NOTICE: New - broad registry exports are no longer created by this revision.
exit /b 1
:: Unreachable legacy broad registry-export fallback removed in r12c.

:FindTodaysTbokRestorePoint
:: Returns 0 when a TBOK restore point was created today; otherwise 1.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "try{$d=(Get-Date).Date;$r=@(Get-ComputerRestorePoint -ErrorAction Stop|Where-Object{([string]$_.Description) -like '*TBOK*' -and $_.ConvertToDateTime($_.CreationTime) -ge $d}|Sort-Object SequenceNumber -Descending);if($r.Count){Write-Output ('Existing TBOK restore point '+$r[0].SequenceNumber+': '+$r[0].Description);exit 0};exit 1}catch{exit 1}" >>"%LOGFILE%" 2>&1
exit /b %ERRORLEVEL%

:ComputeBaselineStamp
:: Fix11: the stamp is the TBOK version plus the sizes of the append-only baseline
:: files. Any new capture, Tools change or history entry changes it.
setlocal EnableExtensions EnableDelayedExpansion
set "BS=%VERSION%"
for %%F in ("%ProgramData%\TBOK\Rollback\Baseline\OriginalState\manifest.jsonl" "%ProgramData%\TBOK\Rollback\Baseline\OriginalState\captured.index" "%ProgramData%\TBOK\Rollback\Baseline\OriginalState\extended-state.clixml" "%ProgramData%\TBOK\Undo\Original\operations.history") do if exist "%%~fF" (set "BS=!BS!_%%~zF") else (set "BS=!BS!_none")
endlocal & set "TBOK_BSTAMP=%BS%"
exit /b 0

:BaselineIsCurrent
:: Returns 0 when nothing was captured since the Undo package was last built.
call :PendingCaptureJournalHasData
if not errorlevel 1 exit /b 1
setlocal EnableExtensions DisableDelayedExpansion
set "BU=%ProgramData%\TBOK\Undo\Original"
set "BB=%ProgramData%\TBOK\Rollback\Baseline\OriginalState"
if not exist "%BU%\TBOK-Undo-Original.cmd" (endlocal&exit /b 1)
if not exist "%BU%\TBOK-Undo-Original.sha256" (endlocal&exit /b 1)
if not exist "%BU%\TBOK-Undo-Original.meta" (endlocal&exit /b 1)
if not exist "%BB%\baseline.stamp" (endlocal&exit /b 1)
"%SystemRoot%\System32\findstr.exe" /B /C:"UndoScopes=" "%BU%\TBOK-Undo-Original.meta" >nul 2>&1
if errorlevel 1 (endlocal&exit /b 1)
set "BS_SAVED="
set /p "BS_SAVED="<"%BB%\baseline.stamp"
endlocal & set "TBOK_BSTAMP_SAVED=%BS_SAVED%"
call :ComputeBaselineStamp
if not "%TBOK_BSTAMP_SAVED%"=="%TBOK_BSTAMP%" (set "TBOK_BSTAMP_SAVED="&exit /b 1)
set "TBOK_BSTAMP_SAVED="
exit /b 0

:FinalizeUndoBaseline
:: Fix20: saves pending captures, records the operation, and rebuilds the Undo
:: package only when the saved baseline actually changed.
:: Usage: call :FinalizeUndoBaseline "OPTIMIZE|GAMING" "operation failed flag"
set "FB_RC=0"
set "FB_SAVED="
call :PendingCaptureJournalHasData
if not errorlevel 1 (
    call :Status "      Saving captured original values..."
    call :UpdateManifestIntegrity
    if errorlevel 1 (
        call :LOG ERROR: Captured original values could not be saved.
        set "FB_RC=1"
        goto :FinalizeUndoBaselineEnd
    )
    set "FB_SAVED=1"
)
if not "%~2"=="1" (
    call :RecordUndoOperation "%~1|SUCCESS"
    if errorlevel 1 (
        call :LOG ERROR: %~1 operation history could not be recorded.
        set "FB_RC=1"
    )
)
call :BaselineIsCurrent
if not errorlevel 1 (
    call :Status "      No new original values were captured. The Undo package is already current."
    goto :FinalizeUndoBaselineEnd
)
if not defined FB_SAVED (
    call :UpdateManifestIntegrity
    if errorlevel 1 (
        call :LOG ERROR: Baseline integrity metadata could not be refreshed.
        set "FB_RC=1"
        goto :FinalizeUndoBaselineEnd
    )
)
call :Status "      Building the machine-specific Undo package..."
call :BuildGeneratedUndoPackage
if errorlevel 1 (
    call :LOG ERROR: Generated original-state Undo package could not be committed.
    set "FB_RC=1"
) else (
    call :WriteBaselineStamp
)
:FinalizeUndoBaselineEnd
set "FB_SAVED="
exit /b %FB_RC%

:WriteBaselineStamp
call :ComputeBaselineStamp
>"%ProgramData%\TBOK\Rollback\Baseline\OriginalState\baseline.stamp" echo(%TBOK_BSTAMP%
exit /b 0

:LogRestorePointDiagnostics
REM Fix11: records why Windows refused to create a restore point.
call :LOG Restore point diagnostics follow: service start modes and System Restore settings.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "foreach($n in @('VSS','swprv','COMSysApp','EventSystem','RpcSs','Winmgmt','SDRSVC','Schedule','CryptSvc','TrustedInstaller')){$v=Get-CimInstance Win32_Service -Filter ('Name='''+$n+'''') -ErrorAction SilentlyContinue;if($v){Write-Output ('RP-DIAG service '+$n+': StartMode='+$v.StartMode+' State='+$v.State)}else{Write-Output ('RP-DIAG service '+$n+': not installed')}};foreach($k in @('HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore','HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore')){if(Test-Path $k){$p=Get-ItemProperty $k;foreach($q in @('DisableSR','DisableConfig','RPSessionInterval','SystemRestorePointCreationFrequency')){if($null -ne $p.$q){Write-Output ('RP-DIAG '+$k+' '+$q+'='+$p.$q)}}}else{Write-Output ('RP-DIAG '+$k+': not present')}};try{$c=Get-CimInstance -Namespace root/default -ClassName SystemRestoreConfig -ErrorAction Stop;Write-Output ('RP-DIAG SystemRestoreConfig RPSessionInterval='+$c.RPSessionInterval)}catch{Write-Output ('RP-DIAG SystemRestoreConfig query failed: '+$_.Exception.Message)};try{$t=(& (Join-Path $env:SystemRoot 'System32\vssadmin.exe') list providers 2>&1|Out-String);Write-Output ('RP-DIAG VSS providers: '+(($t -replace '\s+',' ').Trim()))}catch{}" >>"%LOGFILE%" 2>&1
call :LOG NOTICE: Review the RP-DIAG lines above. A service with StartMode=Disabled or DisableSR=1 blocks restore points.
exit /b 0

:ProcessDefaultProfile
setlocal EnableExtensions DisableDelayedExpansion
set "DefaultPath=%SystemDrive%\Users\Default\NTUSER.DAT"
set "DefaultRoot=HKU\TBOKDefaultProfile"
if not exist "%DefaultPath%" (call :LOG WARNING: Default profile NTUSER.DAT was not found.&endlocal&exit /b 1)
"%SystemRoot%\System32\reg.exe" query "%DefaultRoot%" >nul 2>&1
if not errorlevel 1 "%SystemRoot%\System32\reg.exe" unload "%DefaultRoot%" >nul 2>&1
"%SystemRoot%\System32\reg.exe" load "%DefaultRoot%" "%DefaultPath%" >nul 2>&1
if errorlevel 1 (call :LOG ERROR: Failed to load the Default profile.&endlocal&exit /b 1)
set "TBOK_CAPTURE_MOUNT_ROOT=%DefaultRoot%"
set "TBOK_CAPTURE_PROFILE_PATH=%SystemDrive%\Users\Default"
set "TBOK_CAPTURE_HIVE_FILE=%DefaultPath%"
set "TBOK_CAPTURE_HIVE_TYPE=NTUSER"
call :RecordOfflineHiveIdentity "%DefaultRoot%" "DEFAULT" "%SystemDrive%\Users\Default" "%DefaultPath%" "NTUSER"
if errorlevel 1 (call :LOG ERROR: Default-profile identity capture failed; no settings were changed.&"%SystemRoot%\System32\reg.exe" unload "%DefaultRoot%" >nul 2>&1&endlocal&exit /b 1)
call :ResetProfileCounters
set "TBOK_PROFILE_SUMMARY_MODE=1"
call :ApplySettings "%DefaultRoot%"
set "DefaultSettingsRC=%ERRORLEVEL%"
set "TBOK_PROFILE_SUMMARY_MODE="
call :LOG PROFILE SUMMARY: Default profile
call :LOG Applied=%TBOK_PROFILE_APPLIED% Already Matched=%TBOK_PROFILE_SKIPPED% Failed=%TBOK_PROFILE_FAILED%
"%SystemRoot%\System32\reg.exe" unload "%DefaultRoot%" >nul 2>&1
set "DefaultUnloadRC=%ERRORLEVEL%"
set "TBOK_CAPTURE_MOUNT_ROOT="&set "TBOK_CAPTURE_PROFILE_PATH="&set "TBOK_CAPTURE_HIVE_FILE="&set "TBOK_CAPTURE_HIVE_TYPE="
if not "%DefaultUnloadRC%"=="0" (call :LOG ERROR: Failed to unload the Default profile hive.&endlocal&exit /b 1)
if not "%DefaultSettingsRC%"=="0" (endlocal&exit /b 1)
call :LOG Default profile updated through a profile-specific selective transaction.
endlocal&exit /b 0

:ProcessInstalledAppxPattern
setlocal DisableDelayedExpansion

set "AppxPattern=%~1"
set "AppxLabel=%~2"
call :Status "      Checking installed %~2 packages..."

call :RemoveAppxPattern "%AppxPattern%" "%AppxLabel%"
set "AppxResult=%ERRORLEVEL%"

if "%AppxResult%"=="0" (
    endlocal
    exit /b 0
)
if "%AppxResult%"=="2" (
    endlocal
    call :LOG NOTICE: All-user enumeration was unavailable for %~2.
    call :LOG NOTICE: Per-profile SID enumeration and removal completed successfully.
    exit /b 0
)
if "%AppxResult%"=="3" (
    endlocal
    call :LOG ERROR: RemoveAppxPattern was called incorrectly for %~2.
    exit /b 3
)
endlocal
call :LOG WARNING: Installed package processing failed for %~2.
exit /b 1

:ProcessOfflineProfile
setlocal EnableExtensions DisableDelayedExpansion
set "PROFILE_PATH=%~1"
set "PROFILE_NAME=%~2"
for %%S in ("Public" "Default" "Default User" "All Users") do if /I "%PROFILE_NAME%"=="%%~S" (endlocal&exit /b 2)
if not exist "%PROFILE_PATH%\NTUSER.DAT" (endlocal&exit /b 2)
call :IsServiceProfile "%PROFILE_NAME%" "%PROFILE_PATH%"
if "%ERRORLEVEL%"=="0" (endlocal&exit /b 2)
call :IsProfileHiveLoaded "%PROFILE_PATH%"
if "%ERRORLEVEL%"=="0" (endlocal&exit /b 2)
for /f "usebackq delims=" %%M in (`powershell.exe -NoLogo -NoProfile -NonInteractive -Command "$p=$env:PROFILE_PATH.ToUpperInvariant();$h=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($p))).Replace('-','').Substring(0,16);'TBOKProfile_'+$h"`) do set "PROFILE_MOUNT=%%M"
if not defined PROFILE_MOUNT (call :LOG ERROR: Could not derive a durable mount identity for %PROFILE_PATH%.&endlocal&exit /b 1)
set "PROFILE_ROOT=HKU\%PROFILE_MOUNT%"
call :Status "      Processing profile: %PROFILE_NAME%..."
"%SystemRoot%\System32\reg.exe" query "%PROFILE_ROOT%" >nul 2>&1
if not errorlevel 1 "%SystemRoot%\System32\reg.exe" unload "%PROFILE_ROOT%" >nul 2>&1
"%SystemRoot%\System32\reg.exe" load "%PROFILE_ROOT%" "%PROFILE_PATH%\NTUSER.DAT" >nul 2>&1
if errorlevel 1 (call :LOG ERROR: Failed to load %PROFILE_PATH%\NTUSER.DAT.&endlocal&exit /b 1)
set "TBOK_CAPTURE_MOUNT_ROOT=%PROFILE_ROOT%"
set "TBOK_CAPTURE_PROFILE_PATH=%PROFILE_PATH%"
set "TBOK_CAPTURE_HIVE_FILE=%PROFILE_PATH%\NTUSER.DAT"
set "TBOK_CAPTURE_HIVE_TYPE=NTUSER"
call :RecordOfflineHiveIdentity "%PROFILE_ROOT%" "" "%PROFILE_PATH%" "%PROFILE_PATH%\NTUSER.DAT" "NTUSER"
if errorlevel 1 (call :LOG ERROR: Offline hive identity capture failed; no profile settings were changed.&"%SystemRoot%\System32\reg.exe" unload "%PROFILE_ROOT%" >nul 2>&1&endlocal&exit /b 1)
call :ResetProfileCounters
set "TBOK_PROFILE_SUMMARY_MODE=1"
set "TBOK_PROFILE_CAPTURE_ONLY=1"
call :ApplySettings "%PROFILE_ROOT%"
set "ProfileCaptureRC=%ERRORLEVEL%"
set "TBOK_PROFILE_CAPTURE_ONLY="
if not "%ProfileCaptureRC%"=="0" (call :LOG ERROR: Selective profile pre-capture failed; no profile settings were changed.&"%SystemRoot%\System32\reg.exe" unload "%PROFILE_ROOT%" >nul 2>&1&endlocal&exit /b 1)
call :ResetProfileCounters
call :ApplySettings "%PROFILE_ROOT%"
set "ProfileSettingsRC=%ERRORLEVEL%"
set "TBOK_PROFILE_SUMMARY_MODE="
call :LOG PROFILE SUMMARY: %PROFILE_PATH%
call :LOG Applied=%TBOK_PROFILE_APPLIED% Already Matched=%TBOK_PROFILE_SKIPPED% Failed=%TBOK_PROFILE_FAILED%
"%SystemRoot%\System32\reg.exe" unload "%PROFILE_ROOT%" >nul 2>&1
set "ProfileUnloadRC=%ERRORLEVEL%"
set "TBOK_CAPTURE_MOUNT_ROOT="&set "TBOK_CAPTURE_PROFILE_PATH="&set "TBOK_CAPTURE_HIVE_FILE="&set "TBOK_CAPTURE_HIVE_TYPE="
if not "%ProfileUnloadRC%"=="0" (call :LOG ERROR: Failed to unload %PROFILE_ROOT%.&endlocal&exit /b 1)
if not "%ProfileSettingsRC%"=="0" (endlocal&exit /b 1)
call :LOG Successfully processed %PROFILE_PATH% with a profile-specific selective transaction.
endlocal & (
  set "TBOK_LAST_PROFILE_APPLIED=%TBOK_PROFILE_APPLIED%"
  set "TBOK_LAST_PROFILE_SKIPPED=%TBOK_PROFILE_SKIPPED%"
  set "TBOK_LAST_PROFILE_FAILED=%TBOK_PROFILE_FAILED%"
  exit /b 0
)

:ProcessProvisionedAppxPattern
setlocal DisableDelayedExpansion
call :Status "      Checking provisioned %~2 packages..."

call :RemoveProvisionedAppxPattern "%~1" "%~2"
set "ProvisionedResult=%ERRORLEVEL%"
if not "%ProvisionedResult%"=="0" (
    endlocal
    call :LOG WARNING: One or more provisioned %~2 packages could not be removed.
    exit /b 1
)
endlocal
exit /b 0

:RefreshMenuProfile
set "TBOK_ANALYSIS_PROGRESS_ACTIVE=1"

if not defined TBOK_SYSTEM_PROFILE_READY (
    call :GetSystemProfile
)

if defined TBOK_SYSTEM_PROFILE_READY (
    call :ResolveSystemPolicy
)
call :DetectWindowsInsiderState
set "TBOK_MENU_INSIDER_RC=!ERRORLEVEL!"
set "TBOK_MENU_INSIDER_RC="

set "TBOK_ANALYSIS_PROGRESS_ACTIVE="

if not defined TBOK_MEMORY_GB set "TBOK_MEMORY_GB=Unknown"
if not defined TBOK_DRIVETYPE set "TBOK_DRIVETYPE=UNKNOWN"
if not defined CHASSISTYPE set "CHASSISTYPE=Unknown"
if not defined TBOK_WINDOWS_INSIDER set "TBOK_WINDOWS_INSIDER=UNKNOWN"
if not defined TBOK_SYSMAIN_MODE set "TBOK_SYSMAIN_MODE=unchanged"
if not defined TBOK_MMAGENT_POLICY set "TBOK_MMAGENT_POLICY=Unchanged"
if not defined TBOK_PREFETCH_POLICY set "TBOK_PREFETCH_POLICY=Unchanged"
set "TBOK_PREFETCH_DISPLAY=Unchanged"
if "!TBOK_PREFETCH_POLICY!"=="0" set "TBOK_PREFETCH_DISPLAY=Disabled"
if "!TBOK_PREFETCH_POLICY!"=="2" set "TBOK_PREFETCH_DISPLAY=Boot Only"
if "!TBOK_PREFETCH_POLICY!"=="3" set "TBOK_PREFETCH_DISPLAY=Application + Boot"
if not defined TBOK_LOW_MEMORY_POLICY set "TBOK_LOW_MEMORY_POLICY=Unknown"
if not defined TBOK_HIBERNATION_POLICY set "TBOK_HIBERNATION_POLICY=Unchanged"
if not defined TBOK_PAGEFILE_POLICY set "TBOK_PAGEFILE_POLICY=Unchanged"
if not defined TBOK_POWERPLAN_POLICY set "TBOK_POWERPLAN_POLICY=Unchanged"
call :ShowAnalysisProgress 87 "Initializing optimization policy targets"
exit /b 0

:RemoveAppxPattern
:: Helper for installed Appx package removal.
:: Removes installed Appx packages matching a package name pattern.
::
:: Inventory modes:
::   TBOK_APPX_INVENTORY
::       All-user inventory created by Get-AppxPackage -AllUsers.
::       Format: Name|PackageFullName
::
::   TBOK_APPX_USER_INVENTORY
::       Per-profile inventory created once when -AllUsers enumeration
::       is unavailable.
::       Format: SID|Name|PackageFullName
::
:: Usage:
::   call :RemoveAppxPattern "PackagePattern" "Friendly description"
::
:: Return codes:
::   0 = All-user enumeration/removal completed successfully
::   1 = One or more package queries or removals failed
::   2 = Per-profile cached inventory/removal completed successfully
::   3 = Invalid argument

setlocal DisableDelayedExpansion

set "TBOK_APPX_PATTERN=%~1"
set "TBOK_APPX_LABEL=%~2"

if not defined TBOK_APPX_PATTERN (
    endlocal
    call :LOG ERROR: RemoveAppxPattern called without a package pattern.
    exit /b 3
)

if not defined TBOK_APPX_LABEL (
    set "TBOK_APPX_LABEL=%TBOK_APPX_PATTERN%"
)

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference = 'Stop';" ^
    "$pattern = $env:TBOK_APPX_PATTERN;" ^
    "$label = $env:TBOK_APPX_LABEL;" ^
    "function Add-TbokRemoved([string]$rk,[string]$rn,[string]$rf,[string]$rl){try{$lf=Join-Path $env:ProgramData 'TBOK\Rollback\Baseline\OriginalState\removed-appx.list';$rp=$rf.Split('_');$pfn=$rp[0]+'_'+$rp[$rp.Count-1];$key=$rk+'|'+$rn+'|';if((Test-Path -LiteralPath $lf) -and @(Get-Content -LiteralPath $lf | Where-Object { ([string]$_).StartsWith($key,[StringComparison]::OrdinalIgnoreCase) }).Count -gt 0){return};Add-Content -LiteralPath $lf -Value ($key+$rf+'|'+$pfn+'|'+$rl) -Encoding UTF8}catch{Write-Output ('WARNING: Removed package could not be recorded for Undo reinstall: '+$rf)}};" ^
    "$allUsersAvailable = ($env:TBOK_APPX_ALLUSERS_UNAVAILABLE -ne '1');" ^
    "$attempted = 0;" ^
    "$removed = 0;" ^
    "$failed = 0;" ^
    "$usedPerUserFallback = (-not $allUsersAvailable);" ^
    "" ^
    "if ($allUsersAvailable) {" ^
    "    try {" ^
    "        if ($env:TBOK_APPX_INVENTORY -and (Test-Path -LiteralPath $env:TBOK_APPX_INVENTORY -PathType Leaf)) {" ^
    "            Write-Output ('Using cached all-user Appx inventory for ' + $label + '.');" ^
    "            $packages = @(" ^
    "                Get-Content -LiteralPath $env:TBOK_APPX_INVENTORY -ErrorAction Stop |" ^
    "                    ForEach-Object {" ^
    "                        $parts = $_.Split('|', 2);" ^
    "                        if ($parts.Count -eq 2 -and $parts[0] -like $pattern) {" ^
    "                            [PSCustomObject]@{" ^
    "                                Name = $parts[0];" ^
    "                                PackageFullName = $parts[1]" ^
    "                            };" ^
    "                        };" ^
    "                    }" ^
    "            );" ^
    "        } else {" ^
    "            Write-Output ('Cached all-user Appx inventory is unavailable for ' + $label + '. Querying installed packages directly.');" ^
    "            $packages = @(Get-AppxPackage -AllUsers -Name $pattern -ErrorAction Stop);" ^
    "        };" ^
    "" ^
    "        if ($packages.Count -eq 0) {" ^
    "            Write-Output ('SKIPPED: No installed ' + $label + ' package was found in the all-user inventory.');" ^
    "        };" ^
    "" ^
    "        foreach ($package in $packages) {" ^
    "            $attempted++;" ^
    "            try {" ^
    "                Write-Output ('Removing installed package for all users: ' + $package.PackageFullName);" ^
    "                Remove-AppxPackage -Package $package.PackageFullName -AllUsers -ErrorAction Stop;" ^
    "                Write-Output ('SUCCESS: Removed installed package for all users: ' + $package.PackageFullName);" ^
    "                Add-TbokRemoved 'Installed' $package.Name $package.PackageFullName $label;" ^
    "                $removed++;" ^
    "            } catch {" ^
    "                Write-Output ('ERROR: Failed all-user removal of ' + $package.PackageFullName + ': ' + $_.Exception.Message);" ^
    "                $failed++;" ^
    "            };" ^
    "        };" ^
    "    } catch {" ^
    "        Write-Output ('ERROR: All-user installed-package processing failed for ' + $label + ': ' + $_.Exception.Message);" ^
    "        $failed++;" ^
    "    };" ^
    "} else {" ^
    "    Write-Output ('NOTICE: All-user Appx enumeration is unavailable for this session.');" ^
    "" ^
    "    if (-not $env:TBOK_APPX_USER_INVENTORY -or -not (Test-Path -LiteralPath $env:TBOK_APPX_USER_INVENTORY -PathType Leaf)) {" ^
    "        Write-Output ('ERROR: Cached per-profile Appx inventory is unavailable for ' + $label + '.');" ^
    "        $failed++;" ^
    "    } else {" ^
    "        try {" ^
    "            Write-Output ('Using cached per-profile Appx inventory for ' + $label + '.');" ^
    "" ^
    "            $packageRecords = @(" ^
    "                Get-Content -LiteralPath $env:TBOK_APPX_USER_INVENTORY -ErrorAction Stop |" ^
    "                    ForEach-Object {" ^
    "                        $parts = $_.Split('|', 3);" ^
    "                        if ($parts.Count -eq 3 -and $parts[1] -like $pattern) {" ^
    "                            [PSCustomObject]@{" ^
    "                                SID = $parts[0];" ^
    "                                Name = $parts[1];" ^
    "                                PackageFullName = $parts[2]" ^
    "                            };" ^
    "                        };" ^
    "                    }" ^
    "            );" ^
    "" ^
    "            if ($packageRecords.Count -eq 0) {" ^
    "                Write-Output ('SKIPPED: No installed ' + $label + ' package was found in the cached per-profile inventory.');" ^
    "            };" ^
    "" ^
    "            foreach ($record in $packageRecords) {" ^
    "                $attempted++;" ^
    "                try {" ^
    "                    Write-Output ('Removing ' + $record.PackageFullName + ' for SID ' + $record.SID + '.');" ^
    "                    Remove-AppxPackage -Package $record.PackageFullName -User $record.SID -ErrorAction Stop;" ^
    "                    Write-Output ('SUCCESS: Removed ' + $record.PackageFullName + ' for SID ' + $record.SID + '.');" ^
    "                    Add-TbokRemoved 'Installed' $record.Name $record.PackageFullName $label;" ^
    "                    $removed++;" ^
    "                } catch {" ^
    "                    Write-Output ('ERROR: Failed to remove ' + $record.PackageFullName + ' for SID ' + $record.SID + ': ' + $_.Exception.Message);" ^
    "                    $failed++;" ^
    "                };" ^
    "            };" ^
    "        } catch {" ^
    "            Write-Output ('ERROR: Cached per-profile package processing failed for ' + $label + ': ' + $_.Exception.Message);" ^
    "            $failed++;" ^
    "        };" ^
    "    };" ^
    "};" ^
    "" ^
    "Write-Output ('Installed ' + $label + ' removal summary:');" ^
    "Write-Output ('  Packages attempted: ' + $attempted);" ^
    "Write-Output ('  Packages removed: ' + $removed);" ^
    "Write-Output ('  Failures: ' + $failed);" ^
    "" ^
    "if ($failed -gt 0) {" ^
    "    exit 1;" ^
    "} elseif ($usedPerUserFallback) {" ^
    "    exit 2;" ^
    "} else {" ^
    "    exit 0;" ^
    "}" >>"%LOGFILE%" 2>&1

set "AppxRC=%ERRORLEVEL%"

endlocal & exit /b %AppxRC%

:RemoveProvisionedAppxPattern
:: Helper for provisioned AppX package removal.
::
:: Uses the cached online provisioned-package inventory when available.
:: Falls back to one direct query for the requested pattern if inventory
:: generation was unavailable.
::
:: Inventory format:
::   DisplayName|PackageName
::
:: Return codes:
::   0 = Processing completed successfully
::   1 = One or more queries or removals failed
::   2 = Invalid argument

setlocal DisableDelayedExpansion

set "TBOK_PROVISIONED_PATTERN=%~1"
set "TBOK_PROVISIONED_LABEL=%~2"

if not defined TBOK_PROVISIONED_PATTERN (
    endlocal
    call :LOG ERROR: RemoveProvisionedAppxPattern called without a package pattern.
    exit /b 2
)

if not defined TBOK_PROVISIONED_LABEL (
    set "TBOK_PROVISIONED_LABEL=%TBOK_PROVISIONED_PATTERN%"
)

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "$pattern=$env:TBOK_PROVISIONED_PATTERN;" ^
    "$label=$env:TBOK_PROVISIONED_LABEL;" ^
    "function Add-TbokRemoved([string]$rk,[string]$rn,[string]$rf,[string]$rl){try{$lf=Join-Path $env:ProgramData 'TBOK\Rollback\Baseline\OriginalState\removed-appx.list';$rp=$rf.Split('_');$pfn=$rp[0]+'_'+$rp[$rp.Count-1];$key=$rk+'|'+$rn+'|';if((Test-Path -LiteralPath $lf) -and @(Get-Content -LiteralPath $lf | Where-Object { ([string]$_).StartsWith($key,[StringComparison]::OrdinalIgnoreCase) }).Count -gt 0){return};Add-Content -LiteralPath $lf -Value ($key+$rf+'|'+$pfn+'|'+$rl) -Encoding UTF8}catch{Write-Output ('WARNING: Removed package could not be recorded for Undo reinstall: '+$rf)}};" ^
    "$inventory=$env:TBOK_PROVISIONED_APPX_INVENTORY;" ^
    "$failed=$false;" ^
    "$attempted=0;" ^
    "$removed=0;" ^
    "try {" ^
    "    if($inventory -and (Test-Path -LiteralPath $inventory -PathType Leaf)){" ^
    "        Write-Output ('Using cached provisioned AppX inventory for ' + $label + '.');" ^
    "        $packages=@(" ^
    "            Get-Content -LiteralPath $inventory -ErrorAction Stop |" ^
    "                ForEach-Object {" ^
    "                    $parts=$_.Split('|',2);" ^
    "                    if($parts.Count -eq 2 -and $parts[0] -like $pattern){" ^
    "                        [PSCustomObject]@{" ^
    "                            DisplayName=$parts[0];" ^
    "                            PackageName=$parts[1]" ^
    "                        };" ^
    "                    };" ^
    "                }" ^
    "        );" ^
    "    } else {" ^
    "        Write-Output ('NOTICE: Cached provisioned AppX inventory is unavailable for ' + $label + '.');" ^
    "        Write-Output 'NOTICE: Performing one direct provisioned-package query for this pattern.';" ^
    "        $packages=@(" ^
    "            Get-AppxProvisionedPackage -Online -ErrorAction Stop |" ^
    "                Where-Object { $_.DisplayName -like $pattern } |" ^
    "                ForEach-Object {" ^
    "                    [PSCustomObject]@{" ^
    "                        DisplayName=$_.DisplayName;" ^
    "                        PackageName=$_.PackageName" ^
    "                    };" ^
    "                }" ^
    "        );" ^
    "    };" ^
    "" ^
    "    if($packages.Count -eq 0){" ^
    "        Write-Output ('SKIPPED: No provisioned ' + $label + ' packages were found.');" ^
    "        exit 0;" ^
    "    };" ^
    "" ^
    "    foreach($package in $packages){" ^
    "        $attempted++;" ^
    "        try {" ^
    "            $livePackage=Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object PackageName -eq $package.PackageName | Select-Object -First 1;" ^
    "            if($null-eq$livePackage){Write-Output ('SKIPPED: Provisioned package is already absent: ' + $package.DisplayName);continue};" ^
    "            Write-Output ('Removing provisioned package: ' + $package.DisplayName + ' - ' + $package.PackageName);" ^
    "            Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop | Out-Null;" ^
    "            Write-Output ('SUCCESS: Removed provisioned package: ' + $package.DisplayName);" ^
    "            Add-TbokRemoved 'Provisioned' $package.DisplayName $package.PackageName $label;" ^
    "            $removed++;" ^
    "        } catch {" ^
    "            Write-Output ('ERROR: Failed to remove provisioned package ' + $package.DisplayName + ': ' + $_.Exception.Message);" ^
    "            $failed=$true;" ^
    "        };" ^
    "    };" ^
    "" ^
    "    Write-Output ('Provisioned ' + $label + ' removal summary:');" ^
    "    Write-Output ('  Packages attempted: ' + $attempted);" ^
    "    Write-Output ('  Packages removed: ' + $removed);" ^
    "    Write-Output ('  Failures: ' + $(if($failed){'1 or more'}else{'0'}));" ^
    "" ^
    "    if($failed){exit 1}else{exit 0};" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Provisioned-package processing failed for ' + $label + ': ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

set "ProvisionedAppxRC=%ERRORLEVEL%"

endlocal & exit /b %ProvisionedAppxRC%

:InitializeSelectiveStateManifest
setlocal EnableExtensions EnableDelayedExpansion
if not defined TBOK_STATE_ROOT set "TBOK_STATE_ROOT=%ProgramData%\TBOK\Rollback\Baseline\OriginalState"
if not defined TBOK_STATE_MANIFEST set "TBOK_STATE_MANIFEST=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\manifest.jsonl"
if not defined TBOK_STATE_INDEX set "TBOK_STATE_INDEX=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\captured.index"
if not exist "%TBOK_STATE_ROOT%" mkdir "%TBOK_STATE_ROOT%" >nul 2>&1
if not exist "%TBOK_STATE_ROOT%" (endlocal&call :LOG CRITICAL: Selective-state baseline directory could not be created.&exit /b 1)
if not exist "%TBOK_STATE_MANIFEST%" (
  set "TBOK_MANIFEST_ENV=%TBOK_STATE_MANIFEST%"
  "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$h=[ordered]@{Kind='Header';FormatVersion=2;ConflictPolicy='PreserveExternalChanges';ComputerName=$env:COMPUTERNAME;Created=(Get-Date).ToString('o');TBOKVersion=$env:VERSION};$h|ConvertTo-Json -Compress|Set-Content -LiteralPath $env:TBOK_MANIFEST_ENV -Encoding UTF8" >>"%LOGFILE%" 2>&1
  set "ManifestInitRC=%ERRORLEVEL%"
  set "TBOK_MANIFEST_ENV="
  if not "!ManifestInitRC!"=="0" (endlocal&call :LOG CRITICAL: Selective-state manifest could not be initialized.&exit /b 1)
)
if not exist "%TBOK_STATE_INDEX%" type nul >"%TBOK_STATE_INDEX%"
endlocal
exit /b 0

:UpdateManifestIntegrity
:: Perf3: pending native captures are committed before integrity hashing.
:: Perf3-Fix1: a failed commit (RC 1) stops here so integrity metadata is never
:: refreshed over an incomplete manifest. RC 3 (partially rejected) still hashes
:: the valid committed records and returns 3.
call :CommitPendingRegistryCaptures
set "TBOK_INTEGRITY_COMMIT_RC=%ERRORLEVEL%"
if "%TBOK_INTEGRITY_COMMIT_RC%"=="1" (set "TBOK_INTEGRITY_COMMIT_RC="&call :LOG ERROR: Integrity metadata was not refreshed because pending original-state captures could not be committed.&exit /b 1)
setlocal DisableDelayedExpansion
set "TBOK_INTEGRITY_ROOT=%ProgramData%\TBOK\Rollback\Baseline\OriginalState"
set "TBOK_INTEGRITY_FILE=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\integrity.json"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
 "$root=$env:TBOK_INTEGRITY_ROOT;$files=@('manifest.jsonl','captured.index','extended-state.clixml');$hashes=[ordered]@{};foreach($f in $files){$path=Join-Path $root $f;if(-not(Test-Path -LiteralPath $path -PathType Leaf)){throw ('Required baseline file is missing: '+$f)};$hashes[$f]=(Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash};[ordered]@{FormatVersion=2;ComputerName=$env:COMPUTERNAME;Updated=(Get-Date).ToString('o');Hashes=$hashes}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $env:TBOK_INTEGRITY_FILE -Encoding UTF8" >>"%LOGFILE%" 2>&1
set "IntegrityRC=%ERRORLEVEL%"
if "%IntegrityRC%"=="0" if not "%TBOK_INTEGRITY_COMMIT_RC%"=="0" set "IntegrityRC=%TBOK_INTEGRITY_COMMIT_RC%"
endlocal&set "TBOK_INTEGRITY_COMMIT_RC="&exit /b %IntegrityRC%

:ValidateManifestIntegrity
:: Perf3: commit captures left by an interrupted run before validation.
call :CommitPendingCapturesAndIntegrity
if errorlevel 1 call :LOG WARNING: Pending original-state captures were committed with errors before validation. Review the logfile.
setlocal DisableDelayedExpansion
set "TBOK_INTEGRITY_ROOT=%ProgramData%\TBOK\Rollback\Baseline\OriginalState"
set "TBOK_INTEGRITY_FILE=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\integrity.json"
if not exist "%TBOK_INTEGRITY_FILE%" (endlocal&exit /b 2)
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
 "$i=Get-Content -Raw $env:TBOK_INTEGRITY_FILE|ConvertFrom-Json;$required=@('manifest.jsonl','captured.index','extended-state.clixml');if($i.FormatVersion-ne2-or$i.ComputerName-ne$env:COMPUTERNAME){exit 2};foreach($name in $required){$property=$i.Hashes.PSObject.Properties[$name];$f=Join-Path $env:TBOK_INTEGRITY_ROOT $name;if(-not$property-or-not(Test-Path -LiteralPath $f -PathType Leaf)-or(Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash-ne$property.Value){exit 3}};exit 0" >>"%LOGFILE%" 2>&1
set "IntegrityRC=%ERRORLEVEL%"
endlocal&exit /b %IntegrityRC%

:CreatePreUndoSnapshot
setlocal DisableDelayedExpansion
for /f "delims=" %%T in ('powershell.exe -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "UndoStamp=%%T"
set "UndoDir=%ProgramData%\TBOK\Rollback\PreUndo\%UndoStamp%"
mkdir "%UndoDir%" >nul 2>&1
if not exist "%UndoDir%" (endlocal&exit /b 1)
"%SystemRoot%\System32\reg.exe" export HKLM "%UndoDir%\HKLM.reg" /y >nul 2>>"%LOGFILE%"
set "UndoHKLMRC=%ERRORLEVEL%"
"%SystemRoot%\System32\reg.exe" export HKCU "%UndoDir%\HKCU.reg" /y >nul 2>>"%LOGFILE%"
set "UndoHKCURC=%ERRORLEVEL%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "$o=[ordered]@{Captured=(Get-Date).ToString('o');ComputerName=$env:COMPUTERNAME;Services=@(Get-CimInstance Win32_Service|Select Name,StartMode,State);Tasks=@(Get-ScheduledTask|Select TaskPath,TaskName,State);ActivePower=(powercfg /getactivescheme|Out-String);Pagefile=@(Get-CimInstance Win32_PageFileSetting|Select Name,InitialSize,MaximumSize);MMAgent=try{Get-MMAgent}catch{$null};TCP=(netsh int tcp show global|Out-String)};$o|Export-Clixml -LiteralPath (Join-Path $env:UndoDir 'current-state.clixml') -Depth 6" >>"%LOGFILE%" 2>&1
set "UndoExtendedRC=%ERRORLEVEL%"
if not "%UndoHKLMRC%"=="0" (endlocal&call :LOG ERROR: Pre-Undo HKLM export failed.&exit /b 1)
if not "%UndoHKCURC%"=="0" (endlocal&call :LOG ERROR: Pre-Undo HKCU export failed.&exit /b 1)
if not "%UndoExtendedRC%"=="0" (endlocal&call :LOG ERROR: Pre-Undo extended-state reference capture failed.&exit /b 1)
for %%F in ("%UndoDir%\HKLM.reg") do if %%~zF LEQ 64 (endlocal&call :LOG ERROR: Pre-Undo HKLM export is missing or empty.&exit /b 1)
for %%F in ("%UndoDir%\HKCU.reg") do if %%~zF LEQ 64 (endlocal&call :LOG ERROR: Pre-Undo HKCU export is missing or empty.&exit /b 1)
endlocal&exit /b 0

:VerifySelectiveRestore
setlocal DisableDelayedExpansion
set "VerifyManifest=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\manifest.jsonl"
if not exist "%VerifyManifest%" (endlocal&exit /b 1)
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$prefix='::TBOK-VERIFY-RESTORE-PS::';$payload=foreach($line in [IO.File]::ReadLines($env:TBOK_SCRIPT_PATH)){if($line.StartsWith($prefix,[StringComparison]::Ordinal)){$line.Substring($prefix.Length)}};if(-not$payload){throw'Embedded TBOK-VERIFY-RESTORE-PS payload was not found.'};& ([ScriptBlock]::Create(($payload-join[Environment]::NewLine)));if($null-eq$global:LASTEXITCODE){exit 0}else{exit [int]$global:LASTEXITCODE}" >>"%LOGFILE%" 2>&1
set "VerifyRC=%ERRORLEVEL%"
endlocal&exit /b %VerifyRC%

:CaptureExtendedOriginalState
:: Capture non-registry state once before the first consequential TBOK run.
setlocal EnableExtensions EnableDelayedExpansion
call :InitializeSelectiveStateManifest
if errorlevel 1 (endlocal&exit /b 1)
set "TBOK_EXTENDED_STATE=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\extended-state.clixml"
if exist "%TBOK_EXTENDED_STATE%" (
  set "TBOK_EXTENDED_STATE_ENV=%TBOK_EXTENDED_STATE%"
  "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "try{$s=Import-Clixml -LiteralPath $env:TBOK_EXTENDED_STATE_ENV -ErrorAction Stop;if($s.FormatVersion -ne 2 -or $s.ComputerName -ne $env:COMPUTERNAME){exit 2};exit 0}catch{exit 1}" >nul 2>&1
  set "ExistingExtendedRC=%ERRORLEVEL%"
  set "TBOK_EXTENDED_STATE_ENV="
  if "!ExistingExtendedRC!"=="0" (endlocal&exit /b 0)
  call :LOG WARNING: Existing extended-state baseline is invalid and will be recaptured before changes are allowed.
  del /q "%TBOK_EXTENDED_STATE%" >nul 2>&1
)
set "TBOK_EXTENDED_STATE_ENV=%TBOK_EXTENDED_STATE%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
 "$ErrorActionPreference='Stop';$state=[ordered]@{FormatVersion=2;ComputerName=$env:COMPUTERNAME;Captured=(Get-Date).ToString('o')};" ^
 "$bcd=@{};foreach($element in @('bootmenupolicy','useplatformclock')){$text=(& bcdedit.exe /enum '{default}' 2>$null|Out-String);$m=[regex]::Match($text,'(?im)^'+[regex]::Escape($element)+'\s+(.+)$');$bcd[$element]=[ordered]@{Existed=$m.Success;Value=if($m.Success){$m.Groups[1].Value.Trim()}else{$null}}};$state.BCD=$bcd;" ^
 "$active=powercfg.exe /getactivescheme 2>$null|Out-String;$gm=[regex]::Match($active,'[0-9a-fA-F-]{36}');$state.ActivePowerScheme=if($gm.Success){$gm.Value}else{$null};" ^
 "$state.PowerSchemes=@(powercfg.exe /list 2>$null|Select-String '[0-9a-fA-F-]{36}'|%%{[regex]::Match($_.Line,'[0-9a-fA-F-]{36}').Value});" ^
 "$state.TBOKCreatedPowerSchemes=@();$state.PowerAttributes=@(Get-ChildItem 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Power\PowerSettings' -Recurse -ErrorAction SilentlyContinue|ForEach-Object{try{$v=Get-ItemPropertyValue $_.PSPath Attributes -ErrorAction Stop;[ordered]@{Path=$_.Name;Attributes=[uint32]$v}}catch{}});$state.PowerSettings=@();foreach($spec in @(@('SUB_PROCESSOR','PERFBOOSTMODE'),@('SUB_PROCESSOR','CPMINCORES'))){$q=powercfg.exe /qh SCHEME_CURRENT $spec[0] $spec[1] 2>$null|Out-String;$ix=@([regex]::Matches($q,'(?m):\s*0x([0-9a-fA-F]+)\s*$'));$ac=$null;$dc=$null;if($ix.Count-ge2){$ac=[Convert]::ToUInt32($ix[$ix.Count-2].Groups[1].Value,16);$dc=[Convert]::ToUInt32($ix[$ix.Count-1].Groups[1].Value,16)};$state.PowerSettings+=,[ordered]@{Scheme='SCHEME_CURRENT';Subgroup=$spec[0];Setting=$spec[1];AC=$ac;DC=$dc}};" ^
 "$cs=Get-CimInstance Win32_ComputerSystem;$state.Pagefile=[ordered]@{AutomaticManagedPagefile=[bool]$cs.AutomaticManagedPagefile;Entries=@(Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue|Select-Object Name,InitialSize,MaximumSize)};" ^
 "$state.Hibernation=[ordered]@{HiberfilPresent=(Test-Path ($env:SystemDrive+'\hiberfil.sys'));HiberbootEnabled=try{Get-ItemPropertyValue 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Power' HiberbootEnabled -ErrorAction Stop}catch{$null}};" ^
 "$mma=try{Get-MMAgent -ErrorAction Stop}catch{$null};$state.MMAgent=if($mma){[ordered]@{MemoryCompression=$mma.MemoryCompression;PageCombining=$mma.PageCombining;ApplicationLaunchPrefetching=$mma.ApplicationLaunchPrefetching;ApplicationPreLaunch=$mma.ApplicationPreLaunch;OperationAPI=if($mma.PSObject.Properties['OperationAPI']){$mma.OperationAPI}else{$null}}}else{$null};" ^
 "$tcp=(netsh int tcp show global|Out-String);$getTcp={param($label)$m=[regex]::Match($tcp,'(?im)^\s*'+[regex]::Escape($label)+'\s*:\s*(.+)$');if($m.Success){$m.Groups[1].Value.Trim()}else{$null}};$state.Network=[ordered]@{TCPGlobal=$tcp;AutoTuning=(& $getTcp 'Receive Window Auto-Tuning Level');RSS=(& $getTcp 'Receive-Side Scaling State');ECN=(& $getTcp 'ECN Capability');Timestamps=(& $getTcp 'RFC 1323 Timestamps');Adapters=@(Get-NetAdapter -ErrorAction SilentlyContinue|%%{$n=$_.Name;[ordered]@{Name=$n;Rss=try{(Get-NetAdapterRss -Name $n -ErrorAction Stop).Enabled}catch{$null}}})};" ^
 "$appxInstalled=@();$appxProvisioned=@();$appxInstalledAvailable=$true;$appxProvisionedAvailable=$true;$appxInstalledScope='AllUsers';$appxErrors=[Collections.Generic.List[string]]::new();try{$appxInstalled=@(Get-AppxPackage -AllUsers -ErrorAction Stop|Select-Object Name,PackageFullName,PackageFamilyName,InstallLocation)}catch{$appxErrors.Add('All-users installed AppX inventory unavailable: '+$_.Exception.Message);try{$appxInstalled=@(Get-AppxPackage -ErrorAction Stop|Select-Object Name,PackageFullName,PackageFamilyName,InstallLocation);$appxInstalledScope='ExecutionContext';$appxErrors.Add('Installed AppX inventory was limited to the remote execution context.')}catch{$appxInstalledAvailable=$false;$appxInstalledScope='Unavailable';$appxErrors.Add('Execution-context AppX inventory also failed: '+$_.Exception.Message)}};try{$appxProvisioned=@(Get-AppxProvisionedPackage -Online -ErrorAction Stop|Select-Object DisplayName,PackageName,InstallLocation)}catch{$appxProvisionedAvailable=$false;$appxErrors.Add('Provisioned AppX inventory unavailable: '+$_.Exception.Message)};$state.Appx=[ordered]@{InstalledAvailable=$appxInstalledAvailable;InstalledScope=$appxInstalledScope;ProvisionedAvailable=$appxProvisionedAvailable;Errors=@($appxErrors);Installed=$appxInstalled;Provisioned=$appxProvisioned};" ^
 "$state|Export-Clixml -LiteralPath $env:TBOK_EXTENDED_STATE_ENV -Depth 8 -Force;Write-Output ('NOTICE: Installed AppX baseline scope='+$appxInstalledScope);foreach($message in $appxErrors){Write-Output ('NOTICE: '+$message)};exit 0" >>"%LOGFILE%" 2>&1
set "ExtendedCaptureRC=%ERRORLEVEL%"
if "!ExtendedCaptureRC!"=="0" (
  "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "try{$s=Import-Clixml -LiteralPath $env:TBOK_EXTENDED_STATE_ENV -ErrorAction Stop;if($s.FormatVersion -ne 2 -or $s.ComputerName -ne $env:COMPUTERNAME){exit 2};exit 0}catch{exit 1}" >nul 2>&1
  set "ExtendedCaptureRC=!ERRORLEVEL!"
)
set "TBOK_EXTENDED_STATE_ENV="
if not "!ExtendedCaptureRC!"=="0" (
  if exist "%TBOK_EXTENDED_STATE%" del /q "%TBOK_EXTENDED_STATE%" >nul 2>&1
  endlocal&call :LOG CRITICAL: Extended original-state capture failed validation.&exit /b 1
)
endlocal
call :UpdateManifestIntegrity
if errorlevel 1 (call :LOG CRITICAL: Baseline integrity metadata could not be created.&exit /b 1)
call :LOG INFOGREEN: Extended original-state baseline captured. AppX inventory limitations, when present, are logged as NOTICE and do not block configuration rollback.
exit /b 0

:RestoreExtendedOriginalState
:: Fix8: each area runs and reports separately so the console shows progress.
setlocal EnableExtensions DisableDelayedExpansion
set "TBOK_EXTENDED_STATE=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\extended-state.clixml"
if not exist "%TBOK_EXTENDED_STATE%" (endlocal&exit /b 2)
set "TBOK_EXTENDED_STATE_ENV=%TBOK_EXTENDED_STATE%"
set "TBOK_EXT_FAILED=0"
if not defined TBOK_UNDO_SCOPE set "TBOK_UNDO_SCOPE=ALL"
call :LOG Restoring extended original TBOK-managed state.
call :RestoreExtendedPart "BCD" "Boot menu and boot timer settings" "BOTH"
call :RestoreExtendedPart "Power" "Power plan and power settings" "GAMING"
call :RestoreGamingPowerMode
if errorlevel 1 set "TBOK_EXT_FAILED=1"
call :RestoreExtendedPart "Pagefile" "Pagefile settings" "OPTIMIZE"
call :RestoreExtendedPart "Hibernation" "Hibernation" "OPTIMIZE"
call :RestoreExtendedPart "MMAgent" "Memory management - SysMain and MMAgent" "OPTIMIZE"
call :RestoreExtendedPart "Network" "Network - TCP autotuning and RSS" "OPTIMIZE"
call :RestoreExtendedPart "AppX" "AppX package registrations" "OPTIMIZE"
if "%TBOK_EXT_FAILED%"=="1" (endlocal&exit /b 1)
endlocal&exit /b 0

:RestoreExtendedPart
:: Usage: call :RestoreExtendedPart "Part" "Console label" "OPTIMIZE|GAMING|BOTH"
if /I not "%TBOK_UNDO_SCOPE%"=="ALL" if /I not "%~3"=="BOTH" if /I not "%~3"=="%TBOK_UNDO_SCOPE%" exit /b 0
call :Status "      %~2..."
set "TBOK_EXT_PART=%~1"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
 "$ErrorActionPreference='Continue';$s=Import-Clixml -LiteralPath $env:TBOK_EXTENDED_STATE_ENV;$failed=0;" ^
 "if($env:TBOK_EXT_PART -eq 'BCD'){$bcdOwner=@{bootmenupolicy='OPTIMIZE';useplatformclock='GAMING'};foreach($n in @('bootmenupolicy','useplatformclock')){if($env:TBOK_UNDO_SCOPE -ne 'ALL' -and $bcdOwner[$n] -ne $env:TBOK_UNDO_SCOPE){continue};try{$v=$s.BCD[$n];if($v.Existed){& bcdedit.exe /set '{default}' $n ([string]$v.Value)|Out-Null}else{& bcdedit.exe /deletevalue '{default}' $n 2>$null|Out-Null};Write-Output ('RESTORED BCD '+$n)}catch{Write-Output ('FAILED BCD '+$n+': '+$_.Exception.Message);$failed++}};}" ^
 "if($env:TBOK_EXT_PART -eq 'Power'){try{if($s.ActivePowerScheme){& powercfg.exe /setactive ([string]$s.ActivePowerScheme)|Out-Null};foreach($p in $s.PowerSettings){if($null-ne$p.AC){& powercfg.exe /setacvalueindex ([string]$p.Scheme) ([string]$p.Subgroup) ([string]$p.Setting) ([uint32]$p.AC)|Out-Null};if($null-ne$p.DC){& powercfg.exe /setdcvalueindex ([string]$p.Scheme) ([string]$p.Subgroup) ([string]$p.Setting) ([uint32]$p.DC)|Out-Null}};foreach($a in $s.PowerAttributes){$rp='Registry::'+([string]$a.Path -replace '^HKEY_LOCAL_MACHINE','HKEY_LOCAL_MACHINE');if(Test-Path $rp){Set-ItemProperty -LiteralPath $rp -Name Attributes -Type DWord -Value ([uint32]$a.Attributes) -ErrorAction SilentlyContinue}};Write-Output 'RESTORED Power settings and attributes'}catch{Write-Output ('FAILED Power: '+$_.Exception.Message);$failed++};}" ^
 "if($env:TBOK_EXT_PART -eq 'Pagefile'){try{$cs=Get-CimInstance Win32_ComputerSystem;Write-Output 'NOTICE: Pagefile restore is baseline-authoritative; externally changed pagefile state should be reviewed before Undo.';Set-CimInstance $cs -Property @{AutomaticManagedPagefile=[bool]$s.Pagefile.AutomaticManagedPagefile}|Out-Null;$current=@(Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue);foreach($c in $current){Remove-CimInstance $c -ErrorAction SilentlyContinue};foreach($e in $s.Pagefile.Entries){New-CimInstance Win32_PageFileSetting -Property @{Name=[string]$e.Name;InitialSize=[uint32]$e.InitialSize;MaximumSize=[uint32]$e.MaximumSize}|Out-Null};Write-Output 'RESTORED Pagefile'}catch{Write-Output ('FAILED Pagefile: '+$_.Exception.Message);$failed++};}" ^
 "if($env:TBOK_EXT_PART -eq 'Hibernation'){try{if($s.Hibernation.HiberfilPresent){& powercfg.exe /hibernate on|Out-Null}else{& powercfg.exe /hibernate off|Out-Null};Write-Output 'RESTORED Hibernation'}catch{Write-Output ('FAILED Hibernation: '+$_.Exception.Message);$failed++};}" ^
 "if($env:TBOK_EXT_PART -eq 'MMAgent'){try{if($s.MMAgent){foreach($q in @(@('MemoryCompression','MemoryCompression'),@('PageCombining','PageCombining'),@('ApplicationLaunchPrefetching','ApplicationLaunchPrefetching'),@('ApplicationPreLaunch','ApplicationPreLaunch'),@('OperationAPI','OperationAPI'))){$property=$s.MMAgent.PSObject.Properties[$q[0]];if($property -and $null-ne$property.Value){$enable=Get-Command Enable-MMAgent -ErrorAction Stop;$disable=Get-Command Disable-MMAgent -ErrorAction Stop;if($enable.Parameters.ContainsKey($q[1])-and$disable.Parameters.ContainsKey($q[1])){$arg=@{$q[1]=$true;ErrorAction='Stop'};if([bool]$property.Value){Enable-MMAgent @arg}else{Disable-MMAgent @arg}}else{Write-Output ('UNAVAILABLE MMAgent feature '+$q[1])}}}};Write-Output 'RESTORED MMAgent'}catch{Write-Output ('FAILED MMAgent: '+$_.Exception.Message);$failed++};}" ^
 "if($env:TBOK_EXT_PART -eq 'Network'){try{if($s.Network.AutoTuning){$map=@{'normal'='normal';'disabled'='disabled';'highlyrestricted'='highlyrestricted';'restricted'='restricted';'experimental'='experimental'};$k=([string]$s.Network.AutoTuning).Replace(' ','').ToLowerInvariant();if($map.ContainsKey($k)){& netsh int tcp set global autotuninglevel=$($map[$k])|Out-Null}};if($s.Network.RSS){$v=if(([string]$s.Network.RSS)-match 'enabled'){'enabled'}else{'disabled'};& netsh int tcp set global rss=$v|Out-Null};foreach($a in $s.Network.Adapters){if($null-ne$a.Rss){if([bool]$a.Rss){Enable-NetAdapterRss -Name ([string]$a.Name) -ErrorAction SilentlyContinue}else{Disable-NetAdapterRss -Name ([string]$a.Name) -ErrorAction SilentlyContinue}}};Write-Output 'RESTORED Network adapter RSS'}catch{Write-Output ('FAILED Network: '+$_.Exception.Message);$failed++};}" ^
 "if($env:TBOK_EXT_PART -eq 'AppX'){try{if($s.Appx.InstalledAvailable){foreach($a in $s.Appx.Installed){$present=if($s.Appx.InstalledScope-eq'AllUsers'){Get-AppxPackage -AllUsers -Name ([string]$a.Name) -ErrorAction SilentlyContinue}else{Get-AppxPackage -Name ([string]$a.Name) -ErrorAction SilentlyContinue};if(-not$present){if($a.InstallLocation){$m=Join-Path ([string]$a.InstallLocation) 'AppxManifest.xml';if(Test-Path $m){Add-AppxPackage -DisableDevelopmentMode -Register $m -ErrorAction SilentlyContinue}}}}}else{Write-Output 'UNAVAILABLE: Installed AppX baseline was not captured; System Restore may be required.'};if($s.Appx.ProvisionedAvailable){foreach($a in $s.Appx.Provisioned){if(-not(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue|Where-Object PackageName -eq $a.PackageName)){Write-Output ('NOTICE: Provisioned AppX payload is not retained by Windows; System Restore may be required for '+$a.PackageName)}}}else{Write-Output 'UNAVAILABLE: Provisioned AppX baseline was not captured; System Restore may be required.'};Write-Output 'RESTORED available AppX registrations and assessed captured package inventories'}catch{Write-Output ('FAILED AppX: '+$_.Exception.Message);$failed++};}" ^
 "Write-Output ('Extended restore failures='+$failed);if($failed){exit 1}else{exit 0}" >>"%LOGFILE%" 2>&1
if errorlevel 1 (
    set "TBOK_EXT_FAILED=1"
    call :Status "        FAILED - see the log for details."
)
set "TBOK_EXT_PART="
exit /b 0

:CommitPendingRegistryCaptures
:: Converts the pending capture journal to manifest records in one PowerShell
:: session. Return codes: 0 = committed or nothing pending; 1 = manifest/index
:: I/O failure (journal retained); 3 = one or more blocks could not be parsed
:: (valid records committed, journal preserved as pending-capture.rejected-*).
call :PendingCaptureJournalHasData
if errorlevel 1 exit /b 0
setlocal EnableExtensions DisableDelayedExpansion
set "CM_START=%TIME%"
call :InitializeSelectiveStateManifest
if errorlevel 1 (endlocal&exit /b 1)
set "TBOK_COMMIT_ROOT=%TBOK_STATE_ROOT%"
if not defined TBOK_COMMIT_ROOT set "TBOK_COMMIT_ROOT=%ProgramData%\TBOK\Rollback\Baseline\OriginalState"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$prefix='::TBOK-CAPTURE-COMMIT-PS::';$payload=foreach($line in [IO.File]::ReadLines($env:TBOK_SCRIPT_PATH)){if($line.StartsWith($prefix,[StringComparison]::Ordinal)){$line.Substring($prefix.Length)}};if(-not$payload){throw'Embedded TBOK-CAPTURE-COMMIT-PS payload was not found.'};& ([ScriptBlock]::Create(($payload-join[Environment]::NewLine)));if($null-eq$global:LASTEXITCODE){exit 0}else{exit [int]$global:LASTEXITCODE}" >>"%LOGFILE%" 2>&1
set "CommitRC=%ERRORLEVEL%"
if "%CommitRC%"=="3" (endlocal&call :LOG ERROR: One or more pending registry captures could not be parsed. Valid captures were committed; the rejected journal was preserved for review.&exit /b 3)
if not "%CommitRC%"=="0" (endlocal&call :LOG ERROR: Pending registry captures could not be committed. The journal was retained for the next run.&exit /b 1)
endlocal&exit /b 0

:CommitPendingCapturesAndIntegrity
:: Commits pending captures and refreshes integrity metadata only when a
:: pending journal exists. Returns the :UpdateManifestIntegrity result.
call :PendingCaptureJournalHasData
if errorlevel 1 exit /b 0
call :UpdateManifestIntegrity
exit /b

:CommitToolsCaptures
:: Tools actions capture originals through the shared registry helpers.
:: Commit them after each action; refresh integrity when a baseline exists.
call :PendingCaptureJournalHasData
if errorlevel 1 exit /b 0
if exist "%ProgramData%\TBOK\Rollback\Baseline\OriginalState\extended-state.clixml" (
    call :UpdateManifestIntegrity
) else (
    call :CommitPendingRegistryCaptures
)
if errorlevel 1 (
    call :LOG WARNING: Tools original-state capture commit reported an error. Review the logfile.
    echo WARNING: Original-state capture commit reported an error. Review the logfile.
)
exit /b 0

:RecordRegistryAppliedState
:: Perf3: applied-state recording is intentionally disabled. Undo restores the
:: locked original baseline unconditionally, so no applied-change inventory is
:: required. Existing AppliedRegistry records from earlier runs remain readable.
exit /b 0

:RecordOfflineHiveIdentity
:: Usage: call :RecordOfflineHiveIdentity "MountedRoot" "SID" "ProfilePath" "HiveFile" "HiveType"
setlocal DisableDelayedExpansion
call :InitializeSelectiveStateManifest
if errorlevel 1 (endlocal&exit /b 1)
set "TBOK_HIVE_MOUNT=%~1"
set "TBOK_HIVE_SID=%~2"
set "TBOK_HIVE_PROFILE=%~3"
set "TBOK_HIVE_FILE=%~4"
set "TBOK_HIVE_TYPE=%~5"
set "TBOK_HIVE_MANIFEST=%TBOK_STATE_MANIFEST%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$r=[ordered]@{Kind='OfflineHive';MountedRoot=$env:TBOK_HIVE_MOUNT;SID=$env:TBOK_HIVE_SID;ProfilePath=$env:TBOK_HIVE_PROFILE;HiveFile=$env:TBOK_HIVE_FILE;HiveType=$env:TBOK_HIVE_TYPE;Captured=(Get-Date).ToString('o')};$r|ConvertTo-Json -Compress|Add-Content $env:TBOK_HIVE_MANIFEST -Encoding UTF8" >>"%LOGFILE%" 2>&1
set "HiveRC=%ERRORLEVEL%"
endlocal&exit /b %HiveRC%

:RestoreSelectiveStateManifest
setlocal DisableDelayedExpansion
set "TBOK_RESTORE_MANIFEST=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\manifest.jsonl"
if not exist "%TBOK_RESTORE_MANIFEST%" (endlocal&exit /b 2)
set "TBOK_RESTORE_MANIFEST_ENV=%TBOK_RESTORE_MANIFEST%"
call :LOG Starting selective restoration of original TBOK-managed state.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
 "$ErrorActionPreference='Continue';$records=@(Get-Content -LiteralPath $env:TBOK_RESTORE_MANIFEST_ENV|%%{try{$_|ConvertFrom-Json}catch{}}|Where-Object Kind -ne 'Header');$applied=@{};foreach($a in $records|Where-Object Kind -eq 'AppliedRegistry'){$applied[$a.Identity]=$a};$failed=0;$conflicts=0;" ^
 "$regRecords=@($records|Where-Object Kind -eq 'Registry');[array]::Reverse($regRecords);foreach($r in $regRecords){try{$a=$applied[$r.Identity];if($a){$q=@('query',$r.Path);if($r.RegistryKind-eq'DEFAULT'){$q+='/ve'}elseif($r.RegistryKind-eq'VALUE'){$q+=@('/v',$r.Name)};if($r.View-eq'Registry64'){$q+='/reg:64'}elseif($r.View-eq'Registry32'){$q+='/reg:32'};& reg.exe @q 2>$null|Out-Null;$currentExists=$LASTEXITCODE-eq0;if($currentExists-ne[bool]$a.Existed){Write-Output('CONFLICT_PRESERVED Registry '+$r.Path+' '+$r.Name);$conflicts++;continue}};if($r.RegistryKind -eq 'KEY'){if(-not$r.Existed -and (Test-Path ('Registry::'+($r.Path -replace '^HKLM','HKEY_LOCAL_MACHINE' -replace '^HKCU','HKEY_CURRENT_USER' -replace '^HKU','HKEY_USERS')))){& reg.exe delete $r.Path /f $(if($r.View-eq'Registry64'){'/reg:64'}elseif($r.View-eq'Registry32'){'/reg:32'}else{$null})|Out-Null}}elseif($r.Existed){$rootName,$subPath=([string]$r.Path).Split('\\',2);$hive=switch -Regex($rootName){'^HKLM|HKEY_LOCAL_MACHINE$'{[Microsoft.Win32.RegistryHive]::LocalMachine}'^HKCU|HKEY_CURRENT_USER$'{[Microsoft.Win32.RegistryHive]::CurrentUser}'^HKU|HKEY_USERS$'{[Microsoft.Win32.RegistryHive]::Users}};$rv=if($r.View-eq'Registry32'){[Microsoft.Win32.RegistryView]::Registry32}elseif($r.View-eq'Registry64'){[Microsoft.Win32.RegistryView]::Registry64}else{[Microsoft.Win32.RegistryView]::Default};$base=[Microsoft.Win32.RegistryKey]::OpenBaseKey($hive,$rv);$key=$base.CreateSubKey($subPath);$target=if($r.RegistryKind-eq'DEFAULT'){''}else{[string]$r.Name};$kind=[Microsoft.Win32.RegistryValueKind]::$($r.Type);$value=switch([string]$r.DataEncoding){'Base64'{[Convert]::FromBase64String([string]$r.Data)}'StringArray'{[string[]]$r.Data}'UInt32'{[uint32]$r.Data}'UInt64'{[uint64]$r.Data}default{[string]$r.Data}};$key.SetValue($target,$value,$kind);$key.Dispose();$base.Dispose()}else{$args=@('delete',$r.Path);if($r.RegistryKind-eq'DEFAULT'){$args+='/ve'}else{$args+=@('/v',$r.Name)};$args+='/f';if($r.View-eq'Registry64'){$args+='/reg:64'}elseif($r.View-eq'Registry32'){$args+='/reg:32'};& reg.exe @args 2>$null|Out-Null};Write-Output ('RESTORED Registry '+$r.Path+' '+$r.Name)}catch{Write-Output ('FAILED Registry '+$r.Path+' '+$r.Name+': '+$_.Exception.Message);$failed++}};" ^
 "foreach($r in $records|Where-Object Kind -eq 'Service'){try{$mode=switch($r.StartMode){'Auto'{'auto'}'Manual'{'demand'}'Disabled'{'disabled'}default{'demand'}};& sc.exe config $r.Name start= $mode|Out-Null;if($r.DelayedAutoStart-eq1){& reg.exe add ('HKLM\SYSTEM\CurrentControlSet\Services\'+$r.Name) /v DelayedAutoStart /t REG_DWORD /d 1 /f /reg:64|Out-Null};if($r.State-eq'Running'){Start-Service $r.Name -ErrorAction SilentlyContinue}else{Stop-Service $r.Name -Force -ErrorAction SilentlyContinue};Write-Output ('RESTORED Service '+$r.Name)}catch{Write-Output ('FAILED Service '+$r.Name+': '+$_.Exception.Message);$failed++}};" ^
 "foreach($r in $records|Where-Object Kind -eq 'Task'){try{if($r.Existed){if($r.Enabled){Enable-ScheduledTask -TaskPath $r.TaskPath -TaskName $r.TaskName|Out-Null}else{Disable-ScheduledTask -TaskPath $r.TaskPath -TaskName $r.TaskName|Out-Null}};Write-Output ('RESTORED Task '+$r.TaskPath+$r.TaskName)}catch{Write-Output ('FAILED Task '+$r.TaskPath+$r.TaskName+': '+$_.Exception.Message);$failed++}};" ^
 "Write-Output ('Selective restore failures='+$failed);Write-Output ('Selective restore conflicts preserved='+$conflicts);if($failed){exit 1}else{exit 0}" >>"%LOGFILE%" 2>&1
set "SelectiveRestoreRC=%ERRORLEVEL%"
endlocal&exit /b %SelectiveRestoreRC%



:: MUTATION CAPTURE COVERAGE (r12b)
:: CENTRAL_CAPTURE: SetRegistryValue*, EnsureRegistryKey, DeleteRegistry*, service and task plans.
:: EXTENDED_BASELINE: BCD, power schemes/settings, pagefile, hibernation, MMAgent, TCP/RSS, AppX inventory.
:: TRANSIENT_RESTORED_SAME_RUN: SystemRestorePointCreationFrequency and restore-support service preparation.
:: EXCLUDED_IRREVERSIBLE: Cleanup file deletion, WinGet upgrades, DISM servicing.
:: REINSTALLED_ONLINE: AppX packages removed by Debloat, through WinGet during Undo; internet access required.
:: DISABLED_UNUSED: Core Parking gaming helper removed; no active mutation path remains.

:RecordUndoOperation
setlocal EnableExtensions DisableDelayedExpansion
set "UndoOperation=%~1"
if not defined UndoOperation (endlocal&exit /b 87)
set "UndoHistoryRoot=%ProgramData%\TBOK\Undo\Original"
set "UndoHistoryFile=%ProgramData%\TBOK\Undo\Original\operations.history"
if not exist "%UndoHistoryRoot%" mkdir "%UndoHistoryRoot%" >nul 2>&1
if not exist "%UndoHistoryRoot%" (endlocal&exit /b 1)
set "UNDO_OPERATION_ENV=%UndoOperation%"
set "UNDO_HISTORY_ENV=%UndoHistoryFile%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
  "$op=$env:UNDO_OPERATION_ENV.Trim().ToUpperInvariant();" ^
  "$existing=@();if(Test-Path $env:UNDO_HISTORY_ENV){$existing=@(Get-Content $env:UNDO_HISTORY_ENV|ForEach-Object{$_.Trim().ToUpperInvariant()}|Where-Object{$_})};" ^
  "if($existing-notcontains$op){Add-Content -LiteralPath $env:UNDO_HISTORY_ENV -Value $op -Encoding ASCII};exit 0" >>"%LOGFILE%" 2>&1
set "UndoHistoryRC=%ERRORLEVEL%"
endlocal&exit /b %UndoHistoryRC%

:BuildGeneratedUndoPackage
setlocal EnableExtensions EnableDelayedExpansion
set "UNDO_ROOT=%ProgramData%\TBOK\Undo\Original"
set "TBOK_UNDO_MANIFEST=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\manifest.jsonl"
set "TBOK_UNDO_EXTENDED=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\extended-state.clixml"
set "TBOK_UNDO_CMD=%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.cmd"
set "TBOK_UNDO_META=%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.meta"
set "TBOK_UNDO_VERIFY=%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.verify.jsonl"
set "TBOK_UNDO_HASH=%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.sha256"
set "TBOK_UNDO_HISTORY=%ProgramData%\TBOK\Undo\Original\operations.history"
if not exist "%TBOK_UNDO_MANIFEST%" (endlocal&exit /b 2)
if not exist "%TBOK_UNDO_EXTENDED%" (endlocal&exit /b 2)
if not exist "%UNDO_ROOT%" mkdir "%UNDO_ROOT%" >nul 2>&1
if exist "%TBOK_UNDO_VERIFY%" del /q "%TBOK_UNDO_VERIFY%" >nul 2>&1
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$prefix='::TBOK-UNDO-BUILDER-PS::';$payload=foreach($line in [IO.File]::ReadLines($env:TBOK_SCRIPT_PATH)){if($line.StartsWith($prefix,[StringComparison]::Ordinal)){$line.Substring($prefix.Length)}};if(-not$payload){throw'Embedded TBOK-UNDO-BUILDER-PS payload was not found.'};& ([ScriptBlock]::Create(($payload-join[Environment]::NewLine)));if($null-eq$global:LASTEXITCODE){exit 0}else{exit [int]$global:LASTEXITCODE}" >>"%LOGFILE%" 2>&1
set "BuildUndoRC=%ERRORLEVEL%"
if "%BuildUndoRC%"=="0" (
  set "TBOK_UNDO_META_ENV=%TBOK_UNDO_META%"
  set "TBOK_UNDO_HISTORY_ENV=%TBOK_UNDO_HISTORY%"
  "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$history=if(Test-Path $env:TBOK_UNDO_HISTORY_ENV){@(Get-Content $env:TBOK_UNDO_HISTORY_ENV|ForEach-Object{$_.Trim().ToUpperInvariant()}|Where-Object{$_}|Select-Object -Unique)}else{@()};$ops=@($history|ForEach-Object{($_-split '\|',2)[0]}|Select-Object -Unique);$records=@(Get-Content $env:TBOK_UNDO_MANIFEST|ForEach-Object{try{$_|ConvertFrom-Json}catch{}}|Where-Object Kind -ne 'Header');$manifestCount=$records.Count;Add-Content -LiteralPath $env:TBOK_UNDO_META_ENV -Value ('CapturedOperations='+($ops -join ',')) -Encoding UTF8;Add-Content -LiteralPath $env:TBOK_UNDO_META_ENV -Value ('OperationResults='+($history -join ',')) -Encoding UTF8;Add-Content -LiteralPath $env:TBOK_UNDO_META_ENV -Value ('LastPackageBuild='+(Get-Date).ToString('o')) -Encoding UTF8;Add-Content -LiteralPath $env:TBOK_UNDO_META_ENV -Value ('OriginalStateRecordCount='+$manifestCount) -Encoding UTF8" >>"%LOGFILE%" 2>&1
  if errorlevel 1 set "BuildUndoRC=1"
)
if "%BuildUndoRC%"=="0" (
  call :ApplyGeneratedUndoPackageAcl "%UNDO_ROOT%"
  set "BuildUndoAclRC=!ERRORLEVEL!"
  if not "!BuildUndoAclRC!"=="0" set "BuildUndoRC=!BuildUndoAclRC!"
)
if "%BuildUndoRC%"=="0" (call :LOG INFOGREEN: Machine-specific inverse TBOK Undo script generated and committed.) else (call :LOG ERROR: Generated Undo package creation failed.)
endlocal&exit /b %BuildUndoRC%


:ApplyGeneratedUndoPackageAcl
setlocal EnableExtensions DisableDelayedExpansion
set "UndoAclRoot=%~1"
if not defined UndoAclRoot (endlocal&exit /b 87)
if not exist "%UndoAclRoot%" (endlocal&exit /b 3)
:: Restrict the generated Undo package to Local System and the built-in local
:: Administrators group. Authorized local, domain, Entra ID, MDM, and device
:: administrators receive access through membership in S-1-5-32-544.
"%SystemRoot%\System32\icacls.exe" "%UndoAclRoot%" /inheritance:r >nul 2>&1
if errorlevel 1 (endlocal&exit /b 1)
"%SystemRoot%\System32\icacls.exe" "%UndoAclRoot%" /grant:r "*S-1-5-18:(OI)(CI)F" >nul 2>&1
if errorlevel 1 (endlocal&exit /b 1)
"%SystemRoot%\System32\icacls.exe" "%UndoAclRoot%" /grant:r "*S-1-5-32-544:(OI)(CI)F" >nul 2>&1
if errorlevel 1 (endlocal&exit /b 1)
set "UndoAclRootEnv=%UndoAclRoot%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
  "$acl=Get-Acl -LiteralPath $env:UndoAclRootEnv;" ^
  "$required=@('S-1-5-18','S-1-5-32-544');" ^
  "$actual=@($acl.Access|ForEach-Object{try{$_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value}catch{$null}});" ^
  "foreach($sid in $required){if($actual-notcontains$sid){exit 1}};exit 0" >nul 2>&1
set "UndoAclRC=%ERRORLEVEL%"
endlocal&exit /b %UndoAclRC%

:RunGeneratedUndoPackage
REM Fix9: TBOK_UNDO_SCOPE selects OPTIMIZE, GAMING or ALL. /UNDO and older callers get ALL.
if not defined TBOK_UNDO_SCOPE set "TBOK_UNDO_SCOPE=ALL"
REM Fix11: rebuild the package first if settings were captured after it was built,
REM for example by the Tools menu, or if it was built by an earlier version.
if exist "%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.cmd" call :BaselineIsCurrent
if exist "%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.cmd" if errorlevel 1 (
    call :Status "      Updating the Undo package with recently captured settings..."
    set "TBOK_REFRESH_OK="
    call :UpdateManifestIntegrity
    if not errorlevel 1 (
        call :BuildGeneratedUndoPackage
        if not errorlevel 1 (
            call :WriteBaselineStamp
            set "TBOK_REFRESH_OK=1"
        )
    )
    if not defined TBOK_REFRESH_OK (
        call :LOG WARNING: The Undo package could not be updated. Undo will use the existing package, which may not include the most recent Tools menu changes.
        call :Status "      WARNING: The Undo package could not be updated. Using the existing package."
    )
    set "TBOK_REFRESH_OK="
)
setlocal EnableExtensions DisableDelayedExpansion
set "UNDO_ROOT=%ProgramData%\TBOK\Undo\Original"
set "UNDO_CMD=%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.cmd"
set "UNDO_HASH=%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.sha256"
set "UNDO_META=%ProgramData%\TBOK\Undo\Original\TBOK-Undo-Original.meta"
if not exist "%UNDO_CMD%" (endlocal&exit /b 2)
if not exist "%UNDO_HASH%" (endlocal&exit /b 2)
if not exist "%UNDO_META%" (endlocal&exit /b 2)
call :Status "[1/5] Validating the Undo package..."
call :ApplyGeneratedUndoPackageAcl "%UNDO_ROOT%"
if errorlevel 1 (endlocal&call :LOG ERROR: Generated Undo package ACL validation or repair failed.&exit /b 5)
set "UNDO_CMD_ENV=%UNDO_CMD%"
set "UNDO_HASH_ENV=%UNDO_HASH%"
set "UNDO_META_ENV=%UNDO_META%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
  "$meta=@{};Get-Content -LiteralPath $env:UNDO_META_ENV|ForEach-Object{if($_-match '^([^=]+)=(.*)$'){$meta[$matches[1]]=$matches[2]}};" ^
  "$machineGuid=Get-ItemPropertyValue 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Cryptography' MachineGuid;" ^
  "if($meta.FormatVersion-ne'1'-or$meta.Status-ne'COMMITTED'-or$meta.ComputerName-ne$env:COMPUTERNAME-or$meta.MachineGuid-ne$machineGuid){exit 4};" ^
  "if($env:TBOK_UNDO_SCOPE -ne 'ALL' -and -not $meta.UndoScopes){exit 6};" ^
  "$expected=(Get-Content -Raw $env:UNDO_HASH_ENV).Trim();$actual=(Get-FileHash -Algorithm SHA256 -LiteralPath $env:UNDO_CMD_ENV).Hash;if($expected-ne$actual){exit 3};exit 0" >>"%LOGFILE%" 2>&1
set "UndoValidationRC=%ERRORLEVEL%"
if "%UndoValidationRC%"=="6" (endlocal&call :LOG ERROR: This Undo package was built by an earlier TBOK version and supports Undo All only. Nothing was changed.&echo This Undo package supports Undo All only. Run Optimize or Gaming once with this version to rebuild it, or choose Undo All.&exit /b 6)
if not "%UndoValidationRC%"=="0" (endlocal&call :LOG ERROR: Generated Undo metadata, identity, status, or hash validation failed.&exit /b %UndoValidationRC%)
call :Status "[2/5] Restoring registry, user profile, service and scheduled-task settings..."
REM Progress lines from the generated script reach the console through CON; remote sessions have none.
set "TBOK_UNDO_CONSOLE="
if not defined TBOK_REMOTE_EXECUTION set "TBOK_UNDO_CONSOLE=1"
call :LOG Undo scope: %TBOK_UNDO_SCOPE%
call "%UNDO_CMD%" %TBOK_UNDO_SCOPE% >>"%LOGFILE%" 2>&1
set "UndoScriptRC=%ERRORLEVEL%"
if not "%UndoScriptRC%"=="0" if not "%UndoScriptRC%"=="1" (endlocal&exit /b %UndoScriptRC%)
if "%UndoScriptRC%"=="1" call :LOG WARNING: The generated Undo script reported one or more failures. Extended-state restore and verification will still run.
endlocal&set "TBOK_UNDO_RESULT=%UndoScriptRC%"
call :Status "[3/5] Restoring boot, power, pagefile, hibernation, memory and network settings..."
call :RestoreExtendedOriginalState
if errorlevel 1 (
    set "TBOK_UNDO_RESULT=1"
    call :Status "      Some of these settings were not restored. See the log for FAILED lines."
)
call :Status "[4/5] Reinstalling AppX packages that Optimize removed..."
if /I "%TBOK_UNDO_SCOPE%"=="GAMING" (
    call :Status "      Skipped. Gaming does not remove AppX packages."
) else (
    call :RestoreRemovedAppxPackages
)
call :Status "[5/5] Verifying restored settings..."
call :VerifySelectiveRestore
if errorlevel 1 set "TBOK_UNDO_RESULT=1"
if "%TBOK_UNDO_RESULT%"=="0" (
    set "TBOK_UNDO_RESULT="
    if /I "%TBOK_UNDO_SCOPE%"=="ALL" (call :Status "      Undo finished. All captured settings were restored and verified.") else (call :Status "      Undo finished. Every setting in the selected scope was restored and verified.")
    exit /b 0
)
set "TBOK_UNDO_RESULT="
call :Status "      Undo finished with problems. Search the log for VERIFY FAILED, UNDO ERROR or FAILED: %LOGFILE%"
exit /b 1

:RestoreRemovedAppxPackages
:: Reinstalls AppX packages that Optimize removed and recorded in removed-appx.list.
:: Windows deletes removed package files, so DISM cannot add them back without the
:: original package file. WinGet downloads current versions from the Microsoft Store
:: or the WinGet catalog instead. Packages are installed for the account running Undo.
:: Results are warnings, not Undo failures, because they need internet and Store access.
setlocal EnableExtensions DisableDelayedExpansion
set "RA_LIST=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\removed-appx.list"
if not exist "%RA_LIST%" (endlocal&call :Status "      No removed AppX packages were recorded. Nothing to reinstall."&exit /b 0)
set "RA_PLAN=%TEMP%\TBOK-AppxRestorePlan-%RANDOM%%RANDOM%.txt"
set "TBOK_RA_MODE=Plan"
call :RunAppxRestorePayload >"%RA_PLAN%" 2>>"%LOGFILE%"
if errorlevel 1 (
    if exist "%RA_PLAN%" type "%RA_PLAN%" >>"%LOGFILE%"
    if exist "%RA_PLAN%" del /q "%RA_PLAN%" >nul 2>&1
    endlocal
    call :LOG WARNING: The removed AppX package list could not be read. No packages were reinstalled.
    exit /b 0
)
type "%RA_PLAN%" >>"%LOGFILE%"
set "RA_WINGET="
if not defined TBOK_REMOTE_EXECUTION for /f "delims=" %%W in ('where winget.exe 2^>nul') do if not defined RA_WINGET set "RA_WINGET=%%W"
for /f "usebackq eol=# tokens=1-4 delims=|" %%A in ("%RA_PLAN%") do call :RestoreRemovedAppxOne "%%A" "%%B" "%%C" "%%D"
del /q "%RA_PLAN%" >nul 2>&1
set "RA_CHECK=%TEMP%\TBOK-AppxRestoreCheck-%RANDOM%%RANDOM%.txt"
set "TBOK_RA_MODE=Check"
call :RunAppxRestorePayload >"%RA_CHECK%" 2>>"%LOGFILE%"
type "%RA_CHECK%" >>"%LOGFILE%" 2>nul
set "RA_MISSING=0"
for /f "usebackq eol=# tokens=1-3 delims=|" %%A in ("%RA_CHECK%") do if /I "%%A"=="MISSING" (
    set /a "RA_MISSING+=1"
    call :Status "      NOT REINSTALLED: %%B. Microsoft Store link: ms-windows-store://pdp/?PFN=%%C"
)
for /f "usebackq eol=# tokens=1-3 delims=|" %%A in ("%RA_CHECK%") do if /I "%%A"=="RESTORED" call :Status "      Present: %%B"
del /q "%RA_CHECK%" >nul 2>&1
if "%RA_MISSING%"=="0" (endlocal&exit /b 0)
endlocal
call :LOG WARNING: One or more removed AppX packages were not reinstalled. Reinstall them from the Microsoft Store when the PC is online.
exit /b 0

:RestoreRemovedAppxOne
:: Usage: call :RestoreRemovedAppxOne "msstore|winget|none" "PackageId" "Display name" "PackageFamilyName"
setlocal EnableExtensions DisableDelayedExpansion
if /I "%~1"=="none" (endlocal&call :LOG WARNING: No reinstall source is known for %~3.&exit /b 0)
if not defined RA_WINGET (
    endlocal
    call :Status "      %~3: WinGet is not available in this session, so it was not reinstalled."
    exit /b 0
)
set "RA_FROM=the WinGet catalog"
if /I "%~1"=="msstore" set "RA_FROM=the Microsoft Store"
call :Status "      Reinstalling %~3 from %RA_FROM%. This needs internet access and can take a few minutes..."
"%RA_WINGET%" install --id "%~2" --source "%~1" --exact --silent --accept-package-agreements --accept-source-agreements >>"%LOGFILE%" 2>&1
set "RA_RC=%ERRORLEVEL%"
endlocal&call :LOG WinGet reinstall of %~3 returned exit code %RA_RC%.
exit /b 0

:RunAppxRestorePayload
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$prefix='::TBOK-APPX-RESTORE-PS::';$payload=foreach($line in [IO.File]::ReadLines($env:TBOK_SCRIPT_PATH)){if($line.StartsWith($prefix,[StringComparison]::Ordinal)){$line.Substring($prefix.Length)}};if(-not$payload){throw'Embedded TBOK-APPX-RESTORE-PS payload was not found.'};& ([ScriptBlock]::Create(($payload-join[Environment]::NewLine)));if($null-eq$global:LASTEXITCODE){exit 0}else{exit [int]$global:LASTEXITCODE}"
exit /b

:RecordOriginalTBOKRestorePoint
:: Preserve the first successful pre-TBOK restore point as an immutable baseline.
setlocal EnableExtensions DisableDelayedExpansion
set "TBOK_BASELINE_DIR=%ProgramData%\TBOK\Rollback\Baseline"
set "TBOK_BASELINE_FILE=%ProgramData%\TBOK\Rollback\Baseline\OriginalRestorePoint.ini"
set "TBOK_RP_PICK=Newest"
if exist "%TBOK_BASELINE_FILE%" (
    "%SystemRoot%\System32\findstr.exe" /R /B /C:"SequenceNumber=[0-9]" "%TBOK_BASELINE_FILE%" >nul 2>&1
    if not errorlevel 1 (endlocal&exit /b 0)
    REM Pre-release 1.8.0 test builds wrote this file with empty values. Rebuild it from the oldest TBOK restore point.
    call :LOG NOTICE: Original restore-point record was malformed; rebuilding it from the oldest TBOK restore point.
    del /q "%TBOK_BASELINE_FILE%" >nul 2>&1
    set "TBOK_RP_PICK=Oldest"
)
if not exist "%TBOK_BASELINE_DIR%" mkdir "%TBOK_BASELINE_DIR%" >nul 2>&1
if not exist "%TBOK_BASELINE_DIR%" (endlocal&call :LOG WARNING: Original TBOK baseline directory could not be created.&exit /b 1)
set "TBOK_BASELINE_FILE_ENV=%TBOK_BASELINE_FILE%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "$rp=Get-ComputerRestorePoint|Where-Object{$_.Description -eq 'System Before TBOK Windows Optimizer'}|Sort-Object SequenceNumber -Descending:($env:TBOK_RP_PICK -ne 'Oldest')|Select-Object -First 1;" ^
    "if(-not $rp){throw 'The newly created TBOK restore point could not be located.'};" ^
    "$lines=@('FormatVersion=1',('SequenceNumber='+$rp.SequenceNumber),('Description='+$rp.Description),('CreationTime='+$rp.ConvertToDateTime($rp.CreationTime).ToString('o')),('ComputerName='+$env:COMPUTERNAME));" ^
    "[IO.File]::WriteAllLines($env:TBOK_BASELINE_FILE_ENV,$lines,[Text.UTF8Encoding]::new($false));exit 0" >>"%LOGFILE%" 2>&1
set "BaselineRC=%ERRORLEVEL%"
set "TBOK_BASELINE_FILE_ENV="
set "TBOK_RP_PICK="
if not "%BaselineRC%"=="0" (endlocal&call :LOG WARNING: Original pre-TBOK restore-point identity could not be persisted.&exit /b 1)
endlocal
call :LOG INFOGREEN: Original pre-TBOK restore baseline was recorded and will not be overwritten by later runs.
exit /b 0

:UndoRestoreMenu
:: /UNDO restores the original pre-TBOK values captured before /OPTIMIZE or
:: /GAMING changed the computer. TBOK preserves the first captured state of each
:: setting across repeated runs and rebuilds a computer-specific Undo script from
:: the cumulative baseline. The generated script follows TBOK's logical order
:: and uses the same Windows methods used to apply the changes.
::
:: Before execution, TBOK validates the package's MachineGuid, committed status,
:: ACL, and SHA-256 hash. Local and remote Undo use the recovery package stored on
:: the affected computer under %ProgramData%\TBOK\Undo\Original.
::
:: Undo covers supported Optimize and Gaming configuration changes. It does not
:: restore files deleted by Cleanup or reverse WinGet upgrades or DISM servicing.
:: Removed AppX packages are reinstalled through WinGet when the PC is online.
set "TBOK_UNDO_SCOPE="
cls
echo ================================================================
echo TBOK Undo / Restore
echo ================================================================
echo 1. Undo Optimize - settings changed by Optimize and the Tools menu
echo 2. Undo Gaming - settings changed by Gaming Optimizations
echo 3. Undo All - every original setting TBOK captured
echo 4. List available recovery snapshots ^(open System Restore^)
echo 5. Return to Menu
echo ================================================================
echo  /UNDO runs the computer-specific restoration script generated from settings
echo  captured before TBOK first changed them. Repeated Optimize and Gaming runs add
echo  newly managed settings without replacing previously captured original values.
echo(
echo  The package is validated before use and may run locally, with /REMOTE, or with
echo  /REMOTELIST. Each remote computer uses its own locally stored recovery package.
echo .
echo  Undo Optimize also reinstalls AppX packages that Optimize removed, using WinGet,
echo  when the PC is online. Settings captured by earlier TBOK versions are assigned
echo  to Optimize or Gaming by what each one changes. Cleanup deletion, application
echo  upgrades and component servicing are not undone.
"%SystemRoot%\System32\choice.exe" /C 12345 /N /M "Select an option: "
set "UndoMenuRC=%ERRORLEVEL%"
if "%UndoMenuRC%"=="1" set "TBOK_UNDO_SCOPE=OPTIMIZE"
if "%UndoMenuRC%"=="2" set "TBOK_UNDO_SCOPE=GAMING"
if "%UndoMenuRC%"=="3" set "TBOK_UNDO_SCOPE=ALL"
if defined TBOK_UNDO_SCOPE call :RestoreOriginalGeneratedState
set "TBOK_UNDO_SCOPE="
if "%UndoMenuRC%"=="4" call :OpenSystemRestoreSnapshots
exit /b 0

:OpenSystemRestoreSnapshots
call :LOG Opening Windows System Restore to list available recovery snapshots.
start "" "%SystemRoot%\System32\rstrui.exe"
if errorlevel 1 call :LOG ERROR: Windows System Restore could not be opened.
exit /b 0

:RestoreOriginalGeneratedState
call :RunGeneratedUndoPackage
set "GeneratedUndoRC=!ERRORLEVEL!"
if "!GeneratedUndoRC!"=="0" (
  call :LOG INFOGREEN: Generated original-state Undo completed successfully.
  echo Undo !TBOK_UNDO_SCOPE! finished. The original values of those settings were restored.
  "%SystemRoot%\System32\choice.exe" /C YN /N /M "Restart the computer now? [Y/N]: "
  if errorlevel 2 (call :LOG NOTICE: Restart was postponed after generated Undo.&pause&exit /b 0)
  shutdown.exe /r /t 5 /c "Restarting after TBOK generated original-state restoration"
  exit /b 0
)
if "!GeneratedUndoRC!"=="2" if /I not "!TBOK_UNDO_SCOPE!"=="ALL" (
  call :LOG ERROR: Undo !TBOK_UNDO_SCOPE! needs the generated Undo package, which was not found. Nothing was changed. Use Undo All for the fallback recovery.
  echo Undo !TBOK_UNDO_SCOPE! needs the generated Undo package, which was not found. Nothing was changed.
  pause
  exit /b 2
)
if "!GeneratedUndoRC!"=="2" (
  call :LOG WARNING: Generated Undo package unavailable; falling back to selective/System Restore recovery.
  call :RestoreOriginalSelectiveState
  exit /b !ERRORLEVEL!
)
call :LOG ERROR: Generated Undo failed with exit code !GeneratedUndoRC!.
pause
exit /b !GeneratedUndoRC!

:RestoreOriginalSelectiveState
call :LOG ================================================================
call :LOG Restore Original Pre-TBOK State selected
call :LOG Primary method: selective TBOK state manifest
call :ValidateManifestIntegrity
if errorlevel 1 (
  call :LOG ERROR: Selective baseline integrity validation failed. Undo was canceled.
  echo Undo was canceled because the baseline is missing, damaged, or belongs to another computer.
  pause
  exit /b 1
)
call :CreatePreUndoSnapshot
if errorlevel 1 (
  call :LOG ERROR: Pre-Undo safety snapshot could not be created. Undo was canceled.
  pause
  exit /b 1
)
call :RestoreSelectiveStateManifest
set "SelectiveRestoreRC=!ERRORLEVEL!"
if "!SelectiveRestoreRC!"=="0" (
  call :RestoreExtendedOriginalState
  set "ExtendedRestoreRC=!ERRORLEVEL!"
  if not "!ExtendedRestoreRC!"=="0" (
    call :LOG ERROR: Extended original-state restoration was incomplete.
    set "SelectiveRestoreRC=1"
  )
)
if "!SelectiveRestoreRC!"=="0" (
  call :VerifySelectiveRestore
  if errorlevel 1 (
    call :LOG ERROR: Post-Undo verification reported failures.
    set "SelectiveRestoreRC=1"
    goto :RestoreOriginalSelectiveStateFailed
  ) else (
    call :LOG INFOGREEN: Selective and extended original-state restoration completed and passed verification.
  )
  echo.
  echo TBOK-managed registry, service, task, BCD, power, pagefile, hibernation, MMAgent, network, and available AppX state was restored.
  echo Restart Windows for all restored settings to take effect.
  "%SystemRoot%\System32\choice.exe" /C YN /N /M "Restart the computer now? [Y/N]: "
  if errorlevel 2 (call :LOG NOTICE: Restart was postponed after selective restoration.&pause&exit /b 0)
  call :LOG Restarting Windows after selective original-state restoration.
  shutdown.exe /r /t 5 /c "Restarting after TBOK selective original-state restoration"
  exit /b 0
)
if "!SelectiveRestoreRC!"=="2" (
  call :LOG WARNING: No selective-state manifest exists. Offering the original System Restore baseline.
  call :RestoreOriginalPreTBOKState
  exit /b !ERRORLEVEL!
)
:RestoreOriginalSelectiveStateFailed
call :LOG ERROR: Selective-state restoration completed with one or more failures.
echo Selective restoration was incomplete. Review the TBOK log.
echo Windows System Restore remains available from Undo menu option 4.
pause
exit /b 1

:RestoreOriginalPreTBOKState
setlocal EnableExtensions DisableDelayedExpansion
set "TBOK_BASELINE_FILE=%ProgramData%\TBOK\Rollback\Baseline\OriginalRestorePoint.ini"
if not exist "%TBOK_BASELINE_FILE%" (
    echo.
    echo No original pre-TBOK restore baseline is available.
    echo This undo feature was added in version 1.8.0. Earlier releases used only System Restore or registry snapshots.
    call :LOG ERROR: Undo was requested but no original pre-TBOK restore baseline exists.
    echo Use Undo menu option 4 to review Windows restore points that may be available.
    pause
    endlocal&exit /b 1
)
set "BaselineSequence="
set "BaselineDescription="
set "BaselineCreationTime="
for /f "usebackq tokens=1,* delims==" %%A in ("%TBOK_BASELINE_FILE%") do (
    if /I "%%A"=="SequenceNumber" set "BaselineSequence=%%B"
    if /I "%%A"=="Description" set "BaselineDescription=%%B"
    if /I "%%A"=="CreationTime" set "BaselineCreationTime=%%B"
)
if not defined BaselineSequence (
    call :LOG ERROR: The original pre-TBOK baseline manifest is invalid.
    echo The original pre-TBOK baseline manifest is invalid.
    pause
    endlocal&exit /b 1
)
echo.
echo Original baseline: Restore point %BaselineSequence%
echo Created          : %BaselineCreationTime%
echo.
echo Selective Undo restores configuration changes made by Optimize and Gaming.
echo Cleanup-deleted files, WinGet updates, DISM servicing, and removed AppX
echo payload binaries are not guaranteed reversible by the selective manifest.
echo.
echo This uses Windows System Restore to revert system settings, registry,
echo services, drivers, and protected system state to the original pre-TBOK point.
echo Personal documents are not targeted, but applications and Windows changes
echo installed after that point can be affected.
echo.
"%SystemRoot%\System32\choice.exe" /C YN /N /M "Continue with original-state restoration? [Y/N]: "
if errorlevel 2 (endlocal&call :LOG NOTICE: Original-state restoration was canceled by the user.&exit /b 0)
set "TBOK_BASELINE_SEQUENCE_ENV=%BaselineSequence%"
call :LOG ================================================================
call :LOG Starting restoration of the original pre-TBOK state
call :LOG Restore point sequence: %BaselineSequence%
call :LOG Restore point created: %BaselineCreationTime%
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';$sequence=[int]$env:TBOK_BASELINE_SEQUENCE_ENV;" ^
    "$rp=Get-ComputerRestorePoint -RestorePoint $sequence -ErrorAction Stop;" ^
    "if(-not $rp){throw ('Restore point '+$sequence+' is no longer available.')};" ^
    "Restore-Computer -RestorePoint $sequence -Confirm:$false -ErrorAction Stop;" ^
    "Write-Output ('Original pre-TBOK restore point '+$sequence+' was scheduled successfully.');exit 0" >>"%LOGFILE%" 2>&1
set "RestoreOriginalRC=%ERRORLEVEL%"
set "TBOK_BASELINE_SEQUENCE_ENV="
if not "%RestoreOriginalRC%"=="0" (
    call :LOG ERROR: Original pre-TBOK restoration could not be scheduled.
    echo.
    echo Restoration failed. Review the TBOK log for details.
    pause
    endlocal&exit /b 1
)
call :LOG INFOGREEN: Original pre-TBOK restoration was scheduled successfully.
echo.
echo The original pre-TBOK state has been scheduled for restoration.
echo Windows must restart for System Restore to complete.
"%SystemRoot%\System32\choice.exe" /C YN /N /M "Restart the computer now? [Y/N]: "
if errorlevel 2 (
    call :LOG NOTICE: Restart was postponed after scheduling original-state restoration.
    echo Restart the computer before relying on the restored configuration.
    pause
    endlocal&exit /b 0
)
call :LOG Restarting Windows to complete original pre-TBOK restoration.
shutdown.exe /r /t 5 /c "Restarting to complete TBOK original-state restoration"
endlocal
exit /b 0

:RequireRollbackProtection
:: Return codes:
:: 0 = Rollback protection is usable.
:: 1 = Complete rollback protection could not be created.
set "ProtectedOperation=%~1"
set "RollbackRC="
set "RollbackResult=1"

if not defined ProtectedOperation (
    set "ProtectedOperation=Requested optimization"
)

if defined TBOK_ROLLBACK_ALREADY_VERIFIED (
    call :LOG Rollback protection was already verified during this session.
    call :LOG Reusing the existing restore-point and registry-backup state.
    exit /b 0
)

REM Fix9: the restore point is started first and runs in the background while the
REM read-only original-state capture below completes. It is finished before return.
set "TBOK_BACKUPS_ALREADY_EXIST=0"
set "TBOK_TODAY="
set "TBOK_EXISTING_BACKUP_DIR="

for /f "delims=" %%A in (
    'powershell.exe -NoLogo -NoProfile -NonInteractive -Command "Get-Date -Format yyyyMMdd"'
) do (
    set "TBOK_TODAY=%%A"
)

set "TBOK_ROLLBACK_ROOT=%ProgramData%\TBOK\RegistryBackups"
if not exist "!TBOK_ROLLBACK_ROOT!" mkdir "!TBOK_ROLLBACK_ROOT!" >nul 2>&1
if defined TBOK_TODAY (
    for /d %%D in ("!TBOK_ROLLBACK_ROOT!\TBOK-RegistryBackups-%COMPUTERNAME%-!TBOK_TODAY!-*") do (
        if exist "%%~fD\HKLM-Before-TBOK.reg" (
            if exist "%%~fD\HKCU-ExecutionAccount-Before-TBOK.reg" (
                set "TBOK_BACKUPS_ALREADY_EXIST=1"
                set "TBOK_EXISTING_BACKUP_DIR=%%~fD"
            )
        )
    )
)

set "RollbackRC=1"
set "TBOK_RP_PENDING="
if not "!TBOK_BACKUPS_ALREADY_EXIST!"=="1" (
    set "TBOK_RP_ASYNC=1"
    call :PrepareRollbackProtection
    set "RollbackRC=!ERRORLEVEL!"
    set "TBOK_RP_ASYNC="
)
call :InitializeSelectiveStateManifest
if errorlevel 1 (
    call :LOG CRITICAL: Selective rollback manifest initialization failed. No optimization changes will be applied.
    goto :RequireRollbackProtectionCaptureFailed
)
if not exist "%ProgramData%\TBOK\Rollback\Baseline\OriginalState\extended-state.clixml" call :Status "      Capturing original system state for Undo. This can take a minute..."
call :CaptureExtendedOriginalState
if errorlevel 1 (
    call :LOG CRITICAL: Extended selective rollback baseline capture failed. No optimization changes will be applied.
    goto :RequireRollbackProtectionCaptureFailed
)
call :CommitPendingCapturesAndIntegrity
set "TBOK_RECOVER_RC=!ERRORLEVEL!"
if "!TBOK_RECOVER_RC!"=="3" call :LOG WARNING: Original-state captures from an interrupted run contained unparseable entries; they were preserved for review.
if not "!TBOK_RECOVER_RC!"=="0" if not "!TBOK_RECOVER_RC!"=="3" (
    call :LOG CRITICAL: Original-state captures from an interrupted run could not be committed. No optimization changes will be applied.
    goto :RequireRollbackProtectionCaptureFailed
)
set "TBOK_RECOVER_RC="
if defined TBOK_RP_PENDING (
    call :PrepareRollbackProtectionFinish
    set "RollbackRC=!ERRORLEVEL!"
)
if "!TBOK_BACKUPS_ALREADY_EXIST!"=="1" (
    call :LOG Legacy registry backup files from today were found and will be retained as supplemental recovery artifacts.
    call :LOG Backup directory: !TBOK_EXISTING_BACKUP_DIR!
    call :LOG Selective manifest and extended baseline were validated; duplicate legacy registry exports will not be created.
    set "TBOK_RESTORE_POINT_FAILED=1"
    set "TBOK_ROLLBACK_ALREADY_VERIFIED=1"
    set "RollbackResult=0"
    goto :RequireRollbackProtectionComplete
)

set "TBOK_BACKUPS_ALREADY_EXIST="
set "TBOK_TODAY="
set "TBOK_EXISTING_BACKUP_DIR="

if "!RollbackRC!"=="0" (
    if defined TBOK_RP_REUSED (call :LOG Restore-point rollback protection reuses today's TBOK restore point.) else (call :LOG Restore-point rollback protection was created successfully.)
    set "TBOK_ROLLBACK_ALREADY_VERIFIED=1"
    set "RollbackResult=0"
    goto :RequireRollbackProtectionComplete
)

if "!RollbackRC!"=="1" (
    call :LOG NOTICE: Restore-point creation was unavailable; the validated selective manifest and extended baseline remain the rollback method.
    set "TBOK_ROLLBACK_ALREADY_VERIFIED=1"
    set "RollbackResult=0"
    goto :RequireRollbackProtectionComplete
)

call :LOG CRITICAL: Complete rollback protection could not be created.
call :LOG CRITICAL: !ProtectedOperation! will not be applied.
set "RollbackResult=1"


:RequireRollbackProtectionCaptureFailed
if defined TBOK_RP_PENDING call :PrepareRollbackProtectionFinish
set "RollbackResult=1"
goto :RequireRollbackProtectionComplete
:RequireRollbackProtectionComplete
set "ProtectedOperation="
set "RollbackRC="
set "TBOK_BACKUPS_ALREADY_EXIST="
set "TBOK_TODAY="
set "TBOK_EXISTING_BACKUP_DIR="

exit /b !RollbackResult!

:ResetProfileCounters
set "TBOK_PROFILE_APPLIED=0"
set "TBOK_PROFILE_SKIPPED=0"
set "TBOK_PROFILE_FAILED=0"
exit /b 0

:ResolveBuild26300OptimizationGate
:: Exclude conflicting gaming changes on build 26300.9818 and newer.
if defined TBOK_BUILD_26300_GATE_RESOLVED exit /b 0
set "TBOK_BUILD_26300_GATE_RESOLVED=1"
set "TBOK_BUILD_26300_9818_OR_NEWER=0"
set "TBOK_BUILD_MAJOR=0"
set "TBOK_BUILD_UBR=0"
for /f "tokens=2,*" %%A in ('REG QUERY "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuildNumber /reg:64 2^>nul') do if /I "%%A"=="REG_SZ" set "TBOK_BUILD_MAJOR=%%B"
for /f "tokens=2,*" %%A in ('REG QUERY "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v UBR /reg:64 2^>nul') do if /I "%%A"=="REG_DWORD" set /a "TBOK_BUILD_UBR=%%B"
for /f "delims=0123456789" %%A in ("!TBOK_BUILD_MAJOR!") do set "TBOK_BUILD_MAJOR=0"
if !TBOK_BUILD_MAJOR! GTR 26300 set "TBOK_BUILD_26300_9818_OR_NEWER=1"
if !TBOK_BUILD_MAJOR! EQU 26300 if !TBOK_BUILD_UBR! GEQ 9818 set "TBOK_BUILD_26300_9818_OR_NEWER=1"
if "!TBOK_BUILD_26300_9818_OR_NEWER!"=="1" (
    call :LOG WARNING: Windows build !TBOK_BUILD_MAJOR!.!TBOK_BUILD_UBR! is 26300.9818 or newer.
    call :LOG WARNING: Ultimate Performance, NoLazyMode, PowerThrottlingOff, and AlwaysOn changes are excluded to avoid conflicts with newer Windows optimizations.
)
exit /b 0

:ResolveSystemPolicy
:: Resolve all hardware-dependent targets only after the hardware profile
:: has completed successfully.
if defined TBOK_POLICY_ALREADY_RESOLVED exit /b 0
if not defined TBOK_SYSTEM_PROFILE_READY (
    call :LOG ERROR: The complete hardware profile is unavailable.
    call :LOG Hardware-dependent system policies were not resolved.
    exit /b 1
)
call :ResolveBuild26300OptimizationGate
set "TBOK_SYSMAIN_MODE=unchanged"
set "TBOK_MMAGENT_POLICY=Unchanged"
set "TBOK_PREFETCH_POLICY=Unchanged"
set "TBOK_PRELAUNCH_POLICY=Unchanged"
set "TBOK_LOW_MEMORY_POLICY=No"
set "TBOK_HIBERNATION_POLICY=Unchanged"
set "TBOK_PAGEFILE_POLICY=Unchanged"
set "TBOK_PAGEFILE_INITIAL_MB="
set "TBOK_PAGEFILE_MAXIMUM_MB="
set "TBOK_POWERPLAN_POLICY=Unchanged"

if not defined TBOK_MEMORY_MB (
    call :LOG ERROR: Installed RAM is unavailable.
    call :LOG Hardware-dependent policy targets could not be resolved.
    exit /b 1
)
if not defined TBOK_MEMORY_GB set "TBOK_MEMORY_GB=Unknown"
if not defined TBOK_DRIVETYPE set "TBOK_DRIVETYPE=UNKNOWN"
if not defined CHASSISTYPE set "CHASSISTYPE=Unknown"

call :ShowAnalysisProgress 89 "Resolving chassis-dependent power policy"
:: Hibernation and Gaming power-plan policies.
if /I "!CHASSISTYPE!"=="Laptop" (
    set "TBOK_HIBERNATION_POLICY=Enabled"
    set "TBOK_POWERPLAN_POLICY=Current"
) else if /I "!CHASSISTYPE!"=="Desktop" (
    set "TBOK_HIBERNATION_POLICY=Disabled"
    if "!TBOK_BUILD_26300_9818_OR_NEWER!"=="1" (
        set "TBOK_POWERPLAN_POLICY=Current"
    ) else (
        set "TBOK_POWERPLAN_POLICY=Ultimate Performance"
    )
)
REM Perf3-Fix1: Ultimate Performance and power-throttling changes are for physical desktops only.
if "!TBOK_IS_VIRTUAL!"=="1" if /I "!TBOK_POWERPLAN_POLICY!"=="Ultimate Performance" set "TBOK_POWERPLAN_POLICY=Unchanged"

call :ShowAnalysisProgress 91 "Resolving RAM and storage memory policy"
:: Resolve the combined RAM and system-drive memory policy.
::
:: RAM <= 16 GB + SSD:
::   SysMain Automatic
::   Memory Compression Enabled through MMAgent
::   Page Combining Enabled through MMAgent
::   OperationAPI Enabled through MMAgent
::   EnablePrefetcher 0 through PrefetchParameters
::   Application PreLaunch Disabled through MMAgent
::
:: RAM <= 16 GB + HDD:
::   SysMain Automatic
::   Memory Compression Enabled through MMAgent
::   Page Combining Enabled through MMAgent
::   OperationAPI Enabled through MMAgent
::   EnablePrefetcher 2 through PrefetchParameters
::   Application PreLaunch Disabled through MMAgent
::
:: RAM <= 16 GB + UNKNOWN:
::   SysMain Automatic
::   Memory Compression Enabled through MMAgent
::   Page Combining Enabled through MMAgent
::   OperationAPI Enabled through MMAgent
::   EnablePrefetcher 2 through PrefetchParameters
::   Application PreLaunch Disabled through MMAgent
::
:: RAM > 16 GB + SSD:
::   SysMain Automatic
::   Memory Compression Enabled through MMAgent
::   Page Combining Enabled through MMAgent
::   OperationAPI Enabled through MMAgent
::   EnablePrefetcher 0 through PrefetchParameters
::   Application PreLaunch Disabled through MMAgent
::
:: RAM > 16 GB + HDD:
::   SysMain Automatic and Running
::   Memory Compression Enabled through MMAgent
::   Page Combining Enabled through MMAgent
::   OperationAPI Enabled through MMAgent
::   EnablePrefetcher 3 through PrefetchParameters
::   Application PreLaunch Disabled through MMAgent
::
:: RAM > 16 GB + UNKNOWN:
::   SysMain Automatic
::   Memory Compression Enabled through MMAgent
::   Page Combining Enabled through MMAgent
::   OperationAPI Enabled through MMAgent
::   EnablePrefetcher Unchanged
::   Application PreLaunch Unchanged

set "TBOK_SYSMAIN_MODE=auto"

if !TBOK_MEMORY_MB! LEQ 16384 (
    set "TBOK_LOW_MEMORY_POLICY=Yes"

    if /I "!TBOK_DRIVETYPE!"=="SSD" (
        set "TBOK_MMAGENT_POLICY=LowMemorySSD"
        set "TBOK_PREFETCH_POLICY=0"
        set "TBOK_PRELAUNCH_POLICY=0"
    ) else if /I "!TBOK_DRIVETYPE!"=="HDD" (
        set "TBOK_MMAGENT_POLICY=LowMemoryHDD"
        set "TBOK_PREFETCH_POLICY=2"
        set "TBOK_PRELAUNCH_POLICY=0"
    ) else (
        set "TBOK_MMAGENT_POLICY=LowMemoryUnknown"
        set "TBOK_PREFETCH_POLICY=2"
        set "TBOK_PRELAUNCH_POLICY=0"
    )
) else (
    if /I "!TBOK_DRIVETYPE!"=="SSD" (
        set "TBOK_MMAGENT_POLICY=HighMemorySSD"
        set "TBOK_PREFETCH_POLICY=0"
        set "TBOK_PRELAUNCH_POLICY=0"
    ) else if /I "!TBOK_DRIVETYPE!"=="HDD" (
        set "TBOK_MMAGENT_POLICY=HighMemoryHDD"
        set "TBOK_PREFETCH_POLICY=3"
        set "TBOK_PRELAUNCH_POLICY=0"
    ) else (
        set "TBOK_MMAGENT_POLICY=HighMemoryUnknown"
        set "TBOK_PREFETCH_POLICY=Unchanged"
        set "TBOK_PRELAUNCH_POLICY=Unchanged"
    )
)

call :ShowAnalysisProgress 94 "Resolving virtual-memory policy"
:: Page-file policy.
if !TBOK_MEMORY_MB! GEQ 32768 (
    set "TBOK_PAGEFILE_POLICY=Unchanged"
) else if !TBOK_MEMORY_MB! LSS 8192 (
    set "TBOK_PAGEFILE_INITIAL_MB=4096"
    set "TBOK_PAGEFILE_MAXIMUM_MB=16384"
    set "TBOK_PAGEFILE_POLICY=4096-16384 MB"
) else if !TBOK_MEMORY_MB! LSS 16384 (
    set "TBOK_PAGEFILE_INITIAL_MB=8192"
    set "TBOK_PAGEFILE_MAXIMUM_MB=24576"
    set "TBOK_PAGEFILE_POLICY=8192-24576 MB"
) else (
    set "TBOK_PAGEFILE_INITIAL_MB=8192"
    set "TBOK_PAGEFILE_MAXIMUM_MB=32768"
    set "TBOK_PAGEFILE_POLICY=8192-32768 MB"
)

call :ShowAnalysisProgress 97 "Validating final optimization plan"
call :LOG Resolved system policy:
call :LOG Installed RAM: !TBOK_MEMORY_MB! MB
call :LOG Storage profile: !TBOK_DRIVETYPE!
call :LOG Chassis profile: !CHASSISTYPE!
call :LOG Low-memory policy: !TBOK_LOW_MEMORY_POLICY!
call :LOG SysMain target: !TBOK_SYSMAIN_MODE!
call :LOG MMAgent target: !TBOK_MMAGENT_POLICY!
call :LOG Prefetch target: !TBOK_PREFETCH_POLICY!
call :LOG Application PreLaunch target: !TBOK_PRELAUNCH_POLICY!
call :LOG Hibernation target: !TBOK_HIBERNATION_POLICY!
call :LOG Page-file target: !TBOK_PAGEFILE_POLICY!
call :LOG Gaming power-plan target: !TBOK_POWERPLAN_POLICY!
if "!TBOK_BUILD_26300_9818_OR_NEWER!"=="1" call :LOG NOTICE: Build gate active - conflicting Gaming power-plan and power-throttling targets are excluded.

call :ShowAnalysisProgress 99 "Committing resolved policy targets"
set "TBOK_POLICY_ALREADY_RESOLVED=1"
call :ShowAnalysisProgress 100 "Optimization policy ready"
exit /b 0


:: Restore the original SystemRestorePointCreationFrequency value.

:RestorePointFrequency
setlocal DisableDelayedExpansion
call :LOG Restoring previous restore point frequency setting

if "%RestoreFrequencyExisted%"=="1" (
    "%SystemRoot%\System32\reg.exe" ADD "HKLM\Software\Microsoft\Windows NT\CurrentVersion\SystemRestore" ^
        /v SystemRestorePointCreationFrequency /t REG_DWORD ^
        /d "%RestoreFrequencyValue%" /f /reg:64 >>"%LOGFILE%" 2>&1
    if errorlevel 1 (
        endlocal
        call :LOG WARNING: Could not restore the previous SystemRestorePointCreationFrequency value.
        exit /b 1
    )
    endlocal
    call :LOG Restored the previous SystemRestorePointCreationFrequency value.
    exit /b 0
)
"%SystemRoot%\System32\reg.exe" delete "HKLM\Software\Microsoft\Windows NT\CurrentVersion\SystemRestore" ^
    /v SystemRestorePointCreationFrequency /f /reg:64 >>"%LOGFILE%" 2>&1
if errorlevel 1 (
    endlocal
    call :LOG WARNING: Could not remove the temporary SystemRestorePointCreationFrequency override.
    exit /b 1
)
endlocal
call :LOG Removed the temporary SystemRestorePointCreationFrequency override.
exit /b 0

:RestoreServiceAfterCleanup
:: Fix22: success is judged by the service state, not the net start exit code.
:: Windows can start a trigger-start service such as BITS on its own during cleanup,
:: and net start then reports an error even though the service is running.
if not "%~2"=="0" exit /b 0
"%SystemRoot%\System32\net.exe" start "%~1" >nul 2>&1
call :CleanupServiceRunning "%~1"
if errorlevel 1 (
    call :LOG NOTICE: Initial restart of service %~1 did not complete; waiting 5 seconds and retrying.
    "%SystemRoot%\System32\PING.EXE" -n 6 127.0.0.1 >nul
    "%SystemRoot%\System32\net.exe" start "%~1" >nul 2>&1
    call :CleanupServiceRunning "%~1"
)
if errorlevel 1 (
    "%SystemRoot%\System32\sc.exe" query "%~1" >>"%LOGFILE%" 2>&1
    call :LOG WARNING: Service %~1 was running before cleanup but could not be restarted after two attempts. Its current state is logged above.
    exit /b 1
)
call :LOG Restored service %~1 to its pre-cleanup running state.
exit /b 0

:CleanupServiceRunning
:: Fix22: returns 0 when the service is running or starting.
"%SystemRoot%\System32\sc.exe" query "%~1" 2>nul | "%SystemRoot%\System32\findstr.exe" /R /C:"STATE *: *[24] " >nul
exit /b %ERRORLEVEL%

:CleanupAppPresent
:: Fix22: returns 0 when any listed location exists, so BeardSweeper only cleans
:: applications that are installed. Paths that start with a drive letter are checked
:: as given; other paths are checked inside every user profile folder.
:: Usage: call :CleanupAppPresent "path1" ["path2" ...]
setlocal EnableExtensions DisableDelayedExpansion
set "CAP_FOUND="
:CleanupAppPresentNext
if "%~1"=="" goto :CleanupAppPresentDone
set "CAP_PATH=%~1"
if "%CAP_PATH:~1,1%"==":" (
    if exist "%CAP_PATH%" set "CAP_FOUND=1"
) else (
    for /d %%U in ("%SystemDrive%\Users\*") do if exist "%%~fU\%CAP_PATH%" set "CAP_FOUND=1"
)
shift
goto :CleanupAppPresentNext
:CleanupAppPresentDone
if defined CAP_FOUND (endlocal&exit /b 0)
endlocal&exit /b 1

:RunRemoteController
call :BuildRemoteController
set "BuildRemoteControllerRC=!ERRORLEVEL!"

if not "!BuildRemoteControllerRC!"=="0" (
    exit /b !BuildRemoteControllerRC!
)

:: Paths and argument text may contain literal exclamation marks.
:: Disable delayed expansion before reading or copying those values so CMD
:: does not interpret content between exclamation marks as variable names.
setlocal DisableDelayedExpansion

echo.
echo ================================================================
echo TBOK Remote Optimization
echo ================================================================
echo Destination : %TBOK_REMOTE_HOST%
echo Operations  : %TBOK_REMOTE_OPERATION_ARGS%
echo Insider check: Performed on target before Audit or Optimize changes
echo Local source: %TBOK_SCRIPT_PATH%
echo Local output: %TBOK_SCRIPT_DIR%
echo ================================================================
echo.

set "TBOK_LOCAL_OUTPUT_PATH=%TBOK_SCRIPT_DIR%"

:: Remove the trailing backslash before passing LocalOutputPath.
if "%TBOK_LOCAL_OUTPUT_PATH:~-1%"=="\" (
    set "TBOK_LOCAL_OUTPUT_PATH=%TBOK_LOCAL_OUTPUT_PATH:~0,-1%"
)

:: Export the exact values while delayed expansion is disabled.
:: PowerShell inherits these environment variables without CMD reparsing
:: literal exclamation marks in paths or argument text.
set "TBOK_REMOTE_SOURCE_ENV=%TBOK_SCRIPT_PATH%"
set "TBOK_REMOTE_HOST_ENV=%TBOK_REMOTE_HOST%"
set "TBOK_REMOTE_BATCH_ENV=%TBOK_SCRIPT_PATH%"
set "TBOK_REMOTE_OUTPUT_ENV=%TBOK_LOCAL_OUTPUT_PATH%"
set "TBOK_REMOTE_ARGS_ENV=%TBOK_REMOTE_OPERATION_ARGS%"

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "$prefix='::TBOK-REMOTE-PS::';" ^
    "try {" ^
    "    $payload=foreach($line in [System.IO.File]::ReadLines($env:TBOK_REMOTE_SOURCE_ENV)){" ^
    "        if($line.StartsWith($prefix,[System.StringComparison]::Ordinal)){$line.Substring($prefix.Length)}" ^
    "    };" ^
    "    if(-not $payload){throw 'The embedded remote-controller payload was not found.'};" ^
    "    $controller=[scriptblock]::Create(($payload -join [Environment]::NewLine));" ^
    "    $items=@(& $controller -ComputerName $env:TBOK_REMOTE_HOST_ENV -BatchPath $env:TBOK_REMOTE_BATCH_ENV -LocalOutputPath $env:TBOK_REMOTE_OUTPUT_ENV -ArgumentText $env:TBOK_REMOTE_ARGS_ENV *>&1);" ^
    "    $result=@($items | Where-Object { $null-ne$_ -and $_.PSObject.Properties['RecordType'] -and $_.RecordType -eq 'TBOKRemoteResult' } | Select-Object -Last 1);" ^
    "    $items | Where-Object { $null-eq$_ -or -not $_.PSObject.Properties['RecordType'] -or $_.RecordType -ne 'TBOKRemoteResult' } | ForEach-Object { Write-Output $_ };" ^
    "    if($result.Count-ne1){throw 'The remote controller did not return exactly one terminal result record.'};" ^
    "    Write-Output ('Remote result: Computer='+$result[0].ComputerName+'; ExitCode='+$result[0].ExitCode+'; TargetExitCode='+$result[0].TargetExitCode+'; Stage='+$result[0].FailureStage);" ^
    "    exit [int]$result[0].ExitCode" ^
    "} catch {" ^
    "    [Console]::Error.WriteLine(('ERROR: Remote controller execution failed: '+$_.Exception.Message));" ^
    "    exit 1" ^
    "}"

set "RemoteControllerRC=%ERRORLEVEL%"

set "TBOK_LOCAL_OUTPUT_PATH="
set "TBOK_REMOTE_SOURCE_ENV="
set "TBOK_REMOTE_HOST_ENV="
set "TBOK_REMOTE_BATCH_ENV="
set "TBOK_REMOTE_OUTPUT_ENV="
set "TBOK_REMOTE_ARGS_ENV="
set "TBOK_REMOTE_CONTROLLER_READY="

:: Export only the numeric return code while returning to the caller's
:: original delayed-expansion state.
endlocal & set "RemoteControllerRC=%RemoteControllerRC%"

if not "!RemoteControllerRC!"=="0" (
    echo.
    echo ERROR: Remote TBOK execution returned exit code !RemoteControllerRC!.
    exit /b !RemoteControllerRC!
)

echo.
echo Remote TBOK execution completed successfully.
echo Retrieved remote log file was saved beside the local batch file.
exit /b 0

:RunRemoteList
setlocal EnableExtensions DisableDelayedExpansion
set "RemoteListPath=%TBOK_REMOTE_LIST_FILE%"
if not exist "%RemoteListPath%" if exist "%TBOK_SCRIPT_DIR%%RemoteListPath%" set "RemoteListPath=%TBOK_SCRIPT_DIR%%RemoteListPath%"
if not exist "%RemoteListPath%" (
    echo ERROR: Remote computer-list file was not found.
    echo Requested file: %TBOK_REMOTE_LIST_FILE%
    endlocal
    exit /b 2
)
call :BuildRemoteController
if errorlevel 1 (endlocal&exit /b 12)
if not exist "%TBOK_SCRIPT_PATH%" (
    echo ERROR: The running script file could not be found after elevation.
    echo Script path: %TBOK_SCRIPT_PATH%
    endlocal
    exit /b 12
)
set "TBOK_REMOTE_LIST_PATH_ENV=%RemoteListPath%"
set "TBOK_REMOTE_BATCH_ENV=%TBOK_SCRIPT_PATH%"
set "TBOK_REMOTE_OUTPUT_ENV=%TBOK_SCRIPT_DIR%"
if "%TBOK_REMOTE_OUTPUT_ENV:~-1%"=="\" set "TBOK_REMOTE_OUTPUT_ENV=%TBOK_REMOTE_OUTPUT_ENV:~0,-1%"
set "TBOK_REMOTE_ARGS_ENV=%TBOK_REMOTE_OPERATION_ARGS%"
set "TBOK_REMOTE_THROTTLE=3"
if defined TBOK_REMOTEJOBS set "TBOK_REMOTE_THROTTLE=%TBOK_REMOTEJOBS%"
set "TBOK_REMOTE_TARGET_TIMEOUT=240"
if defined TBOK_REMOTETARGETTIMEOUT set "TBOK_REMOTE_TARGET_TIMEOUT=%TBOK_REMOTETARGETTIMEOUT%"
set "TBOK_REMOTE_CONTROLLER_TIMEOUT=255"
if defined TBOK_REMOTETIMEOUT set "TBOK_REMOTE_CONTROLLER_TIMEOUT=%TBOK_REMOTETIMEOUT%"
set "TBOK_REMOTE_TOTAL_TIMEOUT=0"
if defined TBOK_REMOTELISTTOTALTIMEOUT set "TBOK_REMOTE_TOTAL_TIMEOUT=%TBOK_REMOTELISTTOTALTIMEOUT%"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
 "$ErrorActionPreference='Stop';$source=[IO.File]::ReadAllLines($env:TBOK_REMOTE_BATCH_ENV);$controllerLines=@($source|Where-Object{$_.StartsWith('::TBOK-REMOTE-PS::')}|ForEach-Object{$_.Substring(18)});$listLines=@($source|Where-Object{$_.StartsWith('::TBOK-REMOTELIST-PS::')}|ForEach-Object{$_.Substring(22)});if(-not$controllerLines.Count){throw ('No readable ::TBOK-REMOTE-PS:: lines were extracted from '+$env:TBOK_REMOTE_BATCH_ENV)};if(-not$listLines.Count){throw ('No readable ::TBOK-REMOTELIST-PS:: lines were extracted from '+$env:TBOK_REMOTE_BATCH_ENV)};$controllerText=$controllerLines-join[Environment]::NewLine;$listScript=[scriptblock]::Create(($listLines-join[Environment]::NewLine));$t=3;$x=0;if([int]::TryParse($env:TBOK_REMOTE_THROTTLE,[ref]$x)){$t=$x};$target=240;$x=0;if([int]::TryParse($env:TBOK_REMOTE_TARGET_TIMEOUT,[ref]$x)){$target=$x};$controller=255;$x=0;if([int]::TryParse($env:TBOK_REMOTE_CONTROLLER_TIMEOUT,[ref]$x)){$controller=$x};$total=0;$x=0;if([int]::TryParse($env:TBOK_REMOTE_TOTAL_TIMEOUT,[ref]$x)){$total=$x};&$listScript -ListPath $env:TBOK_REMOTE_LIST_PATH_ENV -BatchPath $env:TBOK_REMOTE_BATCH_ENV -BaseOutputPath $env:TBOK_REMOTE_OUTPUT_ENV -ArgumentText $env:TBOK_REMOTE_ARGS_ENV -ControllerText $controllerText -Throttle $t -TargetTimeoutMinutes $target -ControllerTimeoutMinutes $controller -TotalTimeoutMinutes $total;exit [int]$LASTEXITCODE"
set "RemoteListRC=%ERRORLEVEL%"
endlocal & exit /b %RemoteListRC%

:RunSequenceOperation
:: Usage: call :RunSequenceOperation "Helper" "Description"
call :LOG Sequence operation: %~2
call :%~1
set "TBOK_OPERATION_RC=!ERRORLEVEL!"
if not "!TBOK_OPERATION_RC!"=="0" (
    call :LOG ERROR: %~2 returned exit code !TBOK_OPERATION_RC!.
    set "TBOK_SEQUENCE_FAILED=1"
    exit /b 1
)
call :LOG Sequence operation completed: %~2
exit /b 0

:StopServiceForCleanup
:: 0 = stopped by TBOK; 1 = not running; 2 = stop failed.
setlocal DisableDelayedExpansion
"%SystemRoot%\System32\sc.exe" query "%~1" 2>nul | findstr /R /C:"STATE *: *4 " >nul
if errorlevel 1 (endlocal & exit /b 1)
net.exe stop "%~1" /y >nul 2>&1
if errorlevel 1 (
    endlocal
    call :LOG WARNING: Service %~1 could not be stopped for cleanup.
    exit /b 2
)
endlocal
call :LOG Temporarily stopped service %~1 for cleanup.
exit /b 0

:UnlockHiddenPowerSettings
:: Expose settings that already define an Attributes value.
::
:: Return codes:
::   0 = Enumeration and all required writes/verifications succeeded.
::   1 = Enumeration, write, report generation, or verification failed.
if defined TBOK_POWER_SETTINGS_ALREADY_EXPOSED (
    call :LOG Power-setting visibility was already processed during this script session.
    exit /b 0
)

setlocal EnableExtensions DisableDelayedExpansion
set "TBOK_POWER_REPORT=%TEMP%\TBOK-PowerSettings-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"

if exist "%TBOK_POWER_REPORT%" (
    del /q "%TBOK_POWER_REPORT%" >nul 2>&1
)

call :LOG Unlocking hidden Power Plan attributes that expose configurable power settings.

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" ^
    -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "$root='Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Power\PowerSettings';" ^
    "$report=$env:TBOK_POWER_REPORT;" ^
    "$checked=0;" ^
    "$changed=0;" ^
    "$visible=0;" ^
    "$skipped=0;" ^
    "$failed=0;" ^
    "$warnings=[System.Collections.Generic.List[string]]::new();" ^
    "$missingAttributes=0;" ^
    "try {" ^
    "    $keys=@(Get-ChildItem -LiteralPath $root -Recurse -ErrorAction Stop);" ^
    "    foreach($key in $keys) {" ^
    "        if($key.Name -like '*\DefaultPowerSchemeValues*') {" ^
    "            $skipped++;" ^
    "            continue;" ^
    "        };" ^
    "        try {" ^
    "            $properties=Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction Stop;" ^
    "            $attributeProperty=$properties.PSObject.Properties['Attributes'];" ^
    "            if($null -eq $attributeProperty){$skipped++;$missingAttributes++;continue};" ^
    "            $attribute=$attributeProperty.Value;" ^
    "        } catch {" ^
    "            $failed++;" ^
    "            $warnings.Add($key.Name + ': existing Attributes value could not be read: ' + $_.Exception.Message);" ^
    "            continue;" ^
    "        };" ^
    "        $checked++;" ^
    "        if([uint32]$attribute -eq 2) {" ^
    "            $visible++;" ^
    "            continue;" ^
    "        };" ^
    "        try {" ^
    "            Set-ItemProperty -LiteralPath $key.PSPath -Name Attributes -Type DWord -Value 2 -ErrorAction Stop;" ^
    "            $verified=Get-ItemPropertyValue -LiteralPath $key.PSPath -Name Attributes -ErrorAction Stop;" ^
    "            if([uint32]$verified -eq 2) {" ^
    "                $changed++;" ^
    "            } else {" ^
    "                $failed++;" ^
    "                $warnings.Add($key.Name + ': verification did not return 2.');" ^
    "            };" ^
    "        } catch {" ^
    "            $failed++;" ^
    "            $warnings.Add($key.Name + ': ' + $_.Exception.Message);" ^
    "        };" ^
    "    };" ^
    "} catch {" ^
    "    $failed++;" ^
    "    $warnings.Add('PowerSettings enumeration failed: ' + $_.Exception.Message);" ^
    "};" ^
    "$reportLines=@(" ^
    "    'CHECKED=' + $checked;" ^
    "    'CHANGED=' + $changed;" ^
    "    'VISIBLE=' + $visible;" ^
    "    'SKIPPED=' + $skipped;" ^
    "    'MISSING_ATTRIBUTES=' + $missingAttributes;" ^
    "    'FAILED=' + $failed" ^
    ");" ^
    "foreach($warning in $warnings) {" ^
    "    $reportLines += 'WARNING=' + $warning;" ^
    "};" ^
    "[IO.File]::WriteAllLines($report,$reportLines,[Text.Encoding]::ASCII);" ^
    "if($failed -gt 0){exit 1}else{exit 0}"

set "PowerSettingsRC=%ERRORLEVEL%"
set "PowerKeysChecked="
set "PowerSettingsChanged="
set "PowerSettingsVisible="
set "PowerSettingsSkipped="
set "PowerSettingsFailed="
set "PowerReportParsed=0"

if exist "%TBOK_POWER_REPORT%" (
    for /f "usebackq tokens=1,* delims==" %%A in ("%TBOK_POWER_REPORT%") do (
        if /I "%%A"=="CHECKED" (
            set "PowerKeysChecked=%%B"
            set "PowerReportParsed=1"
        )
        if /I "%%A"=="CHANGED" set "PowerSettingsChanged=%%B"
        if /I "%%A"=="VISIBLE" set "PowerSettingsVisible=%%B"
        if /I "%%A"=="SKIPPED" set "PowerSettingsSkipped=%%B"
        if /I "%%A"=="FAILED" set "PowerSettingsFailed=%%B"
        if /I "%%A"=="WARNING" call :LOG WARNING: Power-setting visibility: %%B
    )
    del /q "%TBOK_POWER_REPORT%" >nul 2>&1
)

if not "%PowerReportParsed%"=="1" (
    endlocal
    call :LOG WARNING: The power-setting visibility report could not be parsed.
    exit /b 1
)

if not defined PowerKeysChecked set "PowerKeysChecked=0"
if not defined PowerSettingsChanged set "PowerSettingsChanged=0"
if not defined PowerSettingsVisible set "PowerSettingsVisible=0"
if not defined PowerSettingsSkipped set "PowerSettingsSkipped=0"
if not defined PowerSettingsFailed set "PowerSettingsFailed=0"

call :LOG Power-setting visibility results:
call :LOG Registry keys checked: %PowerKeysChecked%
call :LOG Newly exposed: %PowerSettingsChanged%
call :LOG Already visible: %PowerSettingsVisible%
call :LOG Skipped: %PowerSettingsSkipped%
call :LOG Failed: %PowerSettingsFailed%

if not "%PowerSettingsRC%"=="0" (
    endlocal
    call :LOG WARNING: One or more power settings could not be exposed or verified.
    exit /b 1
)

if not "%PowerSettingsFailed%"=="0" (
    endlocal
    call :LOG WARNING: One or more power-setting Attributes values failed verification.
    exit /b 1
)

endlocal & set "TBOK_POWER_SETTINGS_ALREADY_EXPOSED=1"
call :LOG Available hidden power-plan settings were exposed successfully.
exit /b 0

:END-SCRIPT-HELPERS

:TBOK-MAIN
:: Main startup, argument parsing, menu routing, and operation entry points begin here.
::enable extended script logic and delayed expansion
setlocal EnableExtensions EnableDelayedExpansion

call :DetectRemoteRequest %*
set "RemoteDetectionRC=!ERRORLEVEL!"
if not "!RemoteDetectionRC!"=="0" (
    echo ERROR: The remote-execution request is invalid.
    exit /b !RemoteDetectionRC!
)

if defined TBOK_REMOTE_LIST_FILE (
    call :RunRemoteList
    set "RemoteExecutionRC=!ERRORLEVEL!"
    exit /b !RemoteExecutionRC!
)

if defined TBOK_REMOTE_HOST (
    call :RunRemoteController
    set "RemoteExecutionRC=!ERRORLEVEL!"
    exit /b !RemoteExecutionRC!
)

:LogFile
:: Reuse newest logfile for this computer unless /NEWLOG was specified.
::Log stored in current script directory with computername, date, time stamped info for multi-pc deployments or multi-run
set "TBOK_TIMESTAMP="

for /f "delims=" %%A in ('powershell.exe -NoLogo -NoProfile -NonInteractive -Command "Get-Date -Format yyyyMMdd-HHmmss"') do (
    set "TBOK_TIMESTAMP=%%A"
)

if not defined TBOK_TIMESTAMP (
    set "TBOK_TIMESTAMP=%RANDOM%-%RANDOM%"
)
set "TBOK_NEWLOG_REQUESTED=0"

for %%A in (%*) do (
    if /I "%%~A"=="/NEWLOG" (
        set "TBOK_NEWLOG_REQUESTED=1"
    )
)
set "TBOK_LOG_WAS_CREATED=0"
set "LOGFILE="

:: User explicitly requested a fresh logfile.
if "!TBOK_NEWLOG_REQUESTED!"=="0" (
    for /f "usebackq delims=" %%L in (`
    dir /b /a-d /o-d "%TBOK_SCRIPT_DIR%TBOKwinOptimizer-%COMPUTERNAME%-*.log" 2^>nul
`) do (
        if not defined LOGFILE (
            set "LOGFILE=%TBOK_SCRIPT_DIR%%%L"
        )
    )
)
if not defined LOGFILE (
    set "LOGFILE=%TBOK_SCRIPT_DIR%TBOKwinOptimizer-%COMPUTERNAME%-!TBOK_TIMESTAMP!.log"
    set "TBOK_LOG_WAS_CREATED=1"
)
if not exist "!LOGFILE!" (
    >"!LOGFILE!" echo([%DATE% %TIME%] TBOK logfile created.
    set "TBOK_LOG_WAS_CREATED=1"
)
if "!TBOK_LOG_WAS_CREATED!"=="0" (
    >>"!LOGFILE!" echo(
    >>"!LOGFILE!" echo([%DATE% %TIME%] ================================================================
    >>"!LOGFILE!" echo([%DATE% %TIME%] Continuing TBOK execution in the existing logfile.
    >>"!LOGFILE!" echo([%DATE% %TIME%] Version %VERSION% %VERDATE%
    >>"!LOGFILE!" echo([%DATE% %TIME%] ================================================================
)
>>"!LOGFILE!" echo([!DATE! !TIME!] TBOK RUN START Version !VERSION! !VERDATE! on %COMPUTERNAME%.
if "!TBOK_NEWLOG_REQUESTED!"=="1" (
    set "TBOK_LOG_MODE_DISPLAY=New Log Requested"
) else if "!TBOK_LOG_WAS_CREATED!"=="1" (
    set "TBOK_LOG_MODE_DISPLAY=New Log Created"
) else (
    set "TBOK_LOG_MODE_DISPLAY=Log Reuse Enabled"
)
set "TBOK_LOG_WAS_CREATED="

:: Broad registry exports are no longer created. The restore point and the generated
:: Undo package are the rollback methods.

:: Record PowerShell environment details in the log only.
call :ShowAnalysisProgress 4 "Recording Windows PowerShell environment details"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$v=$PSVersionTable.PSVersion;" ^
    "Write-Output ('Windows PowerShell '+$v.ToString()+' requirement check passed.');" ^
    "$effectivePolicy=Get-ExecutionPolicy;" ^
    "$policyList=@(Get-ExecutionPolicy -List);" ^
    "$definedPolicies=@($policyList | Where-Object { $_.ExecutionPolicy -ne 'Undefined' });" ^
    "if($effectivePolicy -eq 'Restricted' -and $definedPolicies.Count -eq 0){Write-Output 'Effective execution policy: Restricted (Windows PowerShell default; no scope explicitly defines a policy).'}else{Write-Output ('Effective execution policy: '+$effectivePolicy)};" ^
    "$policyList | ForEach-Object {" ^
    "    Write-Output ('Execution policy '+$_.Scope+'='+$_.ExecutionPolicy)" ^
    "}" >>"!LOGFILE!" 2>&1

set "TBOK_RESTORE_POINT_FAILED=0"
set "TBOK_STATE_ROOT=%ProgramData%\TBOK\Rollback\Baseline\OriginalState"
set "TBOK_STATE_MANIFEST=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\manifest.jsonl"
set "TBOK_STATE_INDEX=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\captured.index"
set "TBOK_STATE_FORMAT=2"
set "TBOK_EXTENDED_STATE=%ProgramData%\TBOK\Rollback\Baseline\OriginalState\extended-state.clixml"

:: Initialize the consolidated service and scheduled-task queues.
call :InitializeTemporaryPlans

:: Continue to command-line switch parsing.
goto :Switches

:Switches
set "TBOK_RUN_AUDIT="
set "TBOK_RUN_OPTIMIZE="
set "TBOK_RUN_CLEANUP="
set "TBOK_RUN_GAMING="
set "TBOK_RUN_WINGET="
set "TBOK_RUN_UNDO="
set "TBOK_RUN_EXIT="
set "TBOK_RUN_RESTART="
set "TBOK_ARGUMENT_ERROR=0"
set "TBOK_FINAL_RC=0"

if "%~1"=="" goto :MENU

:ParseNextArgument
if "%~1"=="" goto :ArgumentsParsed

if /I "%~1"=="/AUDIT" (
    set "TBOK_RUN_AUDIT=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/OPTIMIZE" (
    set "TBOK_RUN_OPTIMIZE=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/CLEANUP" (
    set "TBOK_RUN_CLEANUP=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/GAMING" (
    set "TBOK_RUN_GAMING=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/WINGET" (
    set "TBOK_RUN_WINGET=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/UNDO" (
    set "TBOK_RUN_UNDO=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/RESTART" (
    set "TBOK_RUN_RESTART=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/ALLOWFORCECLOSE" (
    set "TBOK_ALLOWFORCECLOSE=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/RESETEXPLORERVIEWS" (
    set "TBOK_RESET_EXPLORERVIEWS=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/EXIT" (
    set "TBOK_RUN_EXIT=1"
    shift
    goto :ParseNextArgument
)
if /I "%~1"=="/NEWLOG" (
    shift
    goto :ParseNextArgument
)
call :LOG ERROR: Unknown command-line option: %~1
set "TBOK_ARGUMENT_ERROR=1"
shift
goto :ParseNextArgument

:ArgumentsParsed
if "!TBOK_ARGUMENT_ERROR!"=="1" (
    call :LOG ERROR: The requested command-line sequence was not started because one or more options were invalid.
    set "TBOK_FINAL_RC=2"
    goto :EXIT
)
if defined TBOK_RUN_EXIT (
    if defined TBOK_RUN_AUDIT (
        call :LOG ERROR: /EXIT cannot be combined with operation switches.
        set "TBOK_FINAL_RC=2"
        goto :EXIT
    )
    if defined TBOK_RUN_OPTIMIZE (
        call :LOG ERROR: /EXIT cannot be combined with operation switches.
        set "TBOK_FINAL_RC=2"
        goto :EXIT
    )
    if defined TBOK_RUN_CLEANUP (
        call :LOG ERROR: /EXIT cannot be combined with operation switches.
        set "TBOK_FINAL_RC=2"
        goto :EXIT
    )
    if defined TBOK_RUN_GAMING (
        call :LOG ERROR: /EXIT cannot be combined with operation switches.
        set "TBOK_FINAL_RC=2"
        goto :EXIT
    )
    if defined TBOK_RUN_UNDO (
        call :LOG ERROR: /EXIT cannot be combined with operation switches.
        set "TBOK_FINAL_RC=2"
        goto :EXIT
    )
    if defined TBOK_RUN_WINGET (
        call :LOG ERROR: /EXIT cannot be combined with operation switches.
        set "TBOK_FINAL_RC=2"
        goto :EXIT
    )
    goto :EXIT
)
if defined TBOK_RUN_AUDIT goto :NonInteractiveSequence
if defined TBOK_RUN_OPTIMIZE goto :NonInteractiveSequence
if defined TBOK_RUN_CLEANUP goto :NonInteractiveSequence
if defined TBOK_RUN_GAMING goto :NonInteractiveSequence
if defined TBOK_RUN_WINGET goto :NonInteractiveSequence
if defined TBOK_RUN_UNDO goto :NonInteractiveSequence
goto :MENU

:NonInteractiveSequence
::allows multiple run types to be done in sequence with a single command line
set "TBOK_NONINTERACTIVE=1"
set "TBOK_SEQUENCE_ACTIVE=1"
set "TBOK_SEQUENCE_FAILED=0"

call :LOG ================================================================
call :LOG Starting requested noninteractive operation sequence
call :LOG ================================================================

if defined TBOK_RUN_AUDIT (
    call :LOG Sequence operation: Read-only workstation audit
    call :RunAudit
    set "AuditRC=!ERRORLEVEL!"

    if "!AuditRC!"=="0" (
        call :LOG Sequence operation completed: Read-only workstation audit
    ) else if "!AuditRC!"=="1" (
        call :LOG NOTICE: Read-only workstation audit completed with findings or incomplete checks.
    ) else (
        call :LOG ERROR: Read-only workstation audit could not complete. Exit code !AuditRC!.
        set "TBOK_SEQUENCE_FAILED=1"
    )
)

if defined TBOK_RUN_OPTIMIZE (
    call :RunSequenceOperation "SYSTEMTWEAKS" "System and user optimizations"
)

if defined TBOK_RUN_CLEANUP (
    call :RunSequenceOperation "BeardSweeper" "BeardSweeper cleanup"
)

if defined TBOK_RUN_GAMING (
    call :RunSequenceOperation "GamingTweaks" "Gaming optimizations"
)

if defined TBOK_RUN_WINGET (
    call :RunSequenceOperation "WinGet" "WinGet application updates"
)

if defined TBOK_RUN_UNDO (
    call :RunSequenceOperation "RunGeneratedUndoPackage" "Generated original-state Undo"
)

call :LOG ================================================================
if "!TBOK_SEQUENCE_FAILED!"=="1" (
    call :LOG WARNING: The requested operation sequence completed with one or more failures.
) else (
    call :LOG Requested operation sequence completed successfully.
)
call :LOG ================================================================

if "!TBOK_SEQUENCE_FAILED!"=="1" (
    set "TBOK_FINAL_RC=1"
) else (
    set "TBOK_FINAL_RC=0"
)
set "TBOK_OPERATION_RC="
set "TBOK_SEQUENCE_ACTIVE="
set "TBOK_RUN_AUDIT="
set "TBOK_RUN_OPTIMIZE="
set "TBOK_RUN_CLEANUP="
set "TBOK_RUN_GAMING="
set "TBOK_RUN_WINGET="
set "TBOK_RUN_UNDO="
set "TBOK_RUN_EXIT="
set "TBOK_ARGUMENT_ERROR="
goto :Finished

:MenuRow
setlocal EnableDelayedExpansion
set "TBOK_MENU_TEXT=  %~1. %~2"
set "TBOK_MENU_RIGHT=%~3"
set "TBOK_MENU_PAD=                                                      "
if not "!TBOK_MENU_TEXT:~54,1!"=="" (
    echo(!CLR_OPTION! * !TBOK_MENU_TEXT!
    echo(!CLR_OPTION! *                                                      *        !TBOK_MENU_RIGHT!
) else (
    set "TBOK_MENU_TEXT=!TBOK_MENU_TEXT!!TBOK_MENU_PAD!"
    echo(!CLR_OPTION! *!TBOK_MENU_TEXT:~0,54!*        !TBOK_MENU_RIGHT!
)
endlocal
exit /b 0

:ToolsMenu
cls
<nul set /p "=!CLR_TITLE!"
echo ================================================================
echo TBOK Tools
call :ToolsMenuRow "1" "Update apps using winget" ""
call :ToolsMenuRow "2" "Select Windows right-click context menu" ""
call :ToolsMenuRow "3" "Enable or Disable Detailed Startup and Shutdown status" ""
call :ToolsMenuRow "4" "Toggle File Explorer Start Page" ""
call :ToolsMenuRow "5" "Enable or Disable Taskbar End Task" ""
call :ToolsMenuRow "6" "Enable or Disable AutoEndTasks - force-close at sign-out" ""
call :ToolsMenuRow "7" "Return to main menu" ""
<nul set /p "=!CLR_TITLE!"
echo ================================================================
<nul set /p "=!CLR_RESET!"
"%SystemRoot%\System32\choice.exe" /C 1234567 /N /M "Select option: "
set "TBOK_TOOLS_CHOICE=!ERRORLEVEL!"
set "TBOK_CAPTURE_OP=TOOLS"
if "!TBOK_TOOLS_CHOICE!"=="1" (
    echo Starting WinGet application updates. Package output will be displayed below.
    call :WinGet
    set "TBOK_TOOLS_RC=!ERRORLEVEL!"
    call :LOG Tools WinGet exit code !TBOK_TOOLS_RC!.
    if not "!TBOK_TOOLS_RC!"=="0" echo WinGet reported a failure. Review the logfile.
    pause
    goto :ToolsMenu
)
if "!TBOK_TOOLS_CHOICE!"=="2" (
    call :ToggleWindowsContextMenu
    set "TBOK_TOOLS_RC=!ERRORLEVEL!"
    call :LOG Tools context-menu toggle exit code !TBOK_TOOLS_RC!.
    call :CommitToolsCaptures
    if not "!TBOK_TOOLS_RC!"=="0" echo Context menu toggle failed. Review the logfile.
    pause
    goto :ToolsMenu
)
if "!TBOK_TOOLS_CHOICE!"=="3" (
    echo Checking detailed startup and shutdown status...
    call :ToggleDetailedStartupShutdownStatus
    set "TBOK_TOOLS_RC=!ERRORLEVEL!"
    call :LOG Tools detailed startup and shutdown status toggle exit code !TBOK_TOOLS_RC!.
    call :CommitToolsCaptures
    if not "!TBOK_TOOLS_RC!"=="0" echo Detailed status toggle failed. Review the logfile.
    pause
    goto :ToolsMenu
)
if "!TBOK_TOOLS_CHOICE!"=="4" (
    echo Checking File Explorer start page...
    call :ToggleToolsExplorerStartPage
    set "TBOK_TOOLS_RC=!ERRORLEVEL!"
    call :LOG Tools Explorer start page toggle exit code !TBOK_TOOLS_RC!.
    call :CommitToolsCaptures
    if not "!TBOK_TOOLS_RC!"=="0" echo Explorer start page toggle failed. Review the logfile.
    pause
    goto :ToolsMenu
)
if "!TBOK_TOOLS_CHOICE!"=="5" (
    echo Checking Taskbar End Task preference...
    call :ToggleToolsTaskbarEndTask
    set "TBOK_TOOLS_RC=!ERRORLEVEL!"
    call :LOG Tools Taskbar End Task toggle exit code !TBOK_TOOLS_RC!.
    call :CommitToolsCaptures
    if not "!TBOK_TOOLS_RC!"=="0" echo Taskbar End Task toggle failed. Review the logfile.
    pause
    goto :ToolsMenu
)
if "!TBOK_TOOLS_CHOICE!"=="6" (
    echo Checking AutoEndTasks preference...
    call :ToggleToolsAutoEndTasks
    set "TBOK_TOOLS_RC=!ERRORLEVEL!"
    call :LOG Tools AutoEndTasks toggle exit code !TBOK_TOOLS_RC!.
    call :CommitToolsCaptures
    if not "!TBOK_TOOLS_RC!"=="0" echo AutoEndTasks toggle failed. Review the logfile.
    pause
    goto :ToolsMenu
)
if "!TBOK_TOOLS_CHOICE!"=="7" exit /b 0
exit /b 0

:ToolsMenuRow
setlocal EnableExtensions EnableDelayedExpansion
set "TBOK_TOOLS_ROW=  %~1. %~2"
set "TBOK_TOOLS_ROW_PAD=                                                              "
if not "!TBOK_TOOLS_ROW:~62,1!"=="" (
    echo(!CLR_WARN!* Tools menu label exceeds 62 columns: !TBOK_TOOLS_ROW!!CLR_RESET!
    endlocal & exit /b 1
)
set "TBOK_TOOLS_ROW=!TBOK_TOOLS_ROW!!TBOK_TOOLS_ROW_PAD!"
if "%~1"=="7" (
    echo(!CLR_GREEN!*!TBOK_TOOLS_ROW:~0,62!*!CLR_RESET!
) else (
    echo(!CLR_OPTION!*!TBOK_TOOLS_ROW:~0,62!*!CLR_RESET!
)
endlocal
exit /b 0

:: Resolve one interactive Explorer owner SID; never assume elevated HKCU.
:ResolveToolsInteractiveSID
set "TBOK_TOOLS_SID="
set "TBOK_TOOLS_SID_REPORT=%TEMP%\TBOK-InteractiveSID-%RANDOM%-%RANDOM%.txt"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';try{$sids=@(Get-CimInstance Win32_Process -Filter 'Name=''explorer.exe''' -ErrorAction Stop | ForEach-Object { $r=Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid -ErrorAction Stop; if($r.ReturnValue -eq 0 -and $r.Sid -match '^S-1-(5-21|12-1)-'){ $r.Sid } } | Sort-Object -Unique);if($sids.Count -ne 1){throw ('Expected exactly one interactive Explorer owner SID; found '+$sids.Count)};$sid=$sids[0];$p=Get-CimInstance Win32_UserProfile -Filter ('SID='''+$sid+'''') -ErrorAction Stop;if(-not $p -or $p.Special -or -not $p.Loaded){throw 'Interactive user profile is not loaded or is special'};Write-Output ('SID='+$sid);exit 0}catch{Write-Output ('ERROR='+$_.Exception.Message);exit 1}" >"!TBOK_TOOLS_SID_REPORT!" 2>&1
set "TBOK_TOOLS_SID_RC=!ERRORLEVEL!"
if exist "!TBOK_TOOLS_SID_REPORT!" (
    for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_TOOLS_SID_REPORT!") do (
        if /I "%%A"=="SID" set "TBOK_TOOLS_SID=%%B"
        if /I "%%A"=="ERROR" call :LOG ERROR: Interactive SID resolution: %%B
    )
    type "!TBOK_TOOLS_SID_REPORT!" >>"!LOGFILE!"
    del /q "!TBOK_TOOLS_SID_REPORT!" >nul 2>&1
)
set "TBOK_TOOLS_SID_REPORT="
if not "!TBOK_TOOLS_SID_RC!"=="0" exit /b 1
if not defined TBOK_TOOLS_SID exit /b 1
"%SystemRoot%\System32\reg.exe" QUERY "HKU\!TBOK_TOOLS_SID!" >nul 2>&1
if errorlevel 1 (call :LOG ERROR: Interactive user registry hive is not loaded.&exit /b 1)
call :LOG Tools interactive user SID: !TBOK_TOOLS_SID!.
exit /b 0

:: Verify an empty REG_SZ default value using the same typed check as TBOK Optimize.
:CheckToolsClassicKey
setlocal DisableDelayedExpansion
set "TBOK_TOOLS_CHECK_PATH=%~1"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';try{$p=$env:TBOK_TOOLS_CHECK_PATH.Split('\',3);if($p.Count-ne3-or$p[0]-ne'HKU'){exit 2};$base=[Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::Users,[Microsoft.Win32.RegistryView]::Default);try{$key=$base.OpenSubKey($p[1]+'\'+$p[2],$false);if(-not$key){exit 1};try{if($key.SubKeyCount -ne 0){exit 2};$names=@($key.GetValueNames());if($names.Count-ne1-or$names[0]-ne''-or$key.GetValueKind('')-ne[Microsoft.Win32.RegistryValueKind]::String-or[string]$key.GetValue('')-cne''){exit 2};exit 0}finally{$key.Dispose()}}finally{$base.Dispose()}}catch{exit 2}" >nul 2>>"%LOGFILE%"
set "TBOK_TOOLS_CHECK_RC=%ERRORLEVEL%"
endlocal & exit /b %TBOK_TOOLS_CHECK_RC%

:ToggleWindowsContextMenu
 echo.
 echo Checking interactive user and current context-menu configuration...
 call :ResolveToolsInteractiveSID
 if errorlevel 1 (echo ERROR: Could not resolve one interactive user.&exit /b 1)
 set "TBOK_TOOLS_BASE=HKU\!TBOK_TOOLS_SID!"
 set "TBOK_TOOLS_CLASSIC1=!TBOK_TOOLS_BASE!\SOFTWARE\CLASSES\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32"
 set "TBOK_TOOLS_CLASSIC2=!TBOK_TOOLS_BASE!\SOFTWARE\CLASSES\CLSID\{51668040-5e31-4023-bbe3-149163bd80f1}\InprocServer32"
 call :IsPostKB5132061ContextMenuBuild
 set "TBOK_TOOLS_SECONDARY=0"
 if not errorlevel 1 set "TBOK_TOOLS_SECONDARY=1"
 call :CheckToolsClassicKey "!TBOK_TOOLS_CLASSIC1!"
 set "TBOK_TOOLS_STATE1=!ERRORLEVEL!"
 call :CheckToolsClassicKey "!TBOK_TOOLS_CLASSIC2!"
 set "TBOK_TOOLS_STATE2=!ERRORLEVEL!"
 if "!TBOK_TOOLS_STATE1!"=="2" (echo ERROR: Classic override contains unexpected data. No changes made.&exit /b 1)
 if "!TBOK_TOOLS_STATE2!"=="2" (echo ERROR: Secondary override contains unexpected data. No changes made.&exit /b 1)
 echo.
 if "!TBOK_TOOLS_STATE1!"=="0" if "!TBOK_TOOLS_STATE2!"=="0" echo Current: Both overrides enabled (conflicting configuration).
 if "!TBOK_TOOLS_STATE1!"=="0" if "!TBOK_TOOLS_STATE2!"=="1" echo Current: Classic right-click menu.
 if "!TBOK_TOOLS_STATE1!"=="1" if "!TBOK_TOOLS_STATE2!"=="0" echo Current: New Windows 11 override.
 if "!TBOK_TOOLS_STATE1!"=="1" if "!TBOK_TOOLS_STATE2!"=="1" echo Current: Original Windows 11 menu (no override).
 echo.
 echo 1. Classic right-click context menu
 echo 2. Original Windows 11 context menu
 if "!TBOK_TOOLS_SECONDARY!"=="1" (echo 3. New Windows 11 context menu ^(build-dependent override^)) else (echo 3. New Windows 11 context menu ^(not supported on this build^))
 echo 4. Cancel
 "%SystemRoot%\System32\choice.exe" /C 1234 /N /M "Select context-menu mode: "
 set "TBOK_TOOLS_MODE=!ERRORLEVEL!"
 if "!TBOK_TOOLS_MODE!"=="4" (echo No changes made.&exit /b 0)
 if "!TBOK_TOOLS_MODE!"=="3" if "!TBOK_TOOLS_SECONDARY!"=="0" (echo This Windows build does not support the New override.&exit /b 1)
 if not "!TBOK_TOOLS_MODE!"=="1" if not "!TBOK_TOOLS_MODE!"=="2" if not "!TBOK_TOOLS_MODE!"=="3" exit /b 1
 echo Applying selected context-menu mode for !TBOK_TOOLS_SID!...
 call :LOG Tools context-menu selected mode !TBOK_TOOLS_MODE! for !TBOK_TOOLS_SID!.
 if "!TBOK_TOOLS_STATE1!"=="0" if not "!TBOK_TOOLS_MODE!"=="1" (
     echo Removing Classic override...
     call :DeleteRegistryKeyIfPresent "!TBOK_TOOLS_CLASSIC1!" "Interactive Classic context-menu override"
     if errorlevel 1 exit /b 1
 )
 if "!TBOK_TOOLS_STATE2!"=="0" if not "!TBOK_TOOLS_MODE!"=="3" (
     echo Removing New override...
     call :DeleteRegistryKeyIfPresent "!TBOK_TOOLS_CLASSIC2!" "Interactive New context-menu override"
     if errorlevel 1 exit /b 1
 )
 if "!TBOK_TOOLS_MODE!"=="1" (
     echo Enabling Classic context menu...
     call :EnsureRegistryKey "!TBOK_TOOLS_CLASSIC1!" "Interactive Classic context-menu override"
     if errorlevel 1 exit /b 1
     call :SetRegistryDefaultStringEmpty "!TBOK_TOOLS_CLASSIC1!" "Interactive Classic context-menu default"
     if errorlevel 1 exit /b 1
 )
 if "!TBOK_TOOLS_MODE!"=="3" (
     echo Enabling build-dependent New context-menu override...
     call :EnsureRegistryKey "!TBOK_TOOLS_CLASSIC2!" "Interactive New context-menu override"
     if errorlevel 1 exit /b 1
     call :SetRegistryDefaultStringEmpty "!TBOK_TOOLS_CLASSIC2!" "Interactive New context-menu default"
     if errorlevel 1 exit /b 1
 )
 if "!TBOK_TOOLS_MODE!"=="1" if "!TBOK_TOOLS_STATE2!"=="0" (
     echo Removing conflicting New override...
     call :DeleteRegistryKeyIfPresent "!TBOK_TOOLS_CLASSIC2!" "Interactive New context-menu override"
     if errorlevel 1 exit /b 1
 )
 if "!TBOK_TOOLS_MODE!"=="3" if "!TBOK_TOOLS_STATE1!"=="0" (
     echo Removing conflicting Classic override...
     call :DeleteRegistryKeyIfPresent "!TBOK_TOOLS_CLASSIC1!" "Interactive Classic context-menu override"
     if errorlevel 1 exit /b 1
 )
 echo Verifying registry settings...
 call :CheckToolsClassicKey "!TBOK_TOOLS_CLASSIC1!"
 set "TBOK_TOOLS_VERIFY1=!ERRORLEVEL!"
 call :CheckToolsClassicKey "!TBOK_TOOLS_CLASSIC2!"
 set "TBOK_TOOLS_VERIFY2=!ERRORLEVEL!"
 if "!TBOK_TOOLS_MODE!"=="1" if not "!TBOK_TOOLS_VERIFY1!!TBOK_TOOLS_VERIFY2!"=="01" (echo ERROR: Classic verification failed.&exit /b 1)
 if "!TBOK_TOOLS_MODE!"=="2" if not "!TBOK_TOOLS_VERIFY1!!TBOK_TOOLS_VERIFY2!"=="11" (echo ERROR: Original verification failed.&exit /b 1)
 if "!TBOK_TOOLS_MODE!"=="3" if not "!TBOK_TOOLS_VERIFY1!!TBOK_TOOLS_VERIFY2!"=="10" (echo ERROR: New override verification failed.&exit /b 1)
 echo Registry configuration verified. Restarting Explorer...
 call :RestartExplorerAfterContextMenuChange
 if errorlevel 1 (echo WARNING: Explorer restart failed; sign out and back in.&exit /b 1)
 echo Context-menu configuration completed successfully.
 exit /b 0
:: Toggle only the interactive user's Explorer LaunchTo setting (1=This PC, 2=Home).
:ToggleToolsExplorerStartPage
call :ResolveToolsInteractiveSID
if errorlevel 1 (echo ERROR: Interactive user could not be resolved.&exit /b 1)
set "TBOK_TOOLS_PREF_PATH=HKU\!TBOK_TOOLS_SID!\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
set "TBOK_TOOLS_PREF_NAME=LaunchTo"
call :ReadToolsPreferenceDWORD
if errorlevel 1 (echo ERROR: Could not read Explorer LaunchTo setting.&exit /b 1)
if "!TBOK_TOOLS_PREF_VALUE!"=="1" (
    echo Current Explorer start page: This PC. Switching to Home...
    set "TBOK_TOOLS_PREF_TARGET=2"
) else (
    if "!TBOK_TOOLS_PREF_VALUE!"=="2" (
        echo Current Explorer start page: Home. Switching to This PC...
    ) else (
        echo Explorer start page is not configured as This PC or Home. Setting This PC...
    )
    set "TBOK_TOOLS_PREF_TARGET=1"
)
call :ApplyToolsPreferenceDWORD
exit /b !ERRORLEVEL!

:: Toggle only the interactive user's Taskbar End Task setting.
:ToggleToolsTaskbarEndTask
call :ResolveToolsInteractiveSID
if errorlevel 1 (echo ERROR: Interactive user could not be resolved.&exit /b 1)
set "TBOK_TOOLS_PREF_PATH=HKU\!TBOK_TOOLS_SID!\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings"
set "TBOK_TOOLS_PREF_NAME=TaskbarEndTask"
call :ReadToolsPreferenceDWORD
if errorlevel 1 (echo ERROR: Could not read Taskbar End Task setting.&exit /b 1)
if "!TBOK_TOOLS_PREF_VALUE!"=="1" (
    echo Current Taskbar End Task: Enabled. Disabling...
    set "TBOK_TOOLS_PREF_TARGET=0"
) else (
    echo Current Taskbar End Task: Disabled or not configured. Enabling...
    set "TBOK_TOOLS_PREF_TARGET=1"
)
call :ApplyToolsPreferenceDWORD
exit /b !ERRORLEVEL!

:: Toggle only the interactive user's AutoEndTasks setting.
:: Enabled  = REG_SZ "1": Windows closes apps that block sign-out or shutdown without a save prompt.
:: Disabled = value removed: the Windows default, so apps can prompt to save.
:ToggleToolsAutoEndTasks
call :ResolveToolsInteractiveSID
if errorlevel 1 (echo ERROR: Interactive user could not be resolved.&exit /b 1)
set "TBOK_TOOLS_AET_PATH=HKU\!TBOK_TOOLS_SID!\Control Panel\Desktop"
set "TBOK_TOOLS_AET_CURRENT=MISSING"
for /f "skip=2 tokens=1,2,*" %%A in ('%SystemRoot%\System32\reg.exe query "!TBOK_TOOLS_AET_PATH!" /v AutoEndTasks 2^>nul') do if /I "%%A"=="AutoEndTasks" set "TBOK_TOOLS_AET_CURRENT=%%C"
if "!TBOK_TOOLS_AET_CURRENT!"=="1" (
    echo Current AutoEndTasks: Enabled. Disabling so apps can prompt to save at sign-out and shutdown...
    call :DeleteRegistryValueIfPresent "!TBOK_TOOLS_AET_PATH!" "AutoEndTasks" "Tools AutoEndTasks for !TBOK_TOOLS_SID!"
    if errorlevel 1 (echo ERROR: Registry delete failed.&exit /b 1)
    set "TBOK_TOOLS_AET_TARGET=MISSING"
) else (
    echo Current AutoEndTasks: Disabled or not configured.
    echo WARNING: Enabling lets Windows close apps that block sign-out or shutdown WITHOUT a save prompt. Unsaved work can be lost.
    "%SystemRoot%\System32\choice.exe" /C YN /N /M "Enable AutoEndTasks? [Y/N]: "
    if errorlevel 2 (echo No changes were made.&exit /b 0)
    call :SetRegistryValueQuiet "!TBOK_TOOLS_AET_PATH!" "AutoEndTasks" "REG_SZ" "1" "Tools AutoEndTasks for !TBOK_TOOLS_SID!"
    if errorlevel 1 (echo ERROR: Registry write failed.&exit /b 1)
    set "TBOK_TOOLS_AET_TARGET=1"
)
echo Verifying AutoEndTasks...
set "TBOK_TOOLS_AET_VERIFY=MISSING"
for /f "skip=2 tokens=1,2,*" %%A in ('%SystemRoot%\System32\reg.exe query "!TBOK_TOOLS_AET_PATH!" /v AutoEndTasks 2^>nul') do if /I "%%A"=="AutoEndTasks" set "TBOK_TOOLS_AET_VERIFY=%%C"
if not "!TBOK_TOOLS_AET_VERIFY!"=="!TBOK_TOOLS_AET_TARGET!" (echo ERROR: AutoEndTasks did not match the requested setting.&exit /b 1)
echo Preference updated and verified. Sign out and back in for the change to take effect.
call :LOG INFOGREEN: Tools AutoEndTasks updated and verified for !TBOK_TOOLS_SID!.
exit /b 0

:: Return 0 and set value to MISSING or decimal 0/1/2; reject other types and malformed values.
:ReadToolsPreferenceDWORD
set "TBOK_TOOLS_PREF_VALUE=MISSING"
set "TBOK_TOOLS_PREF_TYPE="
set "TBOK_TOOLS_PREF_RAW="
for /f "tokens=1,2,3" %%A in ('%SystemRoot%\System32\reg.exe query "!TBOK_TOOLS_PREF_PATH!" /v "!TBOK_TOOLS_PREF_NAME!" 2^>nul ^| findstr /I /C:"!TBOK_TOOLS_PREF_NAME!"') do (
    if /I "%%A"=="!TBOK_TOOLS_PREF_NAME!" (
        set "TBOK_TOOLS_PREF_TYPE=%%B"
        set "TBOK_TOOLS_PREF_RAW=%%C"
    )
)
if not defined TBOK_TOOLS_PREF_TYPE exit /b 0
if /I not "!TBOK_TOOLS_PREF_TYPE!"=="REG_DWORD" exit /b 1
if /I "!TBOK_TOOLS_PREF_RAW!"=="0x0" set "TBOK_TOOLS_PREF_VALUE=0"
if /I "!TBOK_TOOLS_PREF_RAW!"=="0x1" set "TBOK_TOOLS_PREF_VALUE=1"
if /I "!TBOK_TOOLS_PREF_RAW!"=="0x2" set "TBOK_TOOLS_PREF_VALUE=2"
if "!TBOK_TOOLS_PREF_VALUE!"=="MISSING" exit /b 1
exit /b 0

:ApplyToolsPreferenceDWORD
echo Applying !TBOK_TOOLS_PREF_NAME! = !TBOK_TOOLS_PREF_TARGET!...
call :SetRegistryValueQuiet "!TBOK_TOOLS_PREF_PATH!" "!TBOK_TOOLS_PREF_NAME!" "REG_DWORD" "!TBOK_TOOLS_PREF_TARGET!" "Tools !TBOK_TOOLS_PREF_NAME! for !TBOK_TOOLS_SID!"
if errorlevel 1 (echo ERROR: Registry write failed.&exit /b 1)
echo Verifying !TBOK_TOOLS_PREF_NAME!...
call :ReadToolsPreferenceDWORD
if errorlevel 1 (echo ERROR: Registry verification query failed.&exit /b 1)
if not "!TBOK_TOOLS_PREF_VALUE!"=="!TBOK_TOOLS_PREF_TARGET!" (echo ERROR: Registry value did not match requested setting.&exit /b 1)
echo Preference updated and verified. Reopen Explorer or sign out if the change is not immediately visible.
call :LOG INFOGREEN: Tools !TBOK_TOOLS_PREF_NAME! updated and verified for !TBOK_TOOLS_SID!.
exit /b 0

:ToggleDetailedStartupShutdownStatus
set "TBOK_TOOLS_VERBOSE_PATH=HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System"
set "TBOK_TOOLS_VERBOSE_CURRENT="
set "TBOK_TOOLS_VERBOSE_TYPE="
set "TBOK_TOOLS_VERBOSE_BLOCK="
for /f "skip=2 tokens=1,2,*" %%A in ('REG QUERY "!TBOK_TOOLS_VERBOSE_PATH!" /v VerboseStatus /reg:64 2^>nul') do if /I "%%A"=="VerboseStatus" (set "TBOK_TOOLS_VERBOSE_TYPE=%%B"&set "TBOK_TOOLS_VERBOSE_CURRENT=%%C")
for /f "skip=2 tokens=1,2,*" %%A in ('REG QUERY "!TBOK_TOOLS_VERBOSE_PATH!" /v DisableStatusMessages /reg:64 2^>nul') do if /I "%%A"=="DisableStatusMessages" set "TBOK_TOOLS_VERBOSE_BLOCK=%%C"
if defined TBOK_TOOLS_VERBOSE_BLOCK (
    call :DwordValuesMatch "!TBOK_TOOLS_VERBOSE_BLOCK!" "1"
    if not errorlevel 1 (call :LOG ERROR: DisableStatusMessages is enabled; detailed status cannot take effect.&exit /b 1)
)
if defined TBOK_TOOLS_VERBOSE_TYPE if /I not "!TBOK_TOOLS_VERBOSE_TYPE!"=="REG_DWORD" (call :LOG ERROR: VerboseStatus has an unexpected registry type.&exit /b 1)
set "TBOK_TOOLS_VERBOSE_TARGET=1"
if defined TBOK_TOOLS_VERBOSE_CURRENT (
    call :DwordValuesMatch "!TBOK_TOOLS_VERBOSE_CURRENT!" "1"
    if not errorlevel 1 set "TBOK_TOOLS_VERBOSE_TARGET=0"
)
echo Applying detailed startup and shutdown status setting...
call :SetRegistryValueQuiet "!TBOK_TOOLS_VERBOSE_PATH!" "VerboseStatus" "REG_DWORD" "!TBOK_TOOLS_VERBOSE_TARGET!" "Tools detailed startup and shutdown status"
if errorlevel 1 exit /b 1
echo Verifying detailed status registry value...
set "TBOK_TOOLS_VERBOSE_VERIFY="
for /f "skip=2 tokens=1,2,*" %%A in ('REG QUERY "!TBOK_TOOLS_VERBOSE_PATH!" /v VerboseStatus /reg:64 2^>nul') do if /I "%%A"=="VerboseStatus" if /I "%%B"=="REG_DWORD" set "TBOK_TOOLS_VERBOSE_VERIFY=%%C"
if not defined TBOK_TOOLS_VERBOSE_VERIFY (call :LOG ERROR: VerboseStatus read-back failed.&exit /b 1)
call :DwordValuesMatch "!TBOK_TOOLS_VERBOSE_VERIFY!" "!TBOK_TOOLS_VERBOSE_TARGET!"
if errorlevel 1 (call :LOG ERROR: VerboseStatus read-back mismatch.&exit /b 1)
if "!TBOK_TOOLS_VERBOSE_TARGET!"=="1" (echo Detailed startup and shutdown status ENABLED.) else (echo Detailed startup and shutdown status DISABLED.)
call :LOG INFOGREEN: Detailed startup and shutdown status toggle verified.
exit /b 0
:WinGet
call :LOG CAUTION - WINGET DOES NOT CONTROL PACKAGES WITH REBOOT AUTO ENABLED
call :LOG CAUTION - RUNNING THIS ON A REMOTE MACHINE COULD REBOOT THE PC AS PART OF THE SOFTWARE UPDATE PROCESS
call :LOG CAUTION - IT IS DEFAULTED TO NOT REBOOT BUT SOME PACKAGES IGNORE THE REQUEST
call :LOG CAUTION - MICROSOFT IS SUPPOSEDLY WORKING TO RESOLVE THIS WITH 3RD PARTY PACKAGE MANAGERS
ECHO.
call :LOG Installing or updating the WinGet Package Manager prerequisites
if not defined TBOK_NONINTERACTIVE echo Checking WinGet availability and prerequisites...

set "TBOK_WINGET="
for /f "delims=" %%A in ('where winget.exe 2^>nul') do (
    if not defined TBOK_WINGET set "TBOK_WINGET=%%A"
)
if defined TBOK_WINGET goto :WinGetReady

call :LOG WinGet was not found in the current execution context.
call :LOG Attempting WinGet Package Manager repair/bootstrap...

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    if (-not (Get-Module -ListAvailable Microsoft.WinGet.Client)) {" ^
    "        Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -ErrorAction Stop;" ^
    "        Install-Module -Name Microsoft.WinGet.Client -Force -Repository PSGallery -ErrorAction Stop;" ^
    "    };" ^
    "    Import-Module Microsoft.WinGet.Client -ErrorAction Stop;" ^
    "    Repair-WinGetPackageManager -AllUsers -ErrorAction Stop;" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: WinGet bootstrap failed: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

if errorlevel 1 (
    call :LOG ERROR: WinGet is unavailable and could not be repaired.
    exit /b 1
)

for /f "delims=" %%A in ('where winget.exe 2^>nul') do (
    if not defined TBOK_WINGET set "TBOK_WINGET=%%A"
)

if not defined TBOK_WINGET (
    call :LOG ERROR: WinGet repair completed but winget.exe still could not be resolved.
    exit /b 1
)

:WinGetReady
call :LOG WinGet executable: !TBOK_WINGET!
call :LOG Searching for and updating existing installed packages
if defined TBOK_NONINTERACTIVE (
    "!TBOK_WINGET!" update --all --include-unknown --accept-source-agreements --accept-package-agreements --silent --verbose >>"%LOGFILE%" 2>&1
    set "WinGetUpdateRC=!ERRORLEVEL!"
) else (
    echo ================================================================
    echo WinGet is checking and updating installed applications...
    echo Package details and progress are shown below.
    echo ================================================================
    "!TBOK_WINGET!" update --all --include-unknown --accept-source-agreements --accept-package-agreements --silent --verbose
    set "WinGetUpdateRC=!ERRORLEVEL!"
    echo WinGet finished with exit code !WinGetUpdateRC!.
    call :LOG WinGet interactive update exit code !WinGetUpdateRC!. Detailed package output was displayed on the console.
)
if not "!WinGetUpdateRC!"=="0" (
    call :LOG WARNING: WinGet completed with exit code !WinGetUpdateRC!.
    exit /b 1
)

call :LOG WinGet application updates completed successfully.
exit /b 0


:BeardSweeper
set "TBOK_BEARDSWEEPER_FAILED=0"
call :LOG BeardSweeper performs aggressive system, application, and disk cleanup.
call :LOG Running applications are terminated only during interactive cleanup.
call :LOG Noninteractive cleanup preserves application processes and Windows rollback installation files.
cls
	call :LOG  Beard Sweeper, TBOK automagic disk cleanup script!
	ECHO.
	ECHO     __/\\\\\\\\\\\\\\\__/\\\\\\\\\\\\\_________/\\\\\_______/\\\________/\\\_
	ECHO      _\///////\\\/////__\/\\\/////////\\\_____/\\\///\\\____\/\\\_____/\\\//__
	ECHO       _______\/\\\_______\/\\\_______\/\\\___/\\\/__\///\\\__\/\\\__/\\\//_____
	ECHO        _______\/\\\_______\/\\\\\\\\\\\\\\___/\\\______\//\\\_\/\\\\\\//\\\_____
	ECHO         _______\/\\\_______\/\\\/////////\\\_\/\\\_______\/\\\_\/\\\//_\//\\\____
	ECHO          _______\/\\\_______\/\\\_______\/\\\_\//\\\______/\\\__\/\\\____\//\\\___
	ECHO           _______\/\\\_______\/\\\_______\/\\\__\///\\\__/\\\____\/\\\_____\//\\\__
	ECHO            _______\/\\\_______\/\\\\\\\\\\\\\/_____\///\\\\\/_____\/\\\______\//\\\_
	ECHO             _______\///________\/////////////_________\/////_______\///________\///__
    ECHO.
	ECHO.	Community effort can be tracked at https://github.com/TheBeardofKnowledge/Scripts-from-my-videos
	ECHO.	Purpose of this batch file is to recover as much "safe" free space from your windows system drive
	ECHO.	to gain back free space that Windows, other programs, and users have consumed.
	ECHO. 	Credits: Because the work we do in I.T. is often unrecognized, this section will show anyone
	ECHO. 	who contributes to the script to improve it - Thank you to all that have helped and tested.
	ECHO. 	TheBeardofKnowledge     https://thebeardofknowledge.bio.link/
	ECHO. 	Credit...WebFoundUs..   https://tiktok.com/webb_found_us For the Name "Beard Sweeper"
	ECHO. 	Credit...RayneDance..   https://github.com/RayneDance For improving web browser profile handling
	ECHO.	Credit...tristanghanks..https://github.com/tristanghanks for catching and fixing all typo errors
	ECHO.
:StartofScript
call :LOG *********************************************************************
:: Capture the system-drive size and free space before cleanup.
:: Numeric byte values are retained for the final BeardSweeper comparison,
:: while a separate formatted value is shown to the user.

set "TBOK_DISK_FREE_BEFORE="
set "TBOK_DISK_TOTAL="
set "TBOK_DISK_FREE_BEFORE_GB="
set "TBOK_DISK_TOTAL_GB="
set "TBOK_DISK_FREE_BEFORE_PERCENT="

for /f "usebackq tokens=1-5 delims=|" %%A in (`
    %SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $d=Get-CimInstance -ClassName Win32_LogicalDisk -Filter ('DeviceID='''+$env:SystemDrive+'''') -ErrorAction Stop;" ^
    "    if($null -eq $d){throw 'System drive was not returned.'};" ^
    "    $free=[double]$d.FreeSpace;" ^
    "    $total=[double]$d.Size;" ^
    "    $pct=if($total -gt 0){100*$free/$total}else{0};" ^
    "    [Console]::WriteLine(([string][uint64]$free)+'|'+([string][uint64]$total)+'|'+('{0:N2}' -f ($free/1GB))+'|'+('{0:N2}' -f ($total/1GB))+'|'+('{0:N1}' -f $pct));" ^
    "    exit 0;" ^
    "} catch {" ^
    "    exit 1;" ^
    "}" 2^>nul
`) do (
    set "TBOK_DISK_FREE_BEFORE=%%A"
    set "TBOK_DISK_TOTAL=%%B"
    set "TBOK_DISK_FREE_BEFORE_GB=%%C"
    set "TBOK_DISK_TOTAL_GB=%%D"
    set "TBOK_DISK_FREE_BEFORE_PERCENT=%%E"
)

if defined TBOK_DISK_FREE_BEFORE (
    echo Current system drive space: !TBOK_DISK_FREE_BEFORE_GB! GB free of !TBOK_DISK_TOTAL_GB! GB ^(!TBOK_DISK_FREE_BEFORE_PERCENT!%% free^)

    >>"!LOGFILE!" echo([!DATE! !TIME!] Current system drive free space: !TBOK_DISK_FREE_BEFORE_GB! GB of !TBOK_DISK_TOTAL_GB! GB - !TBOK_DISK_FREE_BEFORE_PERCENT! percent free.
) else (
    echo Current system drive space: Unable to determine.
    call :LOG WARNING: Current system-drive free space could not be measured before BeardSweeper cleanup.
)

call :LOG *********************************************************************
	
	ECHO Initializing Sweeping Procedure...
	
	ECHO Starting cleanup of orphaned Windows App installers
c:\windows\system32\rundll32.exe AppxDeploymentClient.dll,AppxCleanupOrphanPackages


:BadPrintJobs
	ECHO Deleting unreleased erroneous print jobs
	call :StopServiceForCleanup "Spooler"
	set "SpoolerCleanupState=!ERRORLEVEL!"
	DEL /S /Q /F "%systemroot%\system32\spool\printers\*.*" >nul 2>&1
	call :RestoreServiceAfterCleanup "Spooler" "!SpoolerCleanupState!"
	
:fontcache
	ECHO Clearing all Windows Font Cache
	call :StopServiceForCleanup "FontCache"
	set "FontCacheCleanupState=!ERRORLEVEL!"
	DEL /S /Q /F "%systemroot%\ServiceProfiles\LocalService\AppData\Local\FontCache\*.*" >nul 2>&1
	call :RestoreServiceAfterCleanup "FontCache" "!FontCacheCleanupState!"

:WindowsUpdatesCleanup
	ECHO Performing Windows Updates Cleanup
:: Routine cache cleanup only requires the Windows Update transfer
:: services to be temporarily stopped. CryptSvc and AppIDSvc are preserved.
for %%S in (BITS wuauserv) do (
    call :StopServiceForCleanup "%%S"
    set "CleanupState_%%S=!ERRORLEVEL!"
)
	ECHO Clearing Windows Update Cache
	DEL /S /Q /F "%ALLUSERSPROFILE%\Application Data\Microsoft\Network\Downloader\*.*"	>nul 2>&1
:: Remove Delivery Optimization logs separately from the content cache.
	DEL /S /Q /F "%systemroot%\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Logs\*.*" >nul 2>&1
	call :CleanupDeliveryOptimizationCache
	set "DeliveryOptimizationCleanupRC=!ERRORLEVEL!"

	if not "!DeliveryOptimizationCleanupRC!"=="0" (
		call :LOG WARNING: BeardSweeper continued after Delivery Optimization cache cleanup reported a failure.
	)
ECHO Cleanup Complete - Restoring previous Windows Update service states
	for %%S in (BITS wuauserv) do (
    call :RestoreServiceAfterCleanup "%%S" "!CleanupState_%%S!"
    set "CleanupState_%%S="
)
    call :CleanupBranchCache
    set "BranchCacheCleanupRC=!ERRORLEVEL!"

    if not "!BranchCacheCleanupRC!"=="0" (
    call :LOG WARNING: BeardSweeper continued after BranchCache cleanup reported a failure.
)
	REM save this for agressive repair ::for %%S in (BITS wuauserv AppIDSvc CryptSvc) do (
	REM save this for agressive repair ::rmdir /S /Q "%systemroot%\SoftwareDistribution" >nul 2>&1
	REM save this for agressive repair ::rmdir /S /Q "%systemroot%\system32\catroot2" >nul 2>&1
	::commented out the below line because rolling back updates is needed, and it's usually only 1-2Gb.
	::If you don't care about rolling back updates (DANGER Will Robinson), remove the :: in front of the next line.
	::rmdir /S /Q "%systemroot%\Installer\$PatchCache$"  >nul 2>&1
	::for extra aggressive Windows Image cleanup uncomment the next line by removing the :: but keep in mind you won't be able to revert this cleanup
	::DISM /Online /Cleanup-Image /StartComponentCleanup /ResetBase

:WindowsTempFilesCleanup
	ECHO Deleting all System temporary files
	DEL /S /Q /F "%systemroot%\Temp\*.*" >nul 2>&1
	DEL /S /Q /F "%systemroot%\LiveKernelReports\*.dmp"	>nul 2>&1
	DEL /S /Q /F "%systemroot%\appcompat\backuptest\*.*" >nul 2>&1
	if exist "%SystemRoot%\System32\config\systemprofile\AppData\Local\Temp\" (
    DEL /S /Q /F "%SystemRoot%\System32\config\systemprofile\AppData\Local\Temp\*" >nul 2>&1
)
if exist "%SystemRoot%\SysWOW64\config\systemprofile\AppData\Local\Temp\" (
    DEL /S /Q /F "%SystemRoot%\SysWOW64\config\systemprofile\AppData\Local\Temp\*" >nul 2>&1
)
if exist "%SystemRoot%\ServiceProfiles\LocalService\AppData\Local\Temp\" (
    DEL /S /Q /F "%SystemRoot%\ServiceProfiles\LocalService\AppData\Local\Temp\*" >nul 2>&1
)
if exist "%SystemRoot%\ServiceProfiles\NetworkService\AppData\Local\Temp\" (
    DEL /S /Q /F "%SystemRoot%\ServiceProfiles\NetworkService\AppData\Local\Temp\*" >nul 2>&1
)
	REM Windows crash dumps are intentionally removed by BeardSweeper.
	REM These files can be useful for diagnosing crashes, but the existing
	REM CleanMgr policy already selected them for deletion.

    if exist "%SystemRoot%\MEMORY.DMP" (
    DEL /Q /F "%SystemRoot%\MEMORY.DMP" >nul 2>&1
)
    if exist "%SystemRoot%\Minidump\" (
    DEL /S /Q /F "%SystemRoot%\Minidump\*.dmp" >nul 2>&1
)
    if exist "%SystemRoot%\LiveKernelReports\" (
    DEL /S /Q /F "%SystemRoot%\LiveKernelReports\*.dmp" >nul 2>&1
)
	:: The Prefetch folder is intentionally not cleared. The optimize routine sets the
	:: Windows Prefetch policy by RAM and disk type; wiping Prefetch here undoes that and
	:: slows the next several boots and first app launches while it is rebuilt. SSDs are
	:: not helped by clearing it.
	::DEL /S /Q /F "%systemroot%\System32\sru\*.dat" >nul 2>&1

:WindowsLogs
	ECHO Cleaning Windows Log Files
	DEL /S /Q /F "%systemroot%\Logs\NetSetup\*.*" >nul 2>&1
	DEL /S /Q /F "%systemroot%\Logs\SIH\*.*" >nul 2>&1
	DEL /S /Q /F "%systemroot%\Logs\CBS\*.*" >nul 2>&1
	DEL /S /Q /F "%systemroot%\Logs\DPX\*.log" >nul 2>&1
	DEL /S /Q /F "%systemroot%\Logs\DISM\*.log" >nul 2>&1
	DEL /S /Q /F "%systemroot%\Logs\MeasuredBoot\*.log" >nul 2>&1
	DEL /S /Q /F "%systemroot%\SoftwareDistribution\DataStore\Logs\*.*" >nul 2>&1
	DEL /S /Q /F "%systemroot%\runSW.log" >nul 2>&1
	DEL /S /Q /F "%systemroot%\Logs\WindowsUpdate\*.*" >nul 2>&1
	DEL /S /Q /F "%systemroot%\Logs\*.LOG" >nul 2>&1
	DEL /S /Q /F "%systemdrive%\ProgramData\USOshared\Logs\User\*.*" >nul 2>&1
	:: Windows Error Reporting archives, queues, and temporary data
	DEL /S /Q /F "%ProgramData%\Microsoft\Windows\WER\ReportArchive\*.*" >nul 2>&1
	DEL /S /Q /F "%ProgramData%\Microsoft\Windows\WER\ReportQueue\*.*" >nul 2>&1
	DEL /S /Q /F "%ProgramData%\Microsoft\Windows\WER\Temp\*.*" >nul 2>&1
	:: %systemroot%\System32\sru holds the System Resource Usage Monitor database. It
	:: backs the Task Manager app history, the network Data Usage page and battery-use
	:: history. The optimize routine enables the Ndu service specifically to fix the Data
	:: Usage graph, so this database and its logs are intentionally not deleted.
	::DEL /S /Q /F "%systemroot%\system32\sru\*.log" >nul 2>&1

:UserProfileCleanup
ECHO Cleaning up user profiles
setlocal EnableExtensions EnableDelayedExpansion

for /d %%u in ("%SystemDrive%\Users\*") do (
    DEL /S /Q /F "%%u\Local Settings\Temp\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\Temp\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\Microsoft\Explorer\ThumbCacheToDelete\*" >nul 2>&1
    DEL /Q /F "%%u\AppData\Local\Microsoft\Windows\Explorer\thumbcache_*.db" >nul 2>&1
    DEL /Q /F "%%u\AppData\Local\Microsoft\Windows\Explorer\iconcache_*.db" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\CrashDumps\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\LocalLow\Microsoft\CryptnetUrlCache\Content\*.*" >nul 2>&1
	DEL /S /Q /F "%%u\AppData\LocalLow\Microsoft\CryptnetUrlCache\MetaData\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\Microsoft\Explorer\thumbcache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\Microsoft\Terminal Server Client\Cache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\Packages\Microsoft.ScreenSketch_8wekyb3d8bbwe\TempState\Recordings\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\Packages\Microsoft.ScreenSketch_8wekyb3d8bbwe\TempState\Snips\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Roaming\Microsoft\Windows\WebCache\*.*" >nul 2>&1
	DEL /S /Q /F "%%u\AppData\Local\Microsoft\Windows\WER\*.*" >nul 2>&1
)
endlocal

:MSOfficeCacheTemp
set "TBOK_CLEAN_OFFICE_CACHE=0"

if defined TBOK_NONINTERACTIVE (
    call :LOG Noninteractive cleanup: Microsoft application and synchronization caches will be preserved.
    goto :OfficeFilesDecisionComplete
)

ECHO Microsoft Application and Sync Cache Cleanup
ECHO.
ECHO This optional cleanup includes:
ECHO   - Microsoft Teams cache
ECHO   - Microsoft Outlook cache
ECHO   - Microsoft OneDrive cache
ECHO   - Microsoft Office Document Cache
ECHO   - Microsoft OneNote cache
ECHO.
ECHO WARNING: These locations may contain locally cached or
ECHO not-yet-synchronized data.
ECHO.
ECHO Do you wish to clean these Microsoft application caches? [Y/N] Default is N
"%SystemRoot%\System32\choice.exe" /C YN /N /T 10 /D N

IF ERRORLEVEL 2 (
    call :LOG Microsoft application and synchronization cache cleanup was declined.
    goto :OfficeFilesDecisionComplete
)

set "TBOK_CLEAN_OFFICE_CACHE=1"
call :LOG Microsoft application and synchronization cache cleanup was explicitly approved.


:OfficeDocumentAndOneNoteCache
call :CleanupAppPresent "AppData\Local\Microsoft\Office\15.0\OfficeFileCache" "AppData\Local\Microsoft\Office\16.0\OfficeFileCache" "AppData\Roaming\Microsoft\OneNote\16.0\cache"
if errorlevel 1 (
    call :Status "      Microsoft Office and OneNote document cache: not found - skipped."
    goto :FreakenMicrosoftTeams
)
call :LOG Cleaning Microsoft Office Document Cache and OneNote cache for all users...

for /d %%u in ("%SystemDrive%\Users\*") do (
    DEL /S /Q /F "%%u\AppData\Local\Microsoft\Office\15.0\OfficeFileCache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\Microsoft\Office\16.0\OfficeFileCache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Roaming\Microsoft\OneNote\16.0\cache\*.*" >nul 2>&1
)
:: Always preserve the following user-data locations:
::   %%u\AppData\Roaming\Microsoft\PowerPoint
::   %%u\AppData\Roaming\Microsoft\Word
::   %%u\AppData\Roaming\Microsoft\Excel
:: These may contain AutoRecover data, templates, add-ins, macros,
:: Word STARTUP data, Excel XLSTART data, and PERSONAL.XLSB.

:FreakenMicrosoftTeams
call :CleanupAppPresent "AppData\Roaming\Microsoft\Teams" "AppData\Local\Packages\MSTeams_8wekyb3d8bbwe"
if errorlevel 1 (
    call :Status "      Microsoft Teams: not found - skipped."
    goto :OutlookCache
)
ECHO Clearing Microsoft Teams cache for all users

call :PrepareApplicationForCleanup "teams.exe" "Microsoft Teams Classic"
set "TeamsClassicPrepareRC=!ERRORLEVEL!"

call :PrepareApplicationForCleanup "ms-teams.exe" "Microsoft Teams"
set "TeamsPrepareRC=!ERRORLEVEL!"

call :LOG Cleaning Microsoft Teams disposable cache locations for all users...
:: Microsoft Teams Classic disposable cache locations.
:: IndexedDB and Local Storage are intentionally preserved because they may
:: contain authentication, application state, or other non-cache data.
::
:: New Microsoft Teams documented cache location:
:: AppData\Local\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams
:: The surrounding MSTeams package-data directory is intentionally preserved.
for /d %%u in ("%SystemDrive%\Users\*") do (
    if exist "%%u\AppData\Roaming\Microsoft\Teams\Service Worker\CacheStorage\" (
        DEL /S /Q /F "%%u\AppData\Roaming\Microsoft\Teams\Service Worker\CacheStorage\*" >nul 2>&1
    )
    if exist "%%u\AppData\Roaming\Microsoft\Teams\blob_storage\" (
        DEL /S /Q /F "%%u\AppData\Roaming\Microsoft\Teams\blob_storage\*" >nul 2>&1
    )
    if exist "%%u\AppData\Roaming\Microsoft\Teams\cache\" (
        DEL /S /Q /F "%%u\AppData\Roaming\Microsoft\Teams\cache\*" >nul 2>&1
    )
    if exist "%%u\AppData\Roaming\Microsoft\Teams\databases\" (
        DEL /S /Q /F "%%u\AppData\Roaming\Microsoft\Teams\databases\*" >nul 2>&1
    )
    if exist "%%u\AppData\Roaming\Microsoft\Teams\gpucache\" (
        DEL /S /Q /F "%%u\AppData\Roaming\Microsoft\Teams\gpucache\*" >nul 2>&1
    )
    if exist "%%u\AppData\Roaming\Microsoft\Teams\tmp\" (
        DEL /S /Q /F "%%u\AppData\Roaming\Microsoft\Teams\tmp\*" >nul 2>&1
    )
    if exist "%%u\AppData\Local\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\" (
        DEL /S /Q /F "%%u\AppData\Local\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\*" >nul 2>&1
    )
)
if "!TeamsClassicPrepareRC!"=="3" (
    call :LOG NOTICE: Microsoft Teams Classic remained open. Locked cache files may not have been removed.
)
if "!TeamsPrepareRC!"=="3" (
    call :LOG NOTICE: Microsoft Teams remained open. Locked cache files may not have been removed.
)
call :LOG Microsoft Teams Classic and New Teams cache cleanup completed.


:OutlookCache
call :CleanupAppPresent "AppData\Local\Microsoft\Outlook" "AppData\Local\Microsoft\Windows\INetCache\Content.Outlook"
if errorlevel 1 (
    call :Status "      Microsoft Outlook cache: not found - skipped."
    goto :OneDrive
)
ECHO Clearing Microsoft Outlook cache
call :PrepareApplicationForCleanup "outlook.exe" "Microsoft Outlook"
set "OutlookPrepareRC=!ERRORLEVEL!"

for /d %%u in ("%SystemDrive%\Users\*") do (
    RD /S /Q "%%u\AppData\Local\Microsoft\Outlook\RoamCache" >nul 2>&1
    RD /S /Q "%%u\AppData\Local\Microsoft\Windows\INetCache\Content.Outlook" >nul 2>&1
)
if "!OutlookPrepareRC!"=="3" (
    call :LOG NOTICE: Microsoft Outlook remained open. Locked cache files may not have been removed.
)

:OneDrive
call :CleanupAppPresent "AppData\Local\Microsoft\OneDrive" "AppData\Local\OneDrive"
if errorlevel 1 (
    call :Status "      Microsoft OneDrive: not found - skipped."
    goto :OneDriveCacheDone
)
ECHO Cleaning Microsoft OneDrive cache for all users
call :PrepareApplicationForCleanup "OneDrive.exe" "Microsoft OneDrive"
set "OneDrivePrepareRC=!ERRORLEVEL!"

call :PrepareApplicationForCleanup "FileCoAuth.exe" "Microsoft Office File Co-Authoring"
set "FileCoAuthPrepareRC=!ERRORLEVEL!"

setlocal EnableExtensions EnableDelayedExpansion

for /d %%u in ("%SystemDrive%\Users\*") do (
    set "OneDriveDataDir=%%u\AppData\Local\Microsoft\OneDrive"

    DEL /Q /S /F "!OneDriveDataDir!\logs\*.*" >nul 2>&1
    DEL /Q /S /F "!OneDriveDataDir!\temp\*.*" >nul 2>&1
    DEL /Q /S /F "!OneDriveDataDir!\update\*.*" >nul 2>&1
    DEL /Q /S /F "!OneDriveDataDir!\syncengine\*.*" >nul 2>&1
    DEL /Q /S /F "!OneDriveDataDir!\Telemetry\*.*" >nul 2>&1
    DEL /Q /S /F "%%u\AppData\Local\OneDrive\Cache\qmlcache\*.*" >nul 2>&1
)
endlocal

ECHO Cleaning system OneDrive temporary files
	DEL /Q /S /F "%SystemRoot%\Temp\OneDrive*.*" >nul 2>&1
:: Preserve broad OneDrive machine-data directories.
:: Do not delete all content under ProgramData or the system profiles.
	::DEL /Q /S /F "%ProgramData%\Microsoft OneDrive\*.*" >nul 2>&1
	::DEL /Q /S /F "%SystemRoot%\SysWOW64\config\systemprofile\AppData\Local\Microsoft\OneDrive\*.*" >nul 2>&1
	::DEL /Q /S /F "%SystemRoot%\System32\config\systemprofile\AppData\Local\Microsoft\OneDrive\*.*" >nul 2>&1

:: Restrict system-profile cleanup to specifically identified cache locations.
	DEL /Q /S /F "%SystemRoot%\System32\config\systemprofile\AppData\Local\Microsoft\OneDrive\Cache\qmlcache\*.*" >nul 2>&1
	DEL /Q /S /F "%SystemRoot%\SysWOW64\config\systemprofile\AppData\Local\Microsoft\OneDrive\Cache\qmlcache\*.*" >nul 2>&1

if "!OneDrivePrepareRC!"=="3" (
    call :LOG NOTICE: Microsoft OneDrive remained open. Locked cache files may not have been removed.
)

if "!FileCoAuthPrepareRC!"=="3" (
    call :LOG NOTICE: Microsoft Office File Co-Authoring remained open. Locked cache files may not have been removed.
)

:OneDriveCacheDone
call :LOG Microsoft application and synchronization cache cleanup completed.
set "TBOK_CLEAN_OFFICE_CACHE="

ECHO DONE - Remember to reopen Microsoft Teams, Outlook, and OneDrive as needed.
goto :TheRecycleBinIsNotAfolder


:OfficeFilesDecisionComplete
set "TBOK_CLEAN_OFFICE_CACHE="
call :LOG Microsoft application and synchronization cache cleanup was skipped.

:TheRecycleBinIsNotAfolder
set "TBOK_CLEAN_RECYCLEBIN=0"

if defined TBOK_NONINTERACTIVE (
    call :LOG Noninteractive cleanup: Recycle Bin contents will be preserved.
    goto :iTunesANDiOSbackups
)
ECHO Do you wish to empty the Recycle Bin? [Y/N] Default is N
"%SystemRoot%\System32\choice.exe" /C YN /N /T 10 /D N

IF ERRORLEVEL 2 (
    call :LOG Recycle Bin cleanup was declined.
    goto :iTunesANDiOSbackups
)
set "TBOK_CLEAN_RECYCLEBIN=1"
call :LOG Emptying the Recycle Bin by explicit user request...
set "TBOK_RECYCLE_RESULT=%TEMP%\TBOK-RecycleBin-%RANDOM%-%RANDOM%.txt"

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$n=-1;try{$n=@((New-Object -ComObject Shell.Application).Namespace(10).Items()).Count}catch{};" ^
    "if($n -eq 0){Write-Output 'EMPTY=Recycle Bin was already empty. Nothing to remove.';exit 0};" ^
    "try {" ^
    "    Clear-RecycleBin -Force -Confirm:$false -ErrorAction Stop;" ^
    "    if($n -gt 0){Write-Output ('SUCCESS=Recycle Bin emptied: '+$n+' item(s) removed.')}else{Write-Output 'SUCCESS=Recycle Bin contents were cleared.'};" ^
    "    exit 0;" ^
    "} catch {" ^
    "    if($_.Exception.HResult -eq -2147024893 -or $_.Exception.Message -match 'cannot find the path'){Write-Output 'EMPTY=Recycle Bin was already empty. Nothing to remove.';exit 0};" ^
    "    Write-Output ('ERROR=' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >"!TBOK_RECYCLE_RESULT!" 2>&1

set "TBOK_RECYCLE_RC=!ERRORLEVEL!"

if exist "!TBOK_RECYCLE_RESULT!" (
    for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_RECYCLE_RESULT!") do (
        if /I "%%A"=="SUCCESS" (
            call :Status "      %%B"
        )
        if /I "%%A"=="EMPTY" (
            call :Status "      %%B"
        )

        if /I "%%A"=="ERROR" (
            call :LOG NOTICE: Recycle Bin cleanup did not complete: %%B
        )
    )

    del /q "!TBOK_RECYCLE_RESULT!" >nul 2>&1
)
set "TBOK_RECYCLE_RESULT="
set "TBOK_RECYCLE_RC="

:iTunesANDiOSbackups
call :CleanupAppPresent "%ProgramData%\Apple Inc" "%ProgramData%\Apple Computer" "AppData\Roaming\Apple Computer" "Apple\MobileSync"
if errorlevel 1 (
    call :Status "      Apple iTunes and iOS device files: not found - skipped."
    goto :WindowsSearchreset
)
	ECHO Clearing iTunes cached installers, iOS device firmware cache for all users
	call :PrepareApplicationForCleanup "itunes.exe" "Apple iTunes"
	set "ITunesPrepareRC=!ERRORLEVEL!"
	RD /S /Q "%systemdrive%\ProgramData\Apple Inc\Installer Cache"	>nul 2>&1
	RD /S /Q "%systemdrive%\ProgramData\Apple Computer\Installer Cache"	>nul 2>&1
    For /d %%u in ("%SystemDrive%\Users\*") do (
	RD /S /Q "%%u\AppData\roaming\Apple Computer\iTunes\iPhone Software Updates"	>nul 2>&1
	RD /S /Q "%%u\AppData\roaming\Apple Computer\iTunes\iPod Software Updates"	>nul 2>&1
	)
	ECHO iOS device backup cleanup
call :CleanupAppPresent "AppData\Roaming\Apple Computer\MobileSync\Backup" "Apple\MobileSync\Backup"
if errorlevel 1 (
    call :Status "      iOS device backups: not found - skipped."
    goto :WindowsSearchreset
)
if defined TBOK_NONINTERACTIVE (
    call :LOG Noninteractive cleanup: iTunes mobile-device backups will be preserved.
    goto :WindowsSearchreset
)
ECHO Do you wish to also delete existing iTunes mobile-device backups? [Y/N] Default is N
"%SystemRoot%\System32\choice.exe" /C YN /N /T 10 /D N

IF ERRORLEVEL 2 GOTO :WindowsSearchreset
IF ERRORLEVEL 1 GOTO :iOSbackups

:iOSbackups
    For /d %%u in ("%SystemDrive%\Users\*") do (
	RD /S /Q "%%u\AppData\roaming\Apple Computer\MobileSync\Backup"	>nul 2>&1
	RD /S /Q "%%u\Apple\MobileSync\Backup" >nul 2>&1
	)

:WindowsSearchreset
:: Windows Search index reset is never performed during noninteractive cleanup.
:: Interactive cleanup measures the existing Search database first and requires
:: explicit user approval before deleting it.

if defined TBOK_NONINTERACTIVE (
    call :LOG Skipping Windows Search reset for noninteractive sessions.
    goto :WebBrowsers
)

set "TBOK_SEARCH_DATA_PATH=%SystemDrive%\ProgramData\Microsoft\Search\Data\Applications\Windows"
set "TBOK_SEARCH_DATA_BYTES="
set "TBOK_SEARCH_DATA_MB="
set "TBOK_SEARCH_DATA_GB="
set "TBOK_SEARCH_DATA_FILES="
set "TBOK_SEARCH_RESET_APPROVED=0"


echo ================================================================
echo Windows Search Database
echo ================================================================
echo Evaluating the current Windows Search database...


if not exist "!TBOK_SEARCH_DATA_PATH!\" (
    call :LOG Windows Search database directory was not found.
    call :LOG Search reset was skipped.
    echo Windows Search database directory was not found.
    echo No Search reset is necessary.
    
    goto :WindowsSearchResetComplete
)

for /f "usebackq tokens=1-4 delims=|" %%A in (`
    %SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoLogo -NoProfile -NonInteractive -Command ^
    "$p=$env:TBOK_SEARCH_DATA_PATH;" ^
    "try {" ^
    "    $files=@(Get-ChildItem -LiteralPath $p -File -Recurse -Force -ErrorAction SilentlyContinue);" ^
    "    $bytes=[uint64](($files | Measure-Object -Property Length -Sum).Sum);" ^
    "    if($null -eq $bytes){$bytes=0};" ^
    "    $mb=[math]::Round($bytes/1MB,2);" ^
    "    $gb=[math]::Round($bytes/1GB,2);" ^
    "    [Console]::WriteLine(([string]$bytes)+'|'+([string]$mb)+'|'+([string]$gb)+'|'+([string]$files.Count));" ^
    "    exit 0;" ^
    "} catch {" ^
    "    exit 1;" ^
    "}" 2^>nul
`) do (
    set "TBOK_SEARCH_DATA_BYTES=%%A"
    set "TBOK_SEARCH_DATA_MB=%%B"
    set "TBOK_SEARCH_DATA_GB=%%C"
    set "TBOK_SEARCH_DATA_FILES=%%D"
)

if not defined TBOK_SEARCH_DATA_BYTES (
    call :LOG WARNING: Windows Search database size could not be measured.
    echo WARNING: Windows Search database size could not be measured.
    echo Search reset will be skipped rather than deleting an unmeasured database.
    
    goto :WindowsSearchResetComplete
)

call :LOG Windows Search database directory: !TBOK_SEARCH_DATA_PATH!
call :LOG Windows Search database size: !TBOK_SEARCH_DATA_MB! MB - !TBOK_SEARCH_DATA_GB! GB
call :LOG Windows Search database files: !TBOK_SEARCH_DATA_FILES!

echo Windows Search data:
echo   Location : !TBOK_SEARCH_DATA_PATH!
echo   Size     : !TBOK_SEARCH_DATA_MB! MB ^(!TBOK_SEARCH_DATA_GB! GB^)
echo   Files    : !TBOK_SEARCH_DATA_FILES!
echo.
echo Resetting Windows Search will delete the existing search index.
echo Windows will rebuild the index afterward.
echo Search results may be incomplete while the index is rebuilding.
echo.
echo Reset the Windows Search database? [Y/N]
echo Default: N


"%SystemRoot%\System32\choice.exe" /C YN /N /T 15 /D N /M "Reset Windows Search database? "

set "TBOK_SEARCH_CHOICE=!ERRORLEVEL!"

if "!TBOK_SEARCH_CHOICE!"=="2" (
    call :LOG Windows Search database reset was declined.
    echo.
    echo Windows Search database was preserved.
    goto :WindowsSearchResetComplete
)

if not "!TBOK_SEARCH_CHOICE!"=="1" (
    call :LOG WARNING: Windows Search reset prompt returned unexpected code !TBOK_SEARCH_CHOICE!.
    call :LOG Windows Search database was preserved.
    echo.
    echo Windows Search database was preserved.
    goto :WindowsSearchResetComplete
)

set "TBOK_SEARCH_RESET_APPROVED=1"
call :LOG Windows Search database reset was explicitly approved by the user.
call :LOG Preparing Windows Search for index reset...

echo.
echo Resetting Windows Search database...

:: Preserve the existing configured startup mode rather than assuming
:: delayed-auto is always the correct pre-cleanup state.
set "TBOK_SEARCH_STARTMODE="
set "TBOK_SEARCH_WAS_RUNNING=0"

for /f "usebackq tokens=1,2 delims=|" %%A in (`
    %SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $s=Get-CimInstance -ClassName Win32_Service -ErrorAction Stop | Where-Object { $_.Name -eq 'WSearch' } | Select-Object -First 1;" ^
    "    if($null -eq $s){throw 'Windows Search service was not returned.'};" ^
    "    [Console]::WriteLine(([string]$s.StartMode)+'|'+([string]$s.State));" ^
    "} catch { exit 1 }" 2^>nul
`) do (
    set "TBOK_SEARCH_STARTMODE=%%A"
    if /I "%%B"=="Running" set "TBOK_SEARCH_WAS_RUNNING=1"
)

if not defined TBOK_SEARCH_STARTMODE (
    call :LOG WARNING: Windows Search service state could not be determined.
    call :LOG Search database reset was canceled before any files were deleted.
    echo WARNING: Windows Search service state could not be determined.
    goto :WindowsSearchResetComplete
)

call :LOG Windows Search original startup mode: !TBOK_SEARCH_STARTMODE!
call :LOG Windows Search originally running: !TBOK_SEARCH_WAS_RUNNING!

"%SystemRoot%\System32\sc.exe" stop WSearch >nul 2>&1

set "TBOK_SEARCH_STOPPED=0"

for /L %%N in (1,1,15) do (
    "%SystemRoot%\System32\sc.exe" query WSearch 2>nul | findstr /R /C:"STATE *: *1 " >nul
    if not errorlevel 1 (
        set "TBOK_SEARCH_STOPPED=1"
        goto :WindowsSearchStopped
    )
    "%SystemRoot%\System32\timeout.exe" /t 1 /nobreak >nul 2>&1
)

:WindowsSearchStopped

if not "!TBOK_SEARCH_STOPPED!"=="1" (
    call :LOG WARNING: Windows Search did not reach the stopped state.
    call :LOG Search database reset was canceled to avoid deleting an active index.
    echo WARNING: Windows Search could not be stopped.
    echo The Search database was preserved.
    goto :WindowsSearchRestoreService
)

:: Mark the index for initialization on the next Search startup.
call :CaptureRegistryState "HKLM\SOFTWARE\Microsoft\Windows Search" "SetupCompletedSuccessfully" "VALUE"
if errorlevel 1 (call :LOG ERROR: Original Windows Search state capture failed.&exit /b 1)
"%SystemRoot%\System32\reg.exe" ADD "HKLM\SOFTWARE\Microsoft\Windows Search" /v SetupCompletedSuccessfully /t REG_DWORD /d 0 /f /reg:64 >nul 2>>"!LOGFILE!"

set "TBOK_SEARCH_REG_RC=!ERRORLEVEL!"

if not "!TBOK_SEARCH_REG_RC!"=="0" (
    call :LOG WARNING: Windows Search reinitialization flag could not be configured.
    call :LOG Search database reset was canceled before index deletion.
    echo WARNING: Search reinitialization could not be configured.
    echo The Search database was preserved.
    goto :WindowsSearchRestoreService
)

DEL /S /Q /F /A "!TBOK_SEARCH_DATA_PATH!\*.*" >nul 2>&1
set "TBOK_SEARCH_DELETE_RC=!ERRORLEVEL!"

if not "!TBOK_SEARCH_DELETE_RC!"=="0" (
    call :LOG WARNING: One or more Windows Search database files could not be removed.
) else (
    call :LOG Windows Search database contents were removed successfully.
)

:WindowsSearchRestoreService

:: Restore the service's original startup configuration.
if /I "!TBOK_SEARCH_STARTMODE!"=="Auto" (
    "%SystemRoot%\System32\sc.exe" config WSearch start= auto >nul 2>&1
) else if /I "!TBOK_SEARCH_STARTMODE!"=="Manual" (
    "%SystemRoot%\System32\sc.exe" config WSearch start= demand >nul 2>&1
) else if /I "!TBOK_SEARCH_STARTMODE!"=="Disabled" (
    "%SystemRoot%\System32\sc.exe" config WSearch start= disabled >nul 2>&1
)

if "!TBOK_SEARCH_WAS_RUNNING!"=="1" (
    "%SystemRoot%\System32\sc.exe" start WSearch >nul 2>&1
)

if "!TBOK_SEARCH_DELETE_RC!"=="0" (
    echo.
    echo Windows Search database reset completed.
    echo Windows Search will rebuild its index.
    echo Search results may be incomplete during the rebuild.
    call :LOG Windows Search reset completed. The search index will rebuild.
)

:WindowsSearchResetComplete
set "TBOK_SEARCH_DATA_PATH="
set "TBOK_SEARCH_DATA_BYTES="
set "TBOK_SEARCH_DATA_MB="
set "TBOK_SEARCH_DATA_GB="
set "TBOK_SEARCH_DATA_FILES="
set "TBOK_SEARCH_RESET_APPROVED="
set "TBOK_SEARCH_CHOICE="
set "TBOK_SEARCH_STARTMODE="
set "TBOK_SEARCH_WAS_RUNNING="
set "TBOK_SEARCH_STOPPED="
set "TBOK_SEARCH_REG_RC="
set "TBOK_SEARCH_DELETE_RC="
goto :WebBrowsers


:WebBrowsers
if defined TBOK_NONINTERACTIVE (
    call :LOG Starting noninteractive browser cache cleanup.
    call :LOG Running browsers will not be terminated; unlocked cache files will still be removed.
) else (
    call :LOG Starting interactive browser cache cleanup.
    call :LOG Running Chrome, Edge, and Firefox processes will be closed before their caches are cleaned.
)

:InternetExploder
call :LOG Cleaning legacy Internet cache for all users...

%SystemRoot%\System32\rundll32.exe InetCpl.cpl,ClearMyTracksByProcess 255 >nul 2>&1
%SystemRoot%\System32\rundll32.exe InetCpl.cpl,ClearMyTracksByProcess 4351 >nul 2>&1

for /d %%U in ("%SystemDrive%\Users\*") do (
    del /s /q /f "%%~fU\AppData\Local\Microsoft\Windows\INetCache\*" >nul 2>&1
    del /s /q /f "%%~fU\AppData\Local\Microsoft\Windows\Temporary Internet Files\*" >nul 2>&1
)

call :LOG Legacy Internet cache cleanup completed.

:GoogleChrome
call :CleanupAppPresent "AppData\Local\Google\Chrome\User Data"
if errorlevel 1 (
    call :Status "      Google Chrome: not found - skipped."
    goto :EdgeCacheCleanup
)
call :Status "      Cleaning Google Chrome cache..."
call :LOG Cleaning Google Chrome cache for all users and profiles
call :PrepareApplicationForCleanup "chrome.exe" "Google Chrome"
set "ChromePrepareRC=!ERRORLEVEL!"

setlocal EnableDelayedExpansion

for /d %%U in ("%SystemDrive%\Users\*") do (
    set "ChromeDataDir=%%~fU\AppData\Local\Google\Chrome\User Data"

    if exist "!ChromeDataDir!" (
        for /d %%P in ("!ChromeDataDir!\Default" "!ChromeDataDir!\Profile *") do (
            if exist "%%~fP" (
                del /q /s /f "%%~fP\Cache\Cache_Data\*" >nul 2>&1
                del /q /s /f "%%~fP\Code Cache\js\*" >nul 2>&1
                del /q /s /f "%%~fP\Code Cache\wasm\*" >nul 2>&1
                del /q /s /f "%%~fP\GPUCache\*" >nul 2>&1
                del /Q /S /F "%%~fP\DawnCache\*.*" >nul 2>&1
                REM Preserve Service Worker cache and script storage. These may support installed web applications and extension-adjacent content.
                REM del /q /s /f "%%~fP\Service Worker\CacheStorage\*" >nul 2>&1
                REM del /q /s /f "%%~fP\Service Worker\ScriptCache\*" >nul 2>&1
            )
        )
        del /q /s /f "!ChromeDataDir!\System Profile\Cache\Cache_Data\*" >nul 2>&1
        del /q /s /f "!ChromeDataDir!\System Profile\Code Cache\js\*" >nul 2>&1
        del /q /s /f "!ChromeDataDir!\System Profile\Code Cache\wasm\*" >nul 2>&1
        del /q /s /f "!ChromeDataDir!\GrShaderCache\*" >nul 2>&1
        del /q /s /f "!ChromeDataDir!\ShaderCache\*" >nul 2>&1
        REM  Preserve Chrome extension and component CRX caches.
        REM del /q /s /f "!ChromeDataDir!\extensions_crx_cache\*" >nul 2>&1
        REM del /q /s /f "!ChromeDataDir!\component_crx_cache\*" >nul 2>&1
        if exist "!ChromeDataDir!\Crashpad\reports\" (
            del /q /s /f "!ChromeDataDir!\Crashpad\reports\*" >nul 2>&1
        )
        if exist "!ChromeDataDir!\Crashpad\pending\" (
            del /q /s /f "!ChromeDataDir!\Crashpad\pending\*" >nul 2>&1
        )
        if exist "!ChromeDataDir!\System Profile\GPUCache\" (
            del /q /s /f "!ChromeDataDir!\System Profile\GPUCache\*" >nul 2>&1
        )
        if exist "!ChromeDataDir!\System Profile\DawnCache\" (
            del /q /s /f "!ChromeDataDir!\System Profile\DawnCache\*" >nul 2>&1
        )
    )
)

endlocal

if "!ChromePrepareRC!"=="3" (
    call :LOG NOTICE: Google Chrome remained open. Locked cache files may not have been removed.
)
call :LOG Google Chrome cache cleanup completed.


:EdgeCacheCleanup
call :CleanupAppPresent "AppData\Local\Microsoft\Edge\User Data"
if errorlevel 1 (
    call :Status "      Microsoft Edge: not found - skipped."
    goto :FirefoxCacheCleanup
)
call :Status "      Cleaning Microsoft Edge cache..."
call :PrepareApplicationForCleanup "msedge.exe" "Microsoft Edge"
set "EdgePrepareRC=!ERRORLEVEL!"

call :LOG Cleaning Microsoft Edge cache for all users and profiles...
:: Preserve Service Worker cache and script storage.
:: These may support installed web applications and extension-adjacent content.
::del /q /s /f "%%~fP\Service Worker\CacheStorage\*" >nul 2>&1
::del /q /s /f "%%~fP\Service Worker\ScriptCache\*" >nul 2>&1
:: Preserve Edge extension and component CRX caches.
::del /q /s /f "!EdgeDataDir!\extensions_crx_cache\*" >nul 2>&1
::del /q /s /f "!EdgeDataDir!\component_crx_cache\*" >nul 2>&1
setlocal EnableExtensions EnableDelayedExpansion

for /d %%U in ("%SystemDrive%\Users\*") do (
    set "EdgeDataDir=%%~fU\AppData\Local\Microsoft\Edge\User Data"

    if exist "!EdgeDataDir!\" (
        for /d %%P in ("!EdgeDataDir!\Default" "!EdgeDataDir!\Profile *") do (
            if exist "%%~fP\" (
                del /q /s /f "%%~fP\Cache\Cache_Data\*" >nul 2>&1
                del /q /s /f "%%~fP\Code Cache\js\*" >nul 2>&1
                del /q /s /f "%%~fP\Code Cache\wasm\*" >nul 2>&1
                del /q /s /f "%%~fP\GPUCache\*" >nul 2>&1
                del /q /s /f "%%~fP\EdgeCoupons\coupons_data.db\*.ldb" >nul 2>&1
                del /q /s /f "%%~fP\Media Cache\*" >nul 2>&1
                del /q /s /f "%%~fP\Crashpad\*" >nul 2>&1
                del /q /s /f "%%~fP\OptimizationGuidePredictionModels\*" >nul 2>&1
                del /Q /S /F "%%~fP\DawnCache\*.*" >nul 2>&1
            )
        )
        del /q /s /f "!EdgeDataDir!\BrowserMetrics\*" >nul 2>&1
        del /q /f "!EdgeDataDir!\*.pma" >nul 2>&1
        del /q /s /f "!EdgeDataDir!\GrShaderCache\*" >nul 2>&1
        del /q /s /f "!EdgeDataDir!\ShaderCache\*" >nul 2>&1
        if exist "!EdgeDataDir!\Crashpad\reports\" (
            del /q /s /f "!EdgeDataDir!\Crashpad\reports\*" >nul 2>&1
        )
        if exist "!EdgeDataDir!\Crashpad\pending\" (
            del /q /s /f "!EdgeDataDir!\Crashpad\pending\*" >nul 2>&1
        )
        if exist "!EdgeDataDir!\System Profile\Cache\Cache_Data\" (
            del /q /s /f "!EdgeDataDir!\System Profile\Cache\Cache_Data\*" >nul 2>&1
        )
        if exist "!EdgeDataDir!\System Profile\Code Cache\js\" (
            del /q /s /f "!EdgeDataDir!\System Profile\Code Cache\js\*" >nul 2>&1
        )
        if exist "!EdgeDataDir!\System Profile\Code Cache\wasm\" (
            del /q /s /f "!EdgeDataDir!\System Profile\Code Cache\wasm\*" >nul 2>&1
        )
        if exist "!EdgeDataDir!\System Profile\GPUCache\" (
            del /q /s /f "!EdgeDataDir!\System Profile\GPUCache\*" >nul 2>&1
        )
        if exist "!EdgeDataDir!\System Profile\DawnCache\" (
            del /q /s /f "!EdgeDataDir!\System Profile\DawnCache\*" >nul 2>&1
        )
    )
)

endlocal
if "!EdgePrepareRC!"=="3" (
    call :LOG NOTICE: Microsoft Edge remained open. Locked cache files may not have been removed.
)
call :LOG Microsoft Edge cache cleanup completed.


:FirefoxCacheCleanup
call :CleanupAppPresent "AppData\Local\Mozilla\Firefox\Profiles"
if errorlevel 1 (
    call :Status "      Mozilla Firefox: not found - skipped."
    goto :GPUShaderCache
)
call :Status "      Cleaning Mozilla Firefox cache..."
call :PrepareApplicationForCleanup "firefox.exe" "Mozilla Firefox"
set "FirefoxPrepareRC=!ERRORLEVEL!"

call :LOG Cleaning Mozilla Firefox cache for all users and profiles...

for /d %%U in ("%SystemDrive%\Users\*") do (
    for /d %%P in ("%%~fU\AppData\Local\Mozilla\Firefox\Profiles\*") do (
        if exist "%%~fP\cache2\entries\" (
            del /q /s /f "%%~fP\cache2\entries\*" >nul 2>&1
        )
        if exist "%%~fP\cache2\doomed\" (
            del /q /s /f "%%~fP\cache2\doomed\*" >nul 2>&1
        )
        for /d %%T in ("%%~fP\cache2\trash*") do (
            if exist "%%~fT\" (
                rd /s /q "%%~fT" >nul 2>&1
            )
        )
        if exist "%%~fP\startupCache\" (
            del /q /s /f "%%~fP\startupCache\*" >nul 2>&1
        )
    )
)
if "!FirefoxPrepareRC!"=="3" (
    call :LOG NOTICE: Mozilla Firefox remained open. Locked cache files may not have been removed.
)
call :LOG Mozilla Firefox cache cleanup completed.

:GPUShaderCache
set "TBOK_CLEAN_GPU_CACHE=0"

if defined TBOK_NONINTERACTIVE (
    call :LOG Noninteractive cleanup: GPU and DirectX shader caches will be preserved.
    goto :GPUShaderCacheDecisionComplete
)


ECHO GPU and DirectX Shader Cache Cleanup
ECHO.
ECHO This optional cleanup includes:
ECHO   - NVIDIA DirectX, OpenGL, and driver shader caches
ECHO   - AMD DirectX, OpenGL, and Vulkan shader caches
ECHO   - Intel shader caches
ECHO   - Windows DirectX shader cache through Disk Cleanup
ECHO.
ECHO WARNING: Shader caches improve game and application loading performance.
ECHO Clearing them may cause temporary stuttering or longer loading times
ECHO while games, graphics applications, and Windows rebuild the caches.
ECHO.
ECHO Do you wish to delete GPU and DirectX shader caches? [Y/N] Default is N
"%SystemRoot%\System32\choice.exe" /C YN /N /T 10 /D N

IF ERRORLEVEL 2 (
    call :LOG GPU and DirectX shader cache cleanup was declined.
    goto :GPUShaderCacheDecisionComplete
)

set "TBOK_CLEAN_GPU_CACHE=1"
call :LOG GPU and DirectX shader cache cleanup was explicitly approved.


:GPUShaderCacheCleanup
ECHO Removing NVIDIA, AMD, and Intel shader caches
call :CleanupAppPresent "AppData\Local\NVIDIA" "AppData\Local\NVIDIA Corporation"
if errorlevel 1 (call :Status "      NVIDIA shader caches: not found - skipped.") else (call :Status "      NVIDIA shader caches: found - cleaning.")
call :CleanupAppPresent "AppData\Local\AMD"
if errorlevel 1 (call :Status "      AMD shader caches: not found - skipped.") else (call :Status "      AMD shader caches: found - cleaning.")
call :CleanupAppPresent "AppData\LocalLow\Intel\ShaderCache"
if errorlevel 1 (call :Status "      Intel shader caches: not found - skipped.") else (call :Status "      Intel shader caches: found - cleaning.")
call :LOG Cleaning vendor-specific GPU shader caches for all users...

for /d %%u in ("%SystemDrive%\Users\*") do (
REM NVIDIA shader caches
    DEL /S /Q /F "%%u\AppData\Local\NVIDIA\DXCache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\NVIDIA\GLCache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\NVIDIA Corporation\NV_Cache\*.*" >nul 2>&1

REM AMD shader caches
    DEL /S /Q /F "%%u\AppData\Local\AMD\DxCache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\AMD\DxcCache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\AMD\GLCache\*.*" >nul 2>&1
    DEL /S /Q /F "%%u\AppData\Local\AMD\VkCache\*.*" >nul 2>&1

REM Intel shader caches
    DEL /S /Q /F "%%u\AppData\LocalLow\Intel\ShaderCache\*.*" >nul 2>&1

REM D3D user level cache
    if exist "%%u\AppData\Local\D3DSCache\" (
    DEL /S /Q /F "%%u\AppData\Local\D3DSCache\*" >nul 2>&1
    )
)
call :LOG Vendor-specific GPU shader cache cleanup completed.
goto :CLEANMGR


:GPUShaderCacheDecisionComplete
call :LOG GPU and DirectX shader caches will be preserved.
goto :CLEANMGR

:CLEANMGR
    ECHO Maximizing Disk Cleanup registry settings for all safe to delete content

:: Set all the CLEANMGR registry entries for Group #69 -have a sense of humor!
    SET "_Group_No=StateFlags0069"
    SET "_RootKey=HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches"

:: Temporary Setup Files
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Active Setup Temp Folders" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Catalog Files for the Content Indexer (deletes all files in the folder c:\catalog.wci)
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Content Indexer Cleaner" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Diagnostic data viewer database files (Windows app that sends data to Microsoft)
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Diagnostic Data Viewer database Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Downloaded Program Files (ActiveX controls and Java applets downloaded from the Internet)
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Downloaded Program Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Language resources Files (unused languages and keyboard layouts)
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Language Pack" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Offline Files (Web pages)
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Offline Pages Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Old ChkDsk Files
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Old ChkDsk Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Retail Demo
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\RetailDemo Offline Content" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Update package Backup Files (old versions)
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\ServicePack Cleanup" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Setup Log files (software install logs)
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Setup Log Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Windows Update Cleanup (old system files not migrated during a Windows Upgrade)
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Update Cleanup" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

:: Windows Defender Antivirus
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Windows Defender" /v %_Group_No% /d 2 /t REG_DWORD /f /reg:64	>nul 2>&1

:: Windows Upgrade log files
    "%SystemRoot%\System32\reg.exe" ADD "%_RootKey%\Windows Upgrade Log Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1

::Entries replaced with manual routines


:: Temporary Files (%Windir%\Temp and %Windir%\Logs)
    REM REG ADD "%_RootKey%\Temporary Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\Temporary Files" /v %_Group_No% /f /reg:64 >nul 2>&1

:: Branch Cache (WAN bandwidth optimization)
    REM REG ADD "%_RootKey%\BranchCache" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\BranchCache" /v %_Group_No% /f /reg:64 >nul 2>&1

:: Thumbnails (Explorer will recreate thumbnails as each folder is viewed.) already replaced as a manual routine
    REM REG ADD "%_RootKey%\Thumbnail Cache" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\Thumbnail Cache" /v %_Group_No% /f /reg:64 >nul 2>&1

:: Delivery Optimization Files (service to share bandwidth for uploading Windows updates) -Already replaced with manual routine
    REM REG ADD "%_RootKey%\Delivery Optimization Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\Delivery Optimization Files" /v %_Group_No% /f /reg:64 >nul 2>&1

:: Recycle Bin cleanup follows the user's explicit BeardSweeper choice.Redundant -Already replaced with manual routine
    ::if "!TBOK_CLEAN_RECYCLEBIN!"=="1" (
        REM REG ADD "%_RootKey%\Recycle Bin" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64 >nul 2>&1
    ::) else (
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\Recycle Bin" /v %_Group_No% /f /reg:64 >nul 2>&1
::)

:: Temporary Internet Files -Already replaced with manual routine
    REM REG ADD "%_RootKey%\Internet Cache Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\Internet Cache Files" /v %_Group_No% /f /reg:64 >nul 2>&1

:: Windows error reports and feedback diagnostics -Already processed manually by manual routine
    REM REG ADD "%_RootKey%\Windows Error Reporting Files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64 	>nul 2>&1
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\Windows Error Reporting Files" /v %_Group_No% /f /reg:64 >nul 2>&1

:: System Error memory dump files (These can be very large if the system has crashed) -Already replaced with manual routine
    REM REG ADD "%_RootKey%\System error memory dump files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\System error memory dump files" /v %_Group_No% /f /reg:64 >nul 2>&1

:: System Error minidump files (smaller memory crash dumps) -Already replaced with manual routine
    REM REG ADD "%_RootKey%\System error minidump files" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64	>nul 2>&1
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\System error minidump files" /v %_Group_No% /f /reg:64 >nul 2>&1

:: Windows DirectX shader cache follows the user's GPU cache decision.
    ::if "!TBOK_CLEAN_GPU_CACHE!"=="1" (
        REM REG ADD "%_RootKey%\D3D Shader Cache" /v %_Group_No% /t REG_DWORD /d 00000002 /f /reg:64 >nul 2>&1
        ::call :LOG Windows DirectX shader cache was selected for Disk Cleanup.
    ::) else (
    "%SystemRoot%\System32\reg.exe" DELETE "%_RootKey%\D3D Shader Cache" /v %_Group_No% /f /reg:64 >nul 2>&1
        ::call :LOG Windows DirectX shader cache was excluded from Disk Cleanup.
::)

call :LOG Disk Cleanup registry settings completed.
call :LOG Running Windows Disk Cleanup. This can take a while.
call :LOG CleanMgr timeout is 30 minutes.

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$p=Start-Process -FilePath cleanmgr.exe -ArgumentList '/sagerun:69' -PassThru;try{Wait-Process -Id $p.Id -Timeout 1800 -ErrorAction Stop;exit 0}catch{if(-not $p.HasExited){Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue};exit 2}" >nul 2>&1

set "CleanMgrRC=!ERRORLEVEL!"

if "!CleanMgrRC!"=="0" (
    call :LOG Disk Cleanup completed successfully.
) else if "!CleanMgrRC!"=="2" (
    call :LOG WARNING: Disk Cleanup exceeded the 30 minute timeout.
    call :LOG WARNING: CleanMgr was terminated and processing will continue.
) else (
    call :LOG WARNING: Disk Cleanup returned exit code !CleanMgrRC!.
)

call :LOG Cleaning superseded Windows component-store versions.

set "TBOK_DISM_OUTPUT=%TEMP%\TBOK-DISM-%RANDOM%-%RANDOM%.out"
set "TBOK_DISM_ERROR=%TEMP%\TBOK-DISM-%RANDOM%-%RANDOM%.err"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "try{$p=Start-Process -FilePath ($env:SystemRoot+'\System32\Dism.exe') -ArgumentList '/Online','/Cleanup-Image','/StartComponentCleanup' -PassThru -RedirectStandardOutput $env:TBOK_DISM_OUTPUT -RedirectStandardError $env:TBOK_DISM_ERROR;try{Wait-Process -Id $p.Id -Timeout 1800 -ErrorAction Stop;exit $p.ExitCode}catch{if(-not $p.HasExited){Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue};exit 2}}catch{exit 1}" >>"%LOGFILE%" 2>&1
set "ComponentCleanupRC=!ERRORLEVEL!"
if exist "!TBOK_DISM_OUTPUT!" type "!TBOK_DISM_OUTPUT!" >>"%LOGFILE%"
if exist "!TBOK_DISM_ERROR!" type "!TBOK_DISM_ERROR!" >>"%LOGFILE%"
if exist "!TBOK_DISM_OUTPUT!" del /q "!TBOK_DISM_OUTPUT!" >nul 2>&1
if exist "!TBOK_DISM_ERROR!" del /q "!TBOK_DISM_ERROR!" >nul 2>&1
set "TBOK_DISM_OUTPUT="
set "TBOK_DISM_ERROR="

if "!ComponentCleanupRC!"=="2" (
    call :LOG WARNING: DISM component-store cleanup exceeded the 30 minute timeout and was terminated.
) else if not "!ComponentCleanupRC!"=="0" (
    call :LOG WARNING: Component-store cleanup returned exit code !ComponentCleanupRC!.
) else (
    call :LOG Component-store cleanup completed successfully.
)

set "_Group_No="
set "_RootKey="
set "TBOK_CLEAN_GPU_CACHE="

if not "!CleanMgrRC!"=="0" (
    set "TBOK_BEARDSWEEPER_FAILED=1"
)
if not "!ComponentCleanupRC!"=="0" (
    set "TBOK_BEARDSWEEPER_FAILED=1"
)
if defined TBOK_NONINTERACTIVE (
    call :LOG Noninteractive cleanup: restore-point and previous-Windows-install removal was skipped.
    goto :BeardsweeperEND
)

:PreviousWindowsInstalls
set "TBOK_PREVIOUS_WINDOWS_FOUND=0"

if exist "%SystemDrive%\Windows.old\" (
    set "TBOK_PREVIOUS_WINDOWS_FOUND=1"
    call :LOG FOUND: %SystemDrive%\Windows.old
)
if exist "%SystemDrive%\$Windows.~BT\" (
    set "TBOK_PREVIOUS_WINDOWS_FOUND=1"
    call :LOG FOUND: %SystemDrive%\$Windows.~BT
)
if exist "%SystemDrive%\$Windows.~WS\" (
    set "TBOK_PREVIOUS_WINDOWS_FOUND=1"
    call :LOG FOUND: %SystemDrive%\$Windows.~WS
)
if "!TBOK_PREVIOUS_WINDOWS_FOUND!"=="0" (
    call :LOG No previous Windows installation folders were found. Cleanup was skipped.
    set "TBOK_PREVIOUS_WINDOWS_FOUND="
    goto :BeardsweeperEND
)
set "TBOK_PREVIOUS_WINDOWS_FOUND="
call :LOG Previous Windows installation files were detected that can be removed.

	ECHO	//////////////////////////////////////////////////////////////////////////////////////
	ECHO	/////  Warning! To Maximize Free Space, Previous Windows installation            /////
	ECHO	/////  Cleanup process is about to begin.  You will NOT be able to               /////
	ECHO	/////  restore your pc to a previous installation if you continue.               /////
	ECHO	//////////////////////////////////////////////////////////////////////////////////////
	ECHO Are you sure you wish to continue? [Y/N] Default is N
	"%SystemRoot%\System32\choice.exe" /C YN /N /T 10 /D N

IF ERRORLEVEL 2 GOTO :BeardsweeperEND
IF ERRORLEVEL 1 GOTO :oldwindowsinstalls

:oldwindowsinstalls
call :LOG Removal of old Windows installations will proceed

:Windows.old
::The obvious Windows.old folder that is visible
	IF exist "%systemDrive%\Windows.old" (
	takeown /F "%systemDrive%\Windows.old" /A /R /D Y >nul 2>&1
	icacls "%systemdrive%\Windows.old" /grant *S-1-5-32-544:F /T /C /Q >nul 2>&1
	RD /s /q "%systemdrive%\Windows.old" >nul 2>&1
	) else goto windowsbt
:Windowsbt
::$Windows.~BT hidden folder
	IF exist "%systemDrive%\$Windows.~BT" (
	takeown /F "%systemDrive%\$Windows.~BT" /A /R /D Y >nul 2>&1
	icacls "%systemdrive%\$Windows.~BT\*.*" /T /grant *S-1-5-32-544:F /C /Q >nul 2>&1
	RD /s /q "%systemDrive%\$Windows.~BT" >nul 2>&1
	) else goto Windowsws
:Windowsws
::$Windows.~WS hidden folder
IF exist "%systemdrive%\$Windows.~WS" (
	takeown /F "%systemDrive%\$Windows.~WS" /A /R /D Y >nul 2>&1
	icacls "%systemdrive%\$Windows.~WS\*.*" /T /grant *S-1-5-32-544:F /C /Q >nul 2>&1
	RD /s /q "%systemDrive%\$Windows.~WS" >nul 2>&1
	) else (
	ECHO No previous windows version folders found
	)

:removeRestorePoints
:: Commented out because this action can trigger antivirus products, if you want to include this, remove the "::"
::vssadmin delete shadows /all >nul 2>&1
::Remove the "::" if you want the system to create a new restore point.
::wmic.exe /Namespace:\\root\default Path SystemRestore Call CreateRestorePoint "AfterDiskCleanup", 100, 7 >nul 2>&1

:BeardsweeperEND
call :LOG *********************************************************************
call :LOG BeardSweeper disk-space results:

set "TBOK_DISK_FREE_AFTER="
for /f "usebackq delims=" %%A in (`
    %SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $d=Get-CimInstance -ClassName Win32_LogicalDisk -Filter ('DeviceID='''+$env:SystemDrive+'''') -ErrorAction Stop;" ^
    "    if($null -eq $d){throw 'System drive was not returned.'};" ^
    "    [Console]::WriteLine([string][uint64]$d.FreeSpace);" ^
    "    exit 0;" ^
    "} catch {" ^
    "    exit 1;" ^
    "}" 2^>nul
`) do (
    set "TBOK_DISK_FREE_AFTER=%%A"
)

if defined TBOK_DISK_FREE_BEFORE if defined TBOK_DISK_FREE_AFTER if defined TBOK_DISK_TOTAL (
    set "TBOK_DISK_RESULT_FILE=%TEMP%\TBOK-BeardSweeperResult-%RANDOM%-%RANDOM%.txt"

    "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
        "try {" ^
        "    $before=[double]$env:TBOK_DISK_FREE_BEFORE;" ^
        "    $after=[double]$env:TBOK_DISK_FREE_AFTER;" ^
        "    $total=[double]$env:TBOK_DISK_TOTAL;" ^
        "    if($total -le 0){throw 'System-drive size was zero.'};" ^
        "    $saved=$after-$before;" ^
        "    $savedPercent=100*$saved/$total;" ^
        "    $freePercent=100*$after/$total;" ^
        "    Write-Output ('RECOVERED_GB={0:N2}' -f ($saved/1GB));" ^
        "    Write-Output ('RECOVERED_PERCENT={0:N2}' -f $savedPercent);" ^
        "    Write-Output ('FREE_GB={0:N2}' -f ($after/1GB));" ^
        "    Write-Output ('TOTAL_GB={0:N2}' -f ($total/1GB));" ^
        "    Write-Output ('FREE_PERCENT={0:N1}' -f $freePercent);" ^
        "    exit 0;" ^
        "} catch {" ^
        "    Write-Output ('ERROR=' + $_.Exception.Message);" ^
        "    exit 1;" ^
        "}" >"!TBOK_DISK_RESULT_FILE!" 2>&1

    set "TBOK_DISK_RESULT_RC=!ERRORLEVEL!"
    set "TBOK_RECOVERED_GB="
    set "TBOK_RECOVERED_PERCENT="
    set "TBOK_FINAL_FREE_GB="
    set "TBOK_FINAL_TOTAL_GB="
    set "TBOK_FINAL_FREE_PERCENT="

    if exist "!TBOK_DISK_RESULT_FILE!" (
        for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_DISK_RESULT_FILE!") do (
            if /I "%%A"=="RECOVERED_GB" set "TBOK_RECOVERED_GB=%%B"
            if /I "%%A"=="RECOVERED_PERCENT" set "TBOK_RECOVERED_PERCENT=%%B"
            if /I "%%A"=="FREE_GB" set "TBOK_FINAL_FREE_GB=%%B"
            if /I "%%A"=="TOTAL_GB" set "TBOK_FINAL_TOTAL_GB=%%B"
            if /I "%%A"=="FREE_PERCENT" set "TBOK_FINAL_FREE_PERCENT=%%B"

            if /I "%%A"=="ERROR" (
                >>"!LOGFILE!" echo([!DATE! !TIME!] ERROR: BeardSweeper disk-space result calculation failed: %%B
            )
        )

        del /q "!TBOK_DISK_RESULT_FILE!" >nul 2>&1
    )

    if "!TBOK_DISK_RESULT_RC!"=="0" if defined TBOK_RECOVERED_GB (
        echo Net free-space change: !TBOK_RECOVERED_GB! GB ^(!TBOK_RECOVERED_PERCENT!%% of system drive^)
        echo Current free space: !TBOK_FINAL_FREE_GB! GB of !TBOK_FINAL_TOTAL_GB! GB ^(!TBOK_FINAL_FREE_PERCENT!%% free^)

        >>"!LOGFILE!" echo([!DATE! !TIME!] Net free-space change: !TBOK_RECOVERED_GB! GB - !TBOK_RECOVERED_PERCENT! percent of system drive.
        >>"!LOGFILE!" echo([!DATE! !TIME!] Current free space: !TBOK_FINAL_FREE_GB! GB of !TBOK_FINAL_TOTAL_GB! GB - !TBOK_FINAL_FREE_PERCENT! percent free.
    ) else (
        echo BeardSweeper disk-space results could not be calculated.
        call :LOG WARNING: BeardSweeper disk-space results could not be calculated.
    )

    set "TBOK_DISK_RESULT_FILE="
    set "TBOK_DISK_RESULT_RC="
    set "TBOK_RECOVERED_GB="
    set "TBOK_RECOVERED_PERCENT="
    set "TBOK_FINAL_FREE_GB="
    set "TBOK_FINAL_TOTAL_GB="
    set "TBOK_FINAL_FREE_PERCENT="
) else (
    echo BeardSweeper disk-space results are unavailable.
    call :LOG WARNING: BeardSweeper did not retain all required disk-space measurements.
)
call :LOG *********************************************************************

set "TBOK_DISK_FREE_BEFORE="
set "TBOK_DISK_FREE_AFTER="
set "TBOK_DISK_TOTAL="
set "TBOK_DISK_FREE_BEFORE_GB="
set "TBOK_DISK_TOTAL_GB="
set "TBOK_DISK_FREE_BEFORE_PERCENT="


ECHO All cleanup stages have finished.

:endmusic
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $soundPath=Join-Path $env:WINDIR 'Media\Windows Logon.wav';" ^
    "    if(Test-Path -LiteralPath $soundPath -PathType Leaf){" ^
    "        $player=New-Object System.Media.SoundPlayer $soundPath;" ^
    "        $player.PlaySync();" ^
    "    };" ^
    "    exit 0;" ^
    "} catch {" ^
    "    exit 1;" ^
    "}" >nul 2>&1

set "BeardSweeperSoundRC=!ERRORLEVEL!"

if not "!BeardSweeperSoundRC!"=="0" (
    >>"!LOGFILE!" echo([!DATE! !TIME!] NOTICE: BeardSweeper completion sound could not be played.
)

set "BeardSweeperSoundRC="

if "!TBOK_BEARDSWEEPER_FAILED!"=="1" (
    call :LOG WARNING: BeardSweeper completed with one or more cleanup failures.
    set "TBOK_BEARDSWEEPER_FAILED="
    exit /b 1
)

if defined TBOK_CLEANUP_PROFILE_INVENTORY if exist "!TBOK_CLEANUP_PROFILE_INVENTORY!" del /q "!TBOK_CLEANUP_PROFILE_INVENTORY!" >nul 2>&1
set "TBOK_CLEANUP_PROFILE_INVENTORY="
call :LOG BeardSweeper cleanup completed successfully.
set "TBOK_BEARDSWEEPER_FAILED="
exit /b 0

:Finished
setlocal DisableDelayedExpansion
echo(
echo(***********************ALL FINISHED!***********************
echo(.
echo(.              IF THIS SCRIPT HELPED YOU OUT
echo(.               CONSIDER BUYING ME A COFFEE
echo(.          "https://buymeacoffee.com/thebeardofl"
echo(.
echo(***********************ALL FINISHED!***********************
endlocal
call :LOG ***********************ALL FINISHED!***********************
call :LOG .
call :LOG .              IF THIS SCRIPT HELPED YOU OUT
call :LOG .               CONSIDER BUYING ME A COFFEE
call :LOG .          "https://buymeacoffee.com/thebeardofl"
call :LOG .
call :LOG ***********************ALL FINISHED!***********************

if defined TBOK_NONINTERACTIVE (
    if defined TBOK_RUN_RESTART (
        if not "!TBOK_FINAL_RC!"=="0" (
            call :LOG WARNING: /RESTART was requested, but one or more requested operations failed.
            call :LOG WARNING: Automatic restart was skipped.
            goto :EXIT
        )
        call :LOG Noninteractive execution completed successfully.
        call :LOG /RESTART specified. The computer will now restart.
        goto :RESTART
    )
    if defined TBOK_REMOTE_EXECUTION (
        call :LOG Remote execution detected. Any requested restart is delegated to the remote controller.
        call :LOG The controller will restart the target only after exit-code collection, log retrieval, and artifact cleanup.
    ) else (
        call :LOG Noninteractive execution detected. The computer will not restart automatically.
        call :LOG Restart the computer manually when appropriate.
    )
    goto :EXIT
)

if defined TBOK_RESTART_RECOMMENDED echo(%CLR_WARN%A restart is recommended to finish applying the changes.%CLR_RESET%
"%SystemRoot%\System32\choice.exe" /c RME /n /m "Restart now, Menu, or Exit? [R/M/E]: " 2>>"%LOGFILE%"
set "RestartChoiceRC=%ERRORLEVEL%"

if "%RestartChoiceRC%"=="255" (
    call :LOG NOTICE: Interactive console input is unavailable.
    call :LOG The script will exit without restarting the computer.
    goto :EXIT
)

if "%RestartChoiceRC%"=="3" (
    call :LOG Exit selected. The computer will not restart automatically.
    goto :EXIT
)

if "%RestartChoiceRC%"=="2" (
    call :LOG Returning to the main menu without restarting.
    set "TBOK_NONINTERACTIVE="
    goto :MENU
)

if "%RestartChoiceRC%"=="1" (
    goto :RESTART
)

call :LOG WARNING: Unexpected restart prompt return code: %RestartChoiceRC%.
call :LOG The script will exit without restarting the computer.
goto :EXIT

:RESTART
call :LOG Restarting PC.
call :CleanupTemporaryPlans
set "TBOK_EXIT_RC=!TBOK_FINAL_RC!"
if not defined TBOK_EXIT_RC set "TBOK_EXIT_RC=0"
shutdown.exe /r /t 1
endlocal & exit /b %TBOK_EXIT_RC%

:EXIT
call :LOG Script exiting.
call :CleanupTemporaryPlans
set "TBOK_EXIT_RC=!TBOK_FINAL_RC!"
if not defined TBOK_EXIT_RC set "TBOK_EXIT_RC=0"
endlocal & exit /b %TBOK_EXIT_RC%

::TBOK-CAPTURE-SERVICE-PLAN-PS-BEGIN::
::TBOK-CAPTURE-SERVICE-PLAN-PS::$ProgressPreference='SilentlyContinue';
::TBOK-CAPTURE-SERVICE-PLAN-PS::$InformationPreference='SilentlyContinue';
::TBOK-CAPTURE-SERVICE-PLAN-PS::$ErrorActionPreference='Stop';
::TBOK-CAPTURE-SERVICE-PLAN-PS::$lines=@(Get-Content -LiteralPath $env:TBOK_SERVICE_PLAN);
::TBOK-CAPTURE-SERVICE-PLAN-PS::$all=@(Get-CimInstance Win32_Service);
::TBOK-CAPTURE-SERVICE-PLAN-PS::$seen=New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase);
::TBOK-CAPTURE-SERVICE-PLAN-PS::if(Test-Path $env:TBOK_STATE_INDEX){Get-Content $env:TBOK_STATE_INDEX|%{[void]$seen.Add($_)}};
::TBOK-CAPTURE-SERVICE-PLAN-PS::$rec=New-Object Collections.Generic.List[string];
::TBOK-CAPTURE-SERVICE-PLAN-PS::$idx=New-Object Collections.Generic.List[string];
::TBOK-CAPTURE-SERVICE-PLAN-PS::foreach($line in $lines){$p=$line.Split('|',2);
::TBOK-CAPTURE-SERVICE-PLAN-PS::if($p.Count-ne2){continue};
::TBOK-CAPTURE-SERVICE-PLAN-PS::foreach($x in @($all|? Name -Like $p[0])){$id=('Service|'+$x.Name).ToUpperInvariant();
::TBOK-CAPTURE-SERVICE-PLAN-PS::$sha=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($id))).Replace('-','');
::TBOK-CAPTURE-SERVICE-PLAN-PS::if($seen.Add($sha)){$rp='Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\'+$x.Name;
::TBOK-CAPTURE-SERVICE-PLAN-PS::$de=$false;
::TBOK-CAPTURE-SERVICE-PLAN-PS::$dv=0;
::TBOK-CAPTURE-SERVICE-PLAN-PS::try{$dv=[uint32](Get-ItemPropertyValue $rp DelayedAutoStart -EA Stop);
::TBOK-CAPTURE-SERVICE-PLAN-PS::$de=$true}catch{};
::TBOK-CAPTURE-SERVICE-PLAN-PS::$o=[ordered]@{Kind='Service';
::TBOK-CAPTURE-SERVICE-PLAN-PS::Identity=$id;
::TBOK-CAPTURE-SERVICE-PLAN-PS::Operation=$env:TBOK_CAPTURE_OP;
::TBOK-CAPTURE-SERVICE-PLAN-PS::Name=$x.Name;
::TBOK-CAPTURE-SERVICE-PLAN-PS::StartMode=$x.StartMode;
::TBOK-CAPTURE-SERVICE-PLAN-PS::DelayedAutoStartExisted=$de;
::TBOK-CAPTURE-SERVICE-PLAN-PS::DelayedAutoStart=$dv;
::TBOK-CAPTURE-SERVICE-PLAN-PS::State=$x.State;
::TBOK-CAPTURE-SERVICE-PLAN-PS::Captured=(Get-Date).ToString('o')};
::TBOK-CAPTURE-SERVICE-PLAN-PS::$rec.Add(($o|ConvertTo-Json -Compress));
::TBOK-CAPTURE-SERVICE-PLAN-PS::$idx.Add($sha)}}};
::TBOK-CAPTURE-SERVICE-PLAN-PS::if($rec.Count){$pm=Join-Path (Split-Path $env:TBOK_STATE_MANIFEST) ('.pending-'+[guid]::NewGuid().ToString('N')+'.jsonl');
::TBOK-CAPTURE-SERVICE-PLAN-PS::$pi=$pm+'.index';
::TBOK-CAPTURE-SERVICE-PLAN-PS::try{[IO.File]::WriteAllLines($pm,$rec,[Text.UTF8Encoding]::new($false));
::TBOK-CAPTURE-SERVICE-PLAN-PS::[IO.File]::WriteAllLines($pi,$idx,[Text.Encoding]::ASCII);
::TBOK-CAPTURE-SERVICE-PLAN-PS::Get-Content $pm|%{$_|ConvertFrom-Json|Out-Null};
::TBOK-CAPTURE-SERVICE-PLAN-PS::$mx=[Threading.Mutex]::new($false,'Global\TBOKSelectiveManifest');
::TBOK-CAPTURE-SERVICE-PLAN-PS::$held=$false;
::TBOK-CAPTURE-SERVICE-PLAN-PS::try{$held=$mx.WaitOne([TimeSpan]::FromMinutes(2));
::TBOK-CAPTURE-SERVICE-PLAN-PS::if(-not$held){throw'Manifest mutex timeout'};
::TBOK-CAPTURE-SERVICE-PLAN-PS::$utf=[Text.UTF8Encoding]::new($false);
::TBOK-CAPTURE-SERVICE-PLAN-PS::$mw=[IO.StreamWriter]::new($env:TBOK_STATE_MANIFEST,$true,$utf);
::TBOK-CAPTURE-SERVICE-PLAN-PS::$iw=[IO.StreamWriter]::new($env:TBOK_STATE_INDEX,$true,$utf);
::TBOK-CAPTURE-SERVICE-PLAN-PS::try{Get-Content $pm|%{$mw.WriteLine($_)};
::TBOK-CAPTURE-SERVICE-PLAN-PS::Get-Content $pi|%{$iw.WriteLine($_)};
::TBOK-CAPTURE-SERVICE-PLAN-PS::$mw.Flush();
::TBOK-CAPTURE-SERVICE-PLAN-PS::$iw.Flush()}finally{$mw.Dispose();
::TBOK-CAPTURE-SERVICE-PLAN-PS::$iw.Dispose()}}finally{if($held){$mx.ReleaseMutex()};
::TBOK-CAPTURE-SERVICE-PLAN-PS::$mx.Dispose()}}finally{Remove-Item $pm,$pi -Force -EA SilentlyContinue}};
::TBOK-CAPTURE-SERVICE-PLAN-PS::Write-Output ('Batched service originals captured='+$rec.Count)
::TBOK-CAPTURE-SERVICE-PLAN-PS-END::
::TBOK-CAPTURE-TASK-PLAN-PS-BEGIN::
::TBOK-CAPTURE-TASK-PLAN-PS::$ProgressPreference='SilentlyContinue';
::TBOK-CAPTURE-TASK-PLAN-PS::$InformationPreference='SilentlyContinue';
::TBOK-CAPTURE-TASK-PLAN-PS::$ErrorActionPreference='Stop';
::TBOK-CAPTURE-TASK-PLAN-PS::$lines=@(Get-Content -LiteralPath $env:TBOK_TASK_PLAN);
::TBOK-CAPTURE-TASK-PLAN-PS::$all=@(Get-ScheduledTask);
::TBOK-CAPTURE-TASK-PLAN-PS::$seen=New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase);
::TBOK-CAPTURE-TASK-PLAN-PS::if(Test-Path $env:TBOK_STATE_INDEX){Get-Content $env:TBOK_STATE_INDEX|%{[void]$seen.Add($_)}};
::TBOK-CAPTURE-TASK-PLAN-PS::$rec=New-Object Collections.Generic.List[string];
::TBOK-CAPTURE-TASK-PLAN-PS::$idx=New-Object Collections.Generic.List[string];
::TBOK-CAPTURE-TASK-PLAN-PS::foreach($line in $lines){$p=$line.Split('|',2);
::TBOK-CAPTURE-TASK-PLAN-PS::if($p.Count-ne2){continue};
::TBOK-CAPTURE-TASK-PLAN-PS::$path=$p[0].Trim();
::TBOK-CAPTURE-TASK-PLAN-PS::$name=$p[1].Trim();
::TBOK-CAPTURE-TASK-PLAN-PS::$id=('Task|'+$path+$name).ToUpperInvariant();
::TBOK-CAPTURE-TASK-PLAN-PS::$sha=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($id))).Replace('-','');
::TBOK-CAPTURE-TASK-PLAN-PS::if($seen.Add($sha)){$t=$all|?{$_.TaskPath-eq$path-and$_.TaskName-eq$name}|select -First 1;
::TBOK-CAPTURE-TASK-PLAN-PS::$o=[ordered]@{Kind='Task';
::TBOK-CAPTURE-TASK-PLAN-PS::Identity=$id;
::TBOK-CAPTURE-TASK-PLAN-PS::Operation=$env:TBOK_CAPTURE_OP;
::TBOK-CAPTURE-TASK-PLAN-PS::TaskPath=$path;
::TBOK-CAPTURE-TASK-PLAN-PS::TaskName=$name;
::TBOK-CAPTURE-TASK-PLAN-PS::Existed=($null-ne$t);
::TBOK-CAPTURE-TASK-PLAN-PS::Enabled=if($t){$t.State-ne'Disabled'}else{$null};
::TBOK-CAPTURE-TASK-PLAN-PS::Captured=(Get-Date).ToString('o')};
::TBOK-CAPTURE-TASK-PLAN-PS::$rec.Add(($o|ConvertTo-Json -Compress));
::TBOK-CAPTURE-TASK-PLAN-PS::$idx.Add($sha)}};
::TBOK-CAPTURE-TASK-PLAN-PS::if($rec.Count){$pm=Join-Path (Split-Path $env:TBOK_STATE_MANIFEST) ('.pending-'+[guid]::NewGuid().ToString('N')+'.jsonl');
::TBOK-CAPTURE-TASK-PLAN-PS::$pi=$pm+'.index';
::TBOK-CAPTURE-TASK-PLAN-PS::try{[IO.File]::WriteAllLines($pm,$rec,[Text.UTF8Encoding]::new($false));
::TBOK-CAPTURE-TASK-PLAN-PS::[IO.File]::WriteAllLines($pi,$idx,[Text.Encoding]::ASCII);
::TBOK-CAPTURE-TASK-PLAN-PS::Get-Content $pm|%{$_|ConvertFrom-Json|Out-Null};
::TBOK-CAPTURE-TASK-PLAN-PS::$mx=[Threading.Mutex]::new($false,'Global\TBOKSelectiveManifest');
::TBOK-CAPTURE-TASK-PLAN-PS::$held=$false;
::TBOK-CAPTURE-TASK-PLAN-PS::try{$held=$mx.WaitOne([TimeSpan]::FromMinutes(2));
::TBOK-CAPTURE-TASK-PLAN-PS::if(-not$held){throw'Manifest mutex timeout'};
::TBOK-CAPTURE-TASK-PLAN-PS::$utf=[Text.UTF8Encoding]::new($false);
::TBOK-CAPTURE-TASK-PLAN-PS::$mw=[IO.StreamWriter]::new($env:TBOK_STATE_MANIFEST,$true,$utf);
::TBOK-CAPTURE-TASK-PLAN-PS::$iw=[IO.StreamWriter]::new($env:TBOK_STATE_INDEX,$true,$utf);
::TBOK-CAPTURE-TASK-PLAN-PS::try{Get-Content $pm|%{$mw.WriteLine($_)};
::TBOK-CAPTURE-TASK-PLAN-PS::Get-Content $pi|%{$iw.WriteLine($_)};
::TBOK-CAPTURE-TASK-PLAN-PS::$mw.Flush();
::TBOK-CAPTURE-TASK-PLAN-PS::$iw.Flush()}finally{$mw.Dispose();
::TBOK-CAPTURE-TASK-PLAN-PS::$iw.Dispose()}}finally{if($held){$mx.ReleaseMutex()};
::TBOK-CAPTURE-TASK-PLAN-PS::$mx.Dispose()}}finally{Remove-Item $pm,$pi -Force -EA SilentlyContinue}};
::TBOK-CAPTURE-TASK-PLAN-PS::Write-Output ('Batched task originals captured='+$rec.Count)
::TBOK-CAPTURE-TASK-PLAN-PS-END::
::TBOK-REGISTRY-AUDIT-PS-BEGIN::
::TBOK-REGISTRY-AUDIT-PS::$ProgressPreference='SilentlyContinue';$InformationPreference='SilentlyContinue';$ErrorActionPreference='Stop';
::TBOK-REGISTRY-AUDIT-PS::function Clean([object]$v){if($null-eq$v){return '-'};$x=[string]$v;$x=$x.Replace("`t",' ').Replace("`r",' ').Replace("`n",' ').Replace('|','/');if($x.Length-eq0){return '<EMPTY>'};return $x}
::TBOK-REGISTRY-AUDIT-PS::function KindName($k){switch([string]$k){'String'{'REG_SZ'}'ExpandString'{'REG_EXPAND_SZ'}'DWord'{'REG_DWORD'}'QWord'{'REG_QWORD'}'MultiString'{'REG_MULTI_SZ'}'Binary'{'REG_BINARY'}default{[string]$k}}}
::TBOK-REGISTRY-AUDIT-PS::function U64($q){if($q -is [int]){return [uint64][BitConverter]::ToUInt32([BitConverter]::GetBytes($q),0)};if($q -is [long]){return [BitConverter]::ToUInt64([BitConverter]::GetBytes($q),0)};return [uint64]$q};
::TBOK-REGISTRY-AUDIT-PS::function TargetNumber([string]$x){if($x -match '^0x[0-9a-f]+$'){return [Convert]::ToUInt64($x.Substring(2),16)};return [Convert]::ToUInt64($x,10)}
::TBOK-REGISTRY-AUDIT-PS::$out=[Collections.Generic.List[string]]::new();$cache=@{};$lines=@(Get-Content -LiteralPath $env:TBOK_REG_AUDIT_PLAN -ErrorAction Stop);$ordinal=0
::TBOK-REGISTRY-AUDIT-PS::foreach($line in $lines){$ordinal++;if([string]::IsNullOrWhiteSpace($line)){continue};$p=$line.Split("`t");if($p.Count-lt9){$out.Add(('UNKNOWN|Registry target '+$ordinal+'|-|-|-|Registry|Malformed plan record'));continue};$mode,$view,$path,$name,$expectedType,$expectedData,$desc,$action,$category=$p[0..8];$status='UNKNOWN';$current='-';$target=(Clean ($expectedData+' ['+$expectedType+']'));$reason='-';try{$root,$sub=$path.Split('\',2);$h=switch -Regex($root){'^HKLM$|^HKEY_LOCAL_MACHINE$'{[Microsoft.Win32.RegistryHive]::LocalMachine}'^HKCU$|^HKEY_CURRENT_USER$'{[Microsoft.Win32.RegistryHive]::CurrentUser}'^HKU$|^HKEY_USERS$'{[Microsoft.Win32.RegistryHive]::Users}default{throw('Unsupported hive '+$root)}};$rv=if($view-eq'Registry32'){[Microsoft.Win32.RegistryView]::Registry32}else{[Microsoft.Win32.RegistryView]::Registry64};$baseKeyId=([int]$h).ToString()+'|'+([int]$rv).ToString();if(-not$cache.ContainsKey($baseKeyId)){$cache[$baseKeyId]=[Microsoft.Win32.RegistryKey]::OpenBaseKey($h,$rv)};$k=$cache[$baseKeyId].OpenSubKey($sub,$false);$vn=if($mode-eq'DEFAULTEMPTY'){''}else{$name};$exists=($null-ne$k)-and($k.GetValueNames()-contains$vn);if($mode-eq'ABSENT'){if(-not$exists){$status='PASS';$current='Absent';$target='Absent'}else{$kind=$k.GetValueKind($vn);$v=$k.GetValue($vn,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames);$current=Clean(([string]$v)+' ['+(KindName $kind)+']');$status='CHANGE'}}elseif(-not$exists){$status='CHANGE';$current='Not configured'}else{$kind=$k.GetValueKind($vn);$type=KindName $kind;$v=$k.GetValue($vn,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames);$data=if($kind-eq[Microsoft.Win32.RegistryValueKind]::Binary){[BitConverter]::ToString([byte[]]$v).Replace('-','')}elseif($kind-eq[Microsoft.Win32.RegistryValueKind]::MultiString){([string[]]$v)-join'\0'}else{[string]$v};$current=Clean($data+' ['+$type+']');if($type-ne$expectedType){$status='CHANGE'}elseif($mode-eq'DEFAULTEMPTY'){$status=if([string]::IsNullOrEmpty([string]$data)){'PASS'}else{'CHANGE'}}elseif($expectedType-in@('REG_DWORD','REG_QWORD')){try{$status=if((U64 $v)-eq(TargetNumber $expectedData)){'PASS'}else{'CHANGE'}}catch{$status='CHANGE'}}else{$status=if(([string]$data).Equals([string]$expectedData,[StringComparison]::OrdinalIgnoreCase)){'PASS'}else{'CHANGE'}}};if($k){$k.Dispose()}}catch{$status='UNKNOWN';$reason=Clean($_.Exception.Message)};$out.Add(($status+'|'+(Clean $desc)+'|'+(Clean $current)+'|'+(Clean $target)+'|'+(Clean $action)+'|'+(Clean $category)+'|'+(Clean $reason)))}
::TBOK-REGISTRY-AUDIT-PS::foreach($k in $cache.Values){$k.Dispose()};[IO.File]::WriteAllLines($env:TBOK_REG_AUDIT_RESULTS,$out,[Text.UTF8Encoding]::new($false))
::TBOK-REGISTRY-AUDIT-PS-END::
::TBOK-UNDO-BUILDER-PS-BEGIN::
::TBOK-UNDO-BUILDER-PS::$ErrorActionPreference='Stop'
::TBOK-UNDO-BUILDER-PS::$manifest=@(Get-Content -LiteralPath $env:TBOK_UNDO_MANIFEST|ForEach-Object{try{$_|ConvertFrom-Json}catch{}})
::TBOK-UNDO-BUILDER-PS::$records=@($manifest|Where-Object{$_ -and $_.Kind -ne 'Header'})
::TBOK-UNDO-BUILDER-PS::$ext=Import-Clixml -LiteralPath $env:TBOK_UNDO_EXTENDED
::TBOK-UNDO-BUILDER-PS::$machineGuid=Get-ItemPropertyValue 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Cryptography' MachineGuid
::TBOK-UNDO-BUILDER-PS::$lines=[Collections.Generic.List[string]]::new()
::TBOK-UNDO-BUILDER-PS::function A([string]$x){$lines.Add($x)}
::TBOK-UNDO-BUILDER-PS::$REGCMD='"%REGEXE%"'
::TBOK-UNDO-BUILDER-PS::$SC='"%SystemRoot%\System32\sc.exe"'
::TBOK-UNDO-BUILDER-PS::$FS='"%SystemRoot%\System32\findstr.exe"'
::TBOK-UNDO-BUILDER-PS::$FAIL='set "UNDO_FAILED=1"'
::TBOK-UNDO-BUILDER-PS::$script:unsupported=0
::TBOK-UNDO-BUILDER-PS::# Batch-safe text: double percent signs; reject quotes and line breaks.
::TBOK-UNDO-BUILDER-PS::function Esc([string]$s){if($null-eq$s){return ''};if($s -match '["\r\n]'){return $null};return $s.Replace('%','%%')}
::TBOK-UNDO-BUILDER-PS::# Data inside /d "...": also double trailing backslashes so reg.exe does not read \" as an escaped quote.
::TBOK-UNDO-BUILDER-PS::function EscData([string]$s){$e=Esc $s;if($null-eq$e){return $null};$m=[regex]::Match($e,'\\+$');if($m.Success){$e+=$m.Value};return $e}
::TBOK-UNDO-BUILDER-PS::function ViewArg($r){if($r.View-eq'Registry32'){' /reg:32'}elseif($r.View-eq'Registry64'){' /reg:64'}else{''}}
::TBOK-UNDO-BUILDER-PS::function Safe([string]$s){return ([regex]::Replace([string]$s,'[&|<>^()"%!]','_'))}
::TBOK-UNDO-BUILDER-PS::function Fail([string]$why){A ('echo UNDO ERROR: '+(Safe $why));A $FAIL;$script:unsupported++}
::TBOK-UNDO-BUILDER-PS::# Expected reg.exe query line ending for a VALUE record, or $null when the data cannot be matched safely with findstr.
::TBOK-UNDO-BUILDER-PS::function ExpectText($r){
::TBOK-UNDO-BUILDER-PS:: if($r.RegistryKind-ne'VALUE' -or -not $r.Existed){return $null}
::TBOK-UNDO-BUILDER-PS:: switch([string]$r.Type){
::TBOK-UNDO-BUILDER-PS::  'DWord'{return 'REG_DWORD    0x'+([uint32]$r.Data).ToString('x')}
::TBOK-UNDO-BUILDER-PS::  'QWord'{return 'REG_QWORD    0x'+([uint64]$r.Data).ToString('x')}
::TBOK-UNDO-BUILDER-PS::  {$_ -in 'String','ExpandString'}{$s=[string]$r.Data;if($s -match '^[A-Za-z0-9 ._:{},=+@#/-]*[A-Za-z0-9._:{},=+@#/-]$'){return $(if($_-eq'String'){'REG_SZ    '}else{'REG_EXPAND_SZ    '})+$s}}
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: return $null
::TBOK-UNDO-BUILDER-PS::}
::TBOK-UNDO-BUILDER-PS::# Emit restore commands for one record. $p is the batch-ready key path.
::TBOK-UNDO-BUILDER-PS::# Fix2: a write is issued only when the current state differs from the original,
::TBOK-UNDO-BUILDER-PS::# so unchanged values in access-controlled keys never produce false failures.
::TBOK-UNDO-BUILDER-PS::function EmitRestore($r,[string]$p){
::TBOK-UNDO-BUILDER-PS:: $v=ViewArg $r;$n=Esc ([string]$r.Name)
::TBOK-UNDO-BUILDER-PS:: if($null-eq$n){Fail 'registry value name cannot be represented safely';return}
::TBOK-UNDO-BUILDER-PS:: if(-not $r.Existed){
::TBOK-UNDO-BUILDER-PS::  if($r.RegistryKind-eq'KEY'){A ($REGCMD+' query "'+$p+'"'+$v+' >nul 2>&1');A ('if not errorlevel 1 ('+$REGCMD+' delete "'+$p+'" /f'+$v+' >nul 2>&1 || call :UndoKeyLeft "'+$p+'")')}
::TBOK-UNDO-BUILDER-PS::  elseif($r.RegistryKind-eq'DEFAULT'){A ($REGCMD+' delete "'+$p+'" /ve /f'+$v+' >nul 2>&1')}
::TBOK-UNDO-BUILDER-PS::  else{A ($REGCMD+' query "'+$p+'" /v "'+$n+'"'+$v+' >nul 2>&1');A ('if not errorlevel 1 ('+$REGCMD+' delete "'+$p+'" /v "'+$n+'" /f'+$v+' >nul 2>&1 || '+$FAIL+')')}
::TBOK-UNDO-BUILDER-PS::  return
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: if($r.RegistryKind-eq'KEY'){A ($REGCMD+' query "'+$p+'"'+$v+' >nul 2>&1');A ('if errorlevel 1 ('+$REGCMD+' add "'+$p+'" /f'+$v+' >nul 2>&1 || '+$FAIL+')');return}
::TBOK-UNDO-BUILDER-PS:: $na=if($r.RegistryKind-eq'DEFAULT'){'/ve'}else{'/v "'+$n+'"'}
::TBOK-UNDO-BUILDER-PS:: $t=[string]$r.Type;$d=$null;$rt=$null
::TBOK-UNDO-BUILDER-PS:: switch($t){
::TBOK-UNDO-BUILDER-PS::  'DWord'{$rt='REG_DWORD';$d=[string][uint32]$r.Data}
::TBOK-UNDO-BUILDER-PS::  'QWord'{$rt='REG_QWORD';$d=[string][uint64]$r.Data}
::TBOK-UNDO-BUILDER-PS::  'String'{$rt='REG_SZ';$d=EscData ([string]$r.Data)}
::TBOK-UNDO-BUILDER-PS::  'ExpandString'{$rt='REG_EXPAND_SZ';$d=EscData ([string]$r.Data)}
::TBOK-UNDO-BUILDER-PS::  'MultiString'{$rt='REG_MULTI_SZ';$parts=@($r.Data|ForEach-Object{Esc ([string]$_)});if(@($parts|Where-Object{$null-eq$_}).Count){$d=$null}else{$d=EscData ($parts -join '\0')}}
::TBOK-UNDO-BUILDER-PS::  'Binary'{$rt='REG_BINARY';$d=[BitConverter]::ToString([Convert]::FromBase64String([string]$r.Data)).Replace('-','')}
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: if(-not$rt -or $null-eq$d){Fail ('original value type or data cannot be restored by the generated script: '+(Esc ([string]$r.Path))+' '+$n);return}
::TBOK-UNDO-BUILDER-PS:: $add=$REGCMD+' add "'+$p+'" '+$na+' /t '+$rt+' /d "'+$d+'" /f'+$v+' >nul 2>&1 || '+$FAIL
::TBOK-UNDO-BUILDER-PS:: $ex=ExpectText $r
::TBOK-UNDO-BUILDER-PS:: if($ex){A ($REGCMD+' query "'+$p+'" '+$na+$v+' 2>nul | '+$FS+' /I /E /L /C:"'+$ex+'" >nul');A ('if errorlevel 1 ('+$add+')')}else{A $add}
::TBOK-UNDO-BUILDER-PS::}
::TBOK-UNDO-BUILDER-PS::# Emit post-restore verification for one record.
::TBOK-UNDO-BUILDER-PS::function EmitVerify($r,[string]$p){
::TBOK-UNDO-BUILDER-PS:: $v=ViewArg $r;$n=Esc ([string]$r.Name);if($null-eq$n){return}
::TBOK-UNDO-BUILDER-PS:: $q=if($r.RegistryKind-eq'VALUE'){$REGCMD+' query "'+$p+'" /v "'+$n+'"'+$v}else{$REGCMD+' query "'+$p+'"'+$v}
::TBOK-UNDO-BUILDER-PS:: $label='"'+$p+'" "'+$n+'"'
::TBOK-UNDO-BUILDER-PS:: if(-not $r.Existed){
::TBOK-UNDO-BUILDER-PS::  if($r.RegistryKind-eq'DEFAULT'){return}
::TBOK-UNDO-BUILDER-PS::  if($r.RegistryKind-eq'KEY'){return}
::TBOK-UNDO-BUILDER-PS::  A ($q+' >nul 2>&1');A ('if not errorlevel 1 (echo VERIFY FAILED: still present '+$label+'&'+$FAIL+')');return
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: $expect=ExpectText $r
::TBOK-UNDO-BUILDER-PS:: if($expect){A ($q+' 2>nul | '+$FS+' /I /E /L /C:"'+$expect+'" >nul')}else{A ($q+' >nul 2>&1')}
::TBOK-UNDO-BUILDER-PS:: A ('if errorlevel 1 (echo VERIFY FAILED: original value not restored '+$label+'&'+$FAIL+')')
::TBOK-UNDO-BUILDER-PS::}
::TBOK-UNDO-BUILDER-PS::# Fix8: one spelling per hive root, so HKU\SID and HKEY_USERS\SID captures of the same value
::TBOK-UNDO-BUILDER-PS::# are treated as one setting. The earliest capture wins.
::TBOK-UNDO-BUILDER-PS::function NormPath([string]$x){if($null -eq $x){return ''};return ($x -replace '^(?i)HKEY_USERS(?=\\|$)','HKU' -replace '^(?i)HKEY_LOCAL_MACHINE(?=\\|$)','HKLM' -replace '^(?i)HKEY_CURRENT_USER(?=\\|$)','HKCU')}
::TBOK-UNDO-BUILDER-PS::foreach($r in $records){if($r.Kind -eq 'Registry'){$r.Path=NormPath ([string]$r.Path);$vw=if([string]::IsNullOrEmpty([string]$r.View)){'Registry64'}else{[string]$r.View};$r.Identity=('Registry|'+[string]$r.RegistryKind+'|'+$r.Path+'|'+[string]$r.Name+'|'+$vw).ToUpperInvariant()}elseif($r.Kind -eq 'OfflineHive'){$r.MountedRoot=NormPath ([string]$r.MountedRoot)}}
::TBOK-UNDO-BUILDER-PS::# Deduplicate by identity (first capture wins) and keep capture order.
::TBOK-UNDO-BUILDER-PS::$seen=@{};$reg=[Collections.Generic.List[object]]::new()
::TBOK-UNDO-BUILDER-PS::foreach($r in $records){if($r.Kind-eq'Registry' -and $r.Identity -and -not $seen.ContainsKey([string]$r.Identity)){$seen[[string]$r.Identity]=1;$reg.Add($r);Add-Content -LiteralPath $env:TBOK_UNDO_VERIFY -Value ($r|ConvertTo-Json -Compress -Depth 6) -Encoding UTF8}}
::TBOK-UNDO-BUILDER-PS::# Profile-path to SID map for hives that may be loaded when Undo runs.
::TBOK-UNDO-BUILDER-PS::$sidByPath=@{};$pathBySid=@{}
::TBOK-UNDO-BUILDER-PS::foreach($k in @(Get-ChildItem 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' -ErrorAction SilentlyContinue)){try{$pp=[string](Get-ItemPropertyValue $k.PSPath ProfileImagePath -ErrorAction Stop);$pp=[Environment]::ExpandEnvironmentVariables($pp).TrimEnd('\');$sidByPath[$pp.ToUpperInvariant()]=$k.PSChildName;$pathBySid[$k.PSChildName.ToUpperInvariant()]=$pp}catch{}}
::TBOK-UNDO-BUILDER-PS::# Group registry records: offline mounts, user SIDs, and system.
::TBOK-UNDO-BUILDER-PS::$hiveRecs=@($records|Where-Object Kind -eq 'OfflineHive')
::TBOK-UNDO-BUILDER-PS::$groups=[ordered]@{};$system=[Collections.Generic.List[object]]::new()
::TBOK-UNDO-BUILDER-PS::foreach($r in $reg){
::TBOK-UNDO-BUILDER-PS:: $path=[string]$r.Path;$placed=$false
::TBOK-UNDO-BUILDER-PS:: foreach($h in $hiveRecs){$root=[string]$h.MountedRoot;if($root -and ($path.Equals($root,'OrdinalIgnoreCase') -or $path.StartsWith($root+'\','OrdinalIgnoreCase'))){
::TBOK-UNDO-BUILDER-PS::   $key='HIVE|'+$root.ToUpperInvariant()
::TBOK-UNDO-BUILDER-PS::   if(-not$groups.Contains($key)){$pdir=([string]$h.ProfilePath).TrimEnd('\');$sid=$null;if($h.SID -and [string]$h.SID -match '^S-1-'){$sid=[string]$h.SID}elseif($pdir -and $sidByPath.ContainsKey($pdir.ToUpperInvariant())){$sid=$sidByPath[$pdir.ToUpperInvariant()]};$groups[$key]=[pscustomobject]@{Name=$root;Sid=$sid;HiveFile=[string]$h.HiveFile;Items=[Collections.Generic.List[object]]::new()}}
::TBOK-UNDO-BUILDER-PS::   $groups[$key].Items.Add([pscustomobject]@{R=$r;Tail=$path.Substring($root.Length)});$placed=$true;break}}
::TBOK-UNDO-BUILDER-PS:: if(-not$placed){$m=[regex]::Match($path,'^(?i)(HKU|HKEY_USERS)\\(S-1-[0-9-]+)(?=\\|$)')
::TBOK-UNDO-BUILDER-PS::  if($m.Success){$sid=$m.Groups[2].Value;$key='SID|'+$sid.ToUpperInvariant()
::TBOK-UNDO-BUILDER-PS::   if(-not$groups.Contains($key)){$hf=$null;if($pathBySid.ContainsKey($sid.ToUpperInvariant())){$hf=$pathBySid[$sid.ToUpperInvariant()]+'\NTUSER.DAT'};$groups[$key]=[pscustomobject]@{Name='HKU\'+$sid;Sid=$sid;HiveFile=$hf;Items=[Collections.Generic.List[object]]::new()}}
::TBOK-UNDO-BUILDER-PS::   $groups[$key].Items.Add([pscustomobject]@{R=$r;Tail=$path.Substring($m.Length)});$placed=$true}}
::TBOK-UNDO-BUILDER-PS:: if(-not$placed){$system.Add($r)}
::TBOK-UNDO-BUILDER-PS::}
::TBOK-UNDO-BUILDER-PS::# Fix20: Windows blocks registry writes under Power\User\PowerSchemes; those values are
::TBOK-UNDO-BUILDER-PS::# restored by :RestoreGamingPowerMode, so records captured there by Fix18/Fix19 are skipped here.
::TBOK-UNDO-BUILDER-PS::$system=@($system|Where-Object{[string]$_.Path -notmatch '(?i)\\Control\\Power\\User\\PowerSchemes'})
::TBOK-UNDO-BUILDER-PS::# Fix9: every original value belongs to the operation that captured it first
::TBOK-UNDO-BUILDER-PS::# (OPTIMIZE, GAMING or TOOLS). Records from builds before Fix9 have no tag and
::TBOK-UNDO-BUILDER-PS::# are classified by what each operation writes (Fix11): Gaming writes 12 known
::TBOK-UNDO-BUILDER-PS::# registry values; every other untagged registry, service or task record is Optimize.
::TBOK-UNDO-BUILDER-PS::# Sections run newest-first: Gaming, Tools, Optimize.
::TBOK-UNDO-BUILDER-PS::function GameReg([string]$gp,[string]$gn){$gp=$gp.ToUpperInvariant();$gn=$gn.ToUpperInvariant();if($gp -match '\\MULTIMEDIA\\SYSTEMPROFILE\\TASKS\\(GAMES|AUDIO)$' -and @('PRIORITY','SCHEDULING CATEGORY','LATENCY SENSITIVE','SYSTEMRESPONSIVENESS') -contains $gn){return $true};if($gp -match '\\GAMEDVR\\GRAPHICS$' -and $gn -eq 'OPTIMIZATIONSFORWINDOWEDGAMES'){return $true};if($gp -match '\\CONTROL\\POWER\\POWERTHROTTLING$' -and @('POWERTHROTTLINGOFF','NOLAZYMODE','ALWAYSON') -contains $gn){return $true};if($gp -match '\\CONTROL\\GRAPHICSDRIVERS$' -and $gn -eq 'HWSCHMODE'){return $true};return $false}
::TBOK-UNDO-BUILDER-PS::function OpOf($r){$o=[string]$r.Operation;if($o -eq 'OPTIMIZE' -or $o -eq 'GAMING' -or $o -eq 'TOOLS'){return $o};if($r.Kind -eq 'Registry'){if(GameReg ([string]$r.Path) ([string]$r.Name)){return 'GAMING'};return 'OPTIMIZE'};if($r.Kind -eq 'Service' -or $r.Kind -eq 'Task'){return 'OPTIMIZE'};return 'LEGACY'}
::TBOK-UNDO-BUILDER-PS::$OPS=@('GAMING','TOOLS','OPTIMIZE','LEGACY')
::TBOK-UNDO-BUILDER-PS::$OPNAME=@{GAMING='Gaming';TOOLS='Tools menu';OPTIMIZE='Optimize';LEGACY='earlier TBOK version'}
::TBOK-UNDO-BUILDER-PS::$svcMap=@{Auto='auto';Manual='demand';Disabled='disabled';Boot='boot';System='system'}
::TBOK-UNDO-BUILDER-PS::$svcType=@{auto='AUTO_START';demand='DEMAND_START';disabled='DISABLED';boot='BOOT_START';system='SYSTEM_START'}
::TBOK-UNDO-BUILDER-PS::$svc=@($records|Where-Object Kind -eq 'Service')
::TBOK-UNDO-BUILDER-PS::$tasks=@($records|Where-Object{$_.Kind -eq 'Task' -and $_.Existed})
::TBOK-UNDO-BUILDER-PS::$opCount=@{};foreach($o in $OPS){$opCount[$o]=0}
::TBOK-UNDO-BUILDER-PS::foreach($r in $reg){$opCount[(OpOf $r)]++};foreach($r in $svc){$opCount[(OpOf $r)]++};foreach($r in $tasks){$opCount[(OpOf $r)]++}
::TBOK-UNDO-BUILDER-PS::A '@echo off'; A 'setlocal EnableExtensions DisableDelayedExpansion'; A 'set "UNDO_FAILED=0"'; A 'set "REGEXE=%SystemRoot%\System32\reg.exe"'; A 'set "UNDO_ROOT=%ProgramData%\TBOK\Undo\Original"'; A 'call :ValidatePackage'; A 'if errorlevel 1 exit /b 2'
::TBOK-UNDO-BUILDER-PS::A 'set "UNDO_SCOPE=%~1"'
::TBOK-UNDO-BUILDER-PS::A 'if not defined UNDO_SCOPE set "UNDO_SCOPE=ALL"'
::TBOK-UNDO-BUILDER-PS::foreach($o in $OPS){A ('set "UNDO_RUN_'+$o+'=0"')}
::TBOK-UNDO-BUILDER-PS::A 'if /I "%UNDO_SCOPE%"=="ALL" (set "UNDO_RUN_GAMING=1"&set "UNDO_RUN_TOOLS=1"&set "UNDO_RUN_OPTIMIZE=1"&set "UNDO_RUN_LEGACY=1")'
::TBOK-UNDO-BUILDER-PS::A 'if /I "%UNDO_SCOPE%"=="OPTIMIZE" (set "UNDO_RUN_TOOLS=1"&set "UNDO_RUN_OPTIMIZE=1")'
::TBOK-UNDO-BUILDER-PS::A 'if /I "%UNDO_SCOPE%"=="GAMING" set "UNDO_RUN_GAMING=1"'
::TBOK-UNDO-BUILDER-PS::A 'echo Undo scope: %UNDO_SCOPE%'
::TBOK-UNDO-BUILDER-PS::if($opCount['LEGACY'] -gt 0){A ('if /I not "%UNDO_SCOPE%"=="ALL" call :UndoSay "NOTICE: '+$opCount['LEGACY']+' captured settings belong to no single operation. Run Undo All to restore them."')}
::TBOK-UNDO-BUILDER-PS::foreach($o in $OPS){A ('call :UndoOperation_'+$o)}
::TBOK-UNDO-BUILDER-PS::A 'if "%UNDO_FAILED%"=="1" (echo TBOK UNDO RESULT: COMPLETED WITH FAILURES&exit /b 1)';A 'echo TBOK UNDO RESULT: SUCCESS';A 'exit /b 0'
::TBOK-UNDO-BUILDER-PS::A ':ValidatePackage';A ('if /I not "%COMPUTERNAME%"=="'+$env:COMPUTERNAME+'" exit /b 3');A 'exit /b 0'
::TBOK-UNDO-BUILDER-PS::$BCD='"%SystemRoot%\System32\bcdedit.exe"';$PC='"%SystemRoot%\System32\powercfg.exe"'
::TBOK-UNDO-BUILDER-PS::$gi=0;$si=0
::TBOK-UNDO-BUILDER-PS::foreach($o in $OPS){
::TBOK-UNDO-BUILDER-PS:: A (':UndoOperation_'+$o)
::TBOK-UNDO-BUILDER-PS:: A ('if not "%UNDO_RUN_'+$o+'%"=="1" exit /b 0')
::TBOK-UNDO-BUILDER-PS:: if($opCount[$o] -gt 0 -or $o -eq 'OPTIMIZE' -or $o -eq 'GAMING'){A ('call :UndoSay "Undoing '+$OPNAME[$o]+' changes..."')}
::TBOK-UNDO-BUILDER-PS:: # System registry
::TBOK-UNDO-BUILDER-PS:: $sys=@($system|Where-Object{(OpOf $_) -eq $o});[array]::Reverse($sys)
::TBOK-UNDO-BUILDER-PS:: if($sys.Count){
::TBOK-UNDO-BUILDER-PS::  A ('call :UndoSay "  Restoring '+$sys.Count+' system registry settings..."')
::TBOK-UNDO-BUILDER-PS::  foreach($r in $sys){$p=Esc ([string]$r.Path);if($null-eq$p){Fail 'registry path cannot be represented safely';continue};EmitRestore $r $p}
::TBOK-UNDO-BUILDER-PS::  A 'call :UndoSay "  Verifying restored system registry settings..."'
::TBOK-UNDO-BUILDER-PS::  foreach($r in $sys){$p=Esc ([string]$r.Path);if($null-ne$p){EmitVerify $r $p}}
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: # User profiles
::TBOK-UNDO-BUILDER-PS:: foreach($g in $groups.Values){
::TBOK-UNDO-BUILDER-PS::  $items=@($g.Items|Where-Object{(OpOf $_.R) -eq $o});if(-not $items.Count){continue}
::TBOK-UNDO-BUILDER-PS::  $gi++;$mount='HKU\TBOKUndoHive_'+$gi;$skip='UndoHiveSkip_'+$gi;$ready='UndoHiveReady_'+$gi
::TBOK-UNDO-BUILDER-PS::  $gname=if([string]$g.Name -match 'TBOKDefaultProfile'){'Default profile'}else{'profile '+(Safe $g.Name)};A ('call :UndoSay "  Restoring '+$items.Count+' settings in '+$gname+'..."');A 'set "UNDO_HIVE="';A 'set "UNDO_HIVE_LOADED=0"'
::TBOK-UNDO-BUILDER-PS::  if($g.Sid){A ($REGCMD+' query "HKU\'+$g.Sid+'" >nul 2>&1');A ('if not errorlevel 1 (set "UNDO_HIVE=HKU\'+$g.Sid+'"&goto :'+$ready+')')}
::TBOK-UNDO-BUILDER-PS::  $hf=Esc ([string]$g.HiveFile)
::TBOK-UNDO-BUILDER-PS::  if($hf){A ($REGCMD+' unload "'+$mount+'" >nul 2>&1');A ($REGCMD+' load "'+$mount+'" "'+$hf+'" >nul 2>&1');A ('if errorlevel 1 (echo UNDO ERROR: profile hive could not be loaded: '+(Safe $hf)+'&'+$FAIL+'&goto :'+$skip+')');A ('set "UNDO_HIVE='+$mount+'"');A 'set "UNDO_HIVE_LOADED=1"'}
::TBOK-UNDO-BUILDER-PS::  else{A ('echo UNDO ERROR: profile hive is not loaded and its NTUSER.DAT location is unknown: '+(Safe $g.Name));A $FAIL;A ('goto :'+$skip)}
::TBOK-UNDO-BUILDER-PS::  A (':'+$ready)
::TBOK-UNDO-BUILDER-PS::  [array]::Reverse($items)
::TBOK-UNDO-BUILDER-PS::  foreach($i in $items){$t=Esc ([string]$i.Tail);if($null-eq$t){Fail 'registry path cannot be represented safely';continue};EmitRestore $i.R ('%UNDO_HIVE%'+$t)}
::TBOK-UNDO-BUILDER-PS::  foreach($i in $items){$t=Esc ([string]$i.Tail);if($null-ne$t){EmitVerify $i.R ('%UNDO_HIVE%'+$t)}}
::TBOK-UNDO-BUILDER-PS::  A ('if "%UNDO_HIVE_LOADED%"=="1" '+$REGCMD+' unload "'+$mount+'" >nul 2>&1 || '+$FAIL)
::TBOK-UNDO-BUILDER-PS::  A (':'+$skip)
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: # Service startup settings
::TBOK-UNDO-BUILDER-PS:: $s2=@($svc|Where-Object{(OpOf $_) -eq $o})
::TBOK-UNDO-BUILDER-PS:: if($s2.Count){
::TBOK-UNDO-BUILDER-PS::  A ('call :UndoSay "  Restoring startup settings for '+$s2.Count+' services..."')
::TBOK-UNDO-BUILDER-PS::  foreach($r in $s2){$name=Esc ([string]$r.Name);$m=$svcMap[[string]$r.StartMode];if($null-eq$name -or -not$m){Fail ('service startup mode cannot be restored: '+$name);continue}
::TBOK-UNDO-BUILDER-PS::   A ($SC+' query "'+$name+'" >nul 2>&1');A ('if not errorlevel 1 ('+$SC+' qc "'+$name+'" 2>nul | '+$FS+' /I /C:"START_TYPE" | '+$FS+' /I /C:"'+$svcType[$m]+'" >nul || '+$SC+' config "'+$name+'" start= '+$m+' >nul 2>&1 || '+$FAIL+')')
::TBOK-UNDO-BUILDER-PS::   $sk='HKLM\SYSTEM\CurrentControlSet\Services\'+$name
::TBOK-UNDO-BUILDER-PS::   if($r.DelayedAutoStartExisted){$dv=[uint32]$r.DelayedAutoStart;A ($REGCMD+' query "'+$sk+'" /v DelayedAutoStart /reg:64 2>nul | '+$FS+' /I /E /L /C:"REG_DWORD    0x'+$dv.ToString('x')+'" >nul');A ('if errorlevel 1 ('+$REGCMD+' add "'+$sk+'" /v DelayedAutoStart /t REG_DWORD /d '+$dv+' /f /reg:64 >nul 2>&1 || '+$FAIL+')')}
::TBOK-UNDO-BUILDER-PS::   else{A ($REGCMD+' query "'+$sk+'" /v DelayedAutoStart /reg:64 >nul 2>&1');A ('if not errorlevel 1 ('+$REGCMD+' delete "'+$sk+'" /v DelayedAutoStart /f /reg:64 >nul 2>&1 || '+$FAIL+')')}}
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: # Scheduled tasks
::TBOK-UNDO-BUILDER-PS:: $t2=@($tasks|Where-Object{(OpOf $_) -eq $o})
::TBOK-UNDO-BUILDER-PS:: if($t2.Count){
::TBOK-UNDO-BUILDER-PS::  A ('call :UndoSay "  Restoring '+$t2.Count+' scheduled tasks..."')
::TBOK-UNDO-BUILDER-PS::  foreach($r in $t2){$tn=Esc ([string]$r.TaskPath+[string]$r.TaskName);if($null-eq$tn){Fail 'scheduled task name cannot be represented safely';continue};$sw=if($r.Enabled){'/ENABLE'}else{'/DISABLE'}
::TBOK-UNDO-BUILDER-PS::   A ('"%SystemRoot%\System32\schtasks.exe" /Query /TN "'+$tn+'" >nul 2>&1');A ('if not errorlevel 1 ("%SystemRoot%\System32\schtasks.exe" /Change /TN "'+$tn+'" '+$sw+' >nul 2>&1 || '+$FAIL+')')}
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: # Boot and power settings: Optimize owns the F8 boot menu; Gaming owns the boot timer and power plan.
::TBOK-UNDO-BUILDER-PS:: $bcdNames=if($o -eq 'OPTIMIZE'){@('bootmenupolicy')}elseif($o -eq 'GAMING'){@('useplatformclock')}else{@()}
::TBOK-UNDO-BUILDER-PS:: if($bcdNames.Count){A 'call :UndoSay "  Restoring boot settings..."'}
::TBOK-UNDO-BUILDER-PS:: foreach($n in $bcdNames){$v=$ext.BCD[$n];if($v -and $v.Existed){$bv=Esc ([string]$v.Value);A ($BCD+' /set "{default}" '+$n+' "'+$bv+'" >nul 2>&1')}else{A ($BCD+' /deletevalue "{default}" '+$n+' >nul 2>&1')}}
::TBOK-UNDO-BUILDER-PS:: if($o -eq 'GAMING' -and $ext.ActivePowerScheme){
::TBOK-UNDO-BUILDER-PS::  A 'call :UndoSay "  Restoring the power plan and power settings..."'
::TBOK-UNDO-BUILDER-PS::  A ($PC+' /setactive "'+$ext.ActivePowerScheme+'" >nul 2>&1')
::TBOK-UNDO-BUILDER-PS::  foreach($q in $ext.PowerSettings){if($null-ne$q.AC){A ($PC+' /setacvalueindex "'+$ext.ActivePowerScheme+'" '+$q.Subgroup+' '+$q.Setting+' '+$q.AC+' >nul 2>&1')};if($null-ne$q.DC){A ($PC+' /setdcvalueindex "'+$ext.ActivePowerScheme+'" '+$q.Subgroup+' '+$q.Setting+' '+$q.DC+' >nul 2>&1')}}
::TBOK-UNDO-BUILDER-PS::  A ($PC+' /setactive "'+$ext.ActivePowerScheme+'" >nul 2>&1')
::TBOK-UNDO-BUILDER-PS::  foreach($cs in @($ext.TBOKCreatedPowerSchemes)){if($cs -and $cs -ne $ext.ActivePowerScheme){A ($PC+' /query "'+$cs+'" >nul 2>&1');A ('if not errorlevel 1 '+$PC+' /delete "'+$cs+'" >nul 2>&1')}}
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: # Start services that were running originally; services are never stopped.
::TBOK-UNDO-BUILDER-PS:: if($s2.Count){
::TBOK-UNDO-BUILDER-PS::  A 'call :UndoSay "  Starting services that were originally running..."'
::TBOK-UNDO-BUILDER-PS::  foreach($r in $s2){$name=Esc ([string]$r.Name);if($null-eq$name){continue};if($r.State-eq'Running'){A ('"%SystemRoot%\System32\net.exe" start "'+$name+'" >nul 2>&1')}}
::TBOK-UNDO-BUILDER-PS::  A 'call :UndoSay "  Verifying restored service startup settings..."'
::TBOK-UNDO-BUILDER-PS::  foreach($r in $s2){$name=Esc ([string]$r.Name);$m=$svcMap[[string]$r.StartMode];if($null-eq$name -or -not$m){continue};$si++
::TBOK-UNDO-BUILDER-PS::   A ($SC+' query "'+$name+'" >nul 2>&1');A ('if errorlevel 1 goto :VerifySvcSkip_'+$si)
::TBOK-UNDO-BUILDER-PS::   A ($SC+' qc "'+$name+'" 2>nul | '+$FS+' /I /C:"START_TYPE" | '+$FS+' /I /C:"'+$svcType[$m]+'" >nul');A ('if errorlevel 1 (echo VERIFY FAILED: service startup mode not restored '+(Safe $name)+'&'+$FAIL+')')
::TBOK-UNDO-BUILDER-PS::   A (':VerifySvcSkip_'+$si)}
::TBOK-UNDO-BUILDER-PS:: }
::TBOK-UNDO-BUILDER-PS:: A 'exit /b 0'
::TBOK-UNDO-BUILDER-PS::}
::TBOK-UNDO-BUILDER-PS::$undoHelpers=@'
::TBOK-UNDO-BUILDER-PS:::UndoSay
::TBOK-UNDO-BUILDER-PS::echo(%~1
::TBOK-UNDO-BUILDER-PS::if defined TBOK_UNDO_CONSOLE >con echo(      %~1
::TBOK-UNDO-BUILDER-PS::exit /b 0
::TBOK-UNDO-BUILDER-PS:::UndoKeyLeft
::TBOK-UNDO-BUILDER-PS::REM Fix8: a key TBOK created could not be deleted. The values TBOK wrote inside it are
::TBOK-UNDO-BUILDER-PS::REM restored and verified individually, so the leftover key is reported, not failed.
::TBOK-UNDO-BUILDER-PS::echo NOTICE: Registry key created by TBOK was left in place because Windows blocked deleting it. Its TBOK values were removed: "%~1"
::TBOK-UNDO-BUILDER-PS::if defined TBOK_UNDO_CONSOLE >con echo(      NOTICE: A registry key Windows protects was left in place. Its TBOK settings were removed.
::TBOK-UNDO-BUILDER-PS::exit /b 0
::TBOK-UNDO-BUILDER-PS::'@
::TBOK-UNDO-BUILDER-PS::foreach($hl in ($undoHelpers -split "`r?`n")){A $hl}
::TBOK-UNDO-BUILDER-PS::[IO.File]::WriteAllLines($env:TBOK_UNDO_CMD,$lines,[Text.UTF8Encoding]::new($false))
::TBOK-UNDO-BUILDER-PS::$meta=@('FormatVersion=1',('ComputerName='+$env:COMPUTERNAME),('MachineGuid='+$machineGuid),('Created='+(Get-Date).ToString('o')),('TBOKVersion='+$env:VERSION),'Status=COMMITTED',('UnsupportedRecords='+$script:unsupported),('UndoScopes=OPTIMIZE,GAMING,ALL'),('OperationRecords=OPTIMIZE:'+$opCount['OPTIMIZE']+';GAMING:'+$opCount['GAMING']+';TOOLS:'+$opCount['TOOLS']+';EARLIER:'+$opCount['LEGACY']))
::TBOK-UNDO-BUILDER-PS::[IO.File]::WriteAllLines($env:TBOK_UNDO_META,$meta,[Text.UTF8Encoding]::new($false))
::TBOK-UNDO-BUILDER-PS::(Get-FileHash -Algorithm SHA256 -LiteralPath $env:TBOK_UNDO_CMD).Hash|Set-Content -LiteralPath $env:TBOK_UNDO_HASH -Encoding ASCII
::TBOK-UNDO-BUILDER-PS::if((Get-Item $env:TBOK_UNDO_CMD).Length-lt512){throw 'Generated Undo script too small'}
::TBOK-UNDO-BUILDER-PS-END::

::TBOK-REMOTELIST-PS::[CmdletBinding()]
::TBOK-REMOTELIST-PS::param(
::TBOK-REMOTELIST-PS:: [Parameter(Mandatory=$true)][string]$ListPath,
::TBOK-REMOTELIST-PS:: [Parameter(Mandatory=$true)][string]$BatchPath,
::TBOK-REMOTELIST-PS:: [Parameter(Mandatory=$true)][string]$BaseOutputPath,
::TBOK-REMOTELIST-PS:: [Parameter(Mandatory=$true)][string]$ArgumentText,
::TBOK-REMOTELIST-PS:: [Parameter(Mandatory=$true)][string]$ControllerText,
::TBOK-REMOTELIST-PS:: [int]$Throttle=8,
::TBOK-REMOTELIST-PS:: [int]$TargetTimeoutMinutes=240,
::TBOK-REMOTELIST-PS:: [int]$ControllerTimeoutMinutes=255,
::TBOK-REMOTELIST-PS:: [int]$TotalTimeoutMinutes=0
::TBOK-REMOTELIST-PS::)
::TBOK-REMOTELIST-PS::$ErrorActionPreference='Stop'
::TBOK-REMOTELIST-PS::$ProgressPreference='SilentlyContinue'
::TBOK-REMOTELIST-PS::$utf8=New-Object Text.UTF8Encoding($false)
::TBOK-REMOTELIST-PS::$Throttle=[Math]::Max(1,[Math]::Min(16,$Throttle))
::TBOK-REMOTELIST-PS::$TargetTimeoutMinutes=[Math]::Max(5,[Math]::Min(1440,$TargetTimeoutMinutes))
::TBOK-REMOTELIST-PS::$ControllerTimeoutMinutes=[Math]::Max($TargetTimeoutMinutes+5,[Math]::Min(1500,$ControllerTimeoutMinutes))
::TBOK-REMOTELIST-PS::$TotalTimeoutMinutes=[Math]::Max(0,[Math]::Min(10080,$TotalTimeoutMinutes))
::TBOK-REMOTELIST-PS::$runId=(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8)
::TBOK-REMOTELIST-PS::$runRoot=Join-Path $BaseOutputPath ('TBOK-RemoteRuns\'+$runId)
::TBOK-REMOTELIST-PS::$manifestPath=Join-Path $runRoot 'manifest.json'
::TBOK-REMOTELIST-PS::$summaryPath=Join-Path $runRoot 'summary.txt'
::TBOK-REMOTELIST-PS::function Save-Json([object]$Value,[string]$Path){$tmp=$Path+'.pending';[IO.File]::WriteAllText($tmp,($Value|ConvertTo-Json -Depth 8),$utf8);Move-Item -LiteralPath $tmp -Destination $Path -Force}
::TBOK-REMOTELIST-PS::function Save-Manifest([string]$Status){$m=[ordered]@{SchemaVersion=1;RunId=$runId;Status=$Status;StartedUtc=$script:runStarted.ToString('o');UpdatedUtc=[DateTime]::UtcNow.ToString('o');ExpectedHostCount=$script:hosts.Count;ResultCount=$script:results.Count;QueuedCount=$script:queue.Count;ActiveCount=$script:active.Count;RunDirectory=$runRoot};Save-Json $m $manifestPath}
::TBOK-REMOTELIST-PS::function New-Result([object]$Host,[int]$ExitCode,[string]$Stage,[string]$Message,[bool]$TimedOut=$false){[pscustomobject][ordered]@{SchemaVersion=1;RunId=$runId;Ordinal=$Host.Ordinal;ComputerName=$Host.ComputerName;ExitCode=$ExitCode;TargetExitCode=$null;FailureStage=$Stage;Message=$Message;TimedOut=$TimedOut;InfrastructureFailure=($ExitCode-eq10);LogRetrievalFailed=$false;CleanupFailed=$false;RestartFailed=$false;LocalLogPath=$null;LocalConsolePath=$null;StartedUtc=$null;CompletedUtc=[DateTime]::UtcNow.ToString('o');DurationSeconds=0;ResultPath=$Host.ResultPath}}
::TBOK-REMOTELIST-PS::function Complete-Worker([object]$Item,[bool]$TimedOut){
::TBOK-REMOTELIST-PS:: $result=$null;$messages=New-Object Collections.Generic.List[string]
::TBOK-REMOTELIST-PS:: if($TimedOut){try{$Item.PowerShell.Stop()}catch{};$result=New-Result $Item.Host 11 'TimeoutControllerStopped' ('Controller supervision exceeded '+$ControllerTimeoutMinutes+' minutes. The remote operation state is indeterminate and may still be running.') $true}
::TBOK-REMOTELIST-PS:: else{
::TBOK-REMOTELIST-PS::  try{$items=@($Item.PowerShell.EndInvoke($Item.Handle));$terminal=@($items|Where-Object{$null-ne$_ -and $_.PSObject.Properties['RecordType'] -and $_.RecordType-eq'TBOKRemoteResult'});foreach($x in $items){if($terminal-notcontains$x){$messages.Add([string]$x)}};if($terminal.Count-ne1){throw('Expected exactly one TBOKRemoteResult; received '+$terminal.Count+'.')};$r=$terminal[0];$result=[pscustomobject][ordered]@{SchemaVersion=1;RunId=$runId;Ordinal=$Item.Host.Ordinal;ComputerName=$Item.Host.ComputerName;ExitCode=[int]$r.ExitCode;TargetExitCode=$r.TargetExitCode;FailureStage=[string]$r.FailureStage;Message=[string]$r.Message;TimedOut=$false;ExceptionType=[string]$r.ExceptionType;FullyQualifiedErrorId=[string]$r.FullyQualifiedErrorId;RemoteFreeBytes=$r.RemoteFreeBytes;RemoteRequiredBytes=$r.RemoteRequiredBytes;BootstrapRecoveredBytes=$r.BootstrapRecoveredBytes;InfrastructureFailure=[bool]$r.InfrastructureFailure;LogRetrievalFailed=[bool]$r.LogRetrievalFailed;CleanupFailed=[bool]$r.CleanupFailed;RestartFailed=[bool]$r.RestartFailed;LocalLogPath=[string]$r.LocalLogPath;LocalConsolePath=[string]$r.LocalConsolePath;StartedUtc=$Item.StartedUtc.ToString('o');CompletedUtc=[DateTime]::UtcNow.ToString('o');DurationSeconds=[Math]::Round(([DateTime]::UtcNow-$Item.StartedUtc).TotalSeconds,1);ResultPath=$Item.Host.ResultPath}}
::TBOK-REMOTELIST-PS::  catch{$result=New-Result $Item.Host 10 'EndInvoke' $_.Exception.Message;$result.StartedUtc=$Item.StartedUtc.ToString('o');$result.DurationSeconds=[Math]::Round(([DateTime]::UtcNow-$Item.StartedUtc).TotalSeconds,1)}
::TBOK-REMOTELIST-PS:: }
::TBOK-REMOTELIST-PS:: try{$Item.PowerShell.Dispose()}catch{}
::TBOK-REMOTELIST-PS:: if($messages.Count){[IO.File]::WriteAllLines((Join-Path $Item.Host.OutputPath 'controller-output.log'),$messages,$utf8)}
::TBOK-REMOTELIST-PS:: Save-Json $result $Item.Host.ResultPath
::TBOK-REMOTELIST-PS:: $script:results.Add($result)
::TBOK-REMOTELIST-PS:: $status=if($result.ExitCode-eq0){'SUCCESS'}else{'FAILED'}
::TBOK-REMOTELIST-PS:: Write-Host ('[Complete {0}/{1}] {2} - {3} - {4} - Exit {5}'-f $script:results.Count,$script:hosts.Count,$result.ComputerName,$status,$result.FailureStage,$result.ExitCode)
::TBOK-REMOTELIST-PS::}
::TBOK-REMOTELIST-PS::$script:runStarted=[DateTime]::UtcNow
::TBOK-REMOTELIST-PS::if(-not(Test-Path -LiteralPath $ListPath -PathType Leaf)){throw('Computer-list file was not found: '+$ListPath)}
::TBOK-REMOTELIST-PS::if(-not(Test-Path -LiteralPath $BatchPath -PathType Leaf)){throw('Batch source was not found: '+$BatchPath)}
::TBOK-REMOTELIST-PS::if(-not(Test-Path -LiteralPath $BaseOutputPath -PathType Container)){throw('Output directory does not exist: '+$BaseOutputPath)}
::TBOK-REMOTELIST-PS::$probe=Join-Path $BaseOutputPath ('.tbok-write-test-'+[guid]::NewGuid().ToString('N')+'.tmp');try{[IO.File]::WriteAllText($probe,'TBOK',$utf8);Remove-Item -LiteralPath $probe -Force}catch{throw('Output directory is not writable: '+$_.Exception.Message)}
::TBOK-REMOTELIST-PS::$raw=@(Get-Content -LiteralPath $ListPath -ErrorAction Stop);$seen=@{};$valid=New-Object Collections.Generic.List[object];$invalid=New-Object Collections.Generic.List[string];$duplicates=New-Object Collections.Generic.List[string];$ordinal=0
::TBOK-REMOTELIST-PS::foreach($entry in $raw){$name=([string]$entry).Trim().TrimStart([char]0xFEFF);if(-not$name-or$name.StartsWith('#')){continue};if($name-notmatch'^(?=.{1,253}$)(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)(?:\.(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?))*$' -and $name-notmatch'^(?:\d{1,3}\.){3}\d{1,3}$'){$invalid.Add($name);continue};$key=$name.ToUpperInvariant();if($seen.ContainsKey($key)){$duplicates.Add($name);continue};$seen[$key]=$true;$ordinal++;$safe=($name-replace'[^A-Za-z0-9._-]','_');$hash=[BitConverter]::ToString((New-Object Security.Cryptography.SHA256Managed).ComputeHash([Text.Encoding]::UTF8.GetBytes($key))).Replace('-','').Substring(0,8);$valid.Add([pscustomobject]@{Ordinal=$ordinal;ComputerName=$name;SafeName=('{0:D4}-{1}-{2}'-f$ordinal,$safe,$hash)})}
::TBOK-REMOTELIST-PS::if($valid.Count-eq0){Write-Error 'The computer list contains no valid unique targets.';exit 2}
::TBOK-REMOTELIST-PS::$required=[Math]::Max(100MB,[int64]$valid.Count*10MB);$root=[IO.Path]::GetPathRoot((Resolve-Path -LiteralPath $BaseOutputPath).Path);$free=(New-Object IO.DriveInfo($root)).AvailableFreeSpace;if($free-lt$required){Write-Error ('Insufficient free space in output destination. Required reserve: {0:N0} MB; available: {1:N0} MB.'-f($required/1MB),($free/1MB));exit 3}
::TBOK-REMOTELIST-PS::New-Item -ItemType Directory -Path $runRoot -Force|Out-Null
::TBOK-REMOTELIST-PS::$script:hosts=New-Object Collections.Generic.List[object]
::TBOK-REMOTELIST-PS::foreach($h in $valid){$hostDir=Join-Path $runRoot $h.SafeName;New-Item -ItemType Directory -Path $hostDir -Force|Out-Null;$h|Add-Member OutputPath $hostDir;$h|Add-Member ResultPath (Join-Path $hostDir 'result.json');$script:hosts.Add($h)}
::TBOK-REMOTELIST-PS::[IO.File]::WriteAllLines((Join-Path $runRoot 'invalid-entries.txt'),$invalid,$utf8);[IO.File]::WriteAllLines((Join-Path $runRoot 'duplicate-entries.txt'),$duplicates,$utf8)
::TBOK-REMOTELIST-PS::$script:queue=New-Object Collections.Queue;foreach($h in $script:hosts){$script:queue.Enqueue($h)};$script:active=New-Object Collections.ArrayList;$script:results=New-Object Collections.Generic.List[object]
::TBOK-REMOTELIST-PS::$pool=[RunspaceFactory]::CreateRunspacePool(1,$Throttle);$pool.Open();$worker={param($ControllerText,$ComputerName,$BatchPath,$OutputPath,$ArgumentText);$controller=[scriptblock]::Create($ControllerText);@(& $controller -ComputerName $ComputerName -BatchPath $BatchPath -LocalOutputPath $OutputPath -ArgumentText $ArgumentText *>&1)}
::TBOK-REMOTELIST-PS::Save-Manifest 'Running';Write-Host ('Remote-list run: '+$runId);Write-Host ('Targets: '+$hosts.Count+'; throttle: '+$Throttle+'; controller timeout: '+$ControllerTimeoutMinutes+' minutes');Write-Host ('Run directory: '+$runRoot)
::TBOK-REMOTELIST-PS::try{
::TBOK-REMOTELIST-PS:: while($queue.Count-or$active.Count){
::TBOK-REMOTELIST-PS::  if($TotalTimeoutMinutes-gt0-and([DateTime]::UtcNow-$runStarted).TotalMinutes-ge$TotalTimeoutMinutes){while($queue.Count){$h=$queue.Dequeue();$r=New-Result $h 11 'TotalListTimeout' 'The total remote-list duration limit expired before this target started.' $true;Save-Json $r $h.ResultPath;$results.Add($r)};foreach($a in @($active)){Complete-Worker $a $true;[void]$active.Remove($a)};break}
::TBOK-REMOTELIST-PS::  while($queue.Count-and$active.Count-lt$Throttle){$h=$queue.Dequeue();$ps=[PowerShell]::Create();$ps.RunspacePool=$pool;[void]$ps.AddScript($worker).AddArgument($ControllerText).AddArgument($h.ComputerName).AddArgument($BatchPath).AddArgument($h.OutputPath).AddArgument($ArgumentText);$started=[DateTime]::UtcNow;$handle=$ps.BeginInvoke();$item=[pscustomobject]@{Host=$h;PowerShell=$ps;Handle=$handle;StartedUtc=$started};[void]$active.Add($item);Write-Host ('[Started {0}/{1}] {2}'-f$h.Ordinal,$hosts.Count,$h.ComputerName)}
::TBOK-REMOTELIST-PS::  foreach($a in @($active)){if($a.Handle.IsCompleted){Complete-Worker $a $false;[void]$active.Remove($a)}elseif(([DateTime]::UtcNow-$a.StartedUtc).TotalMinutes-ge$ControllerTimeoutMinutes){Complete-Worker $a $true;[void]$active.Remove($a)}}
::TBOK-REMOTELIST-PS::  Save-Manifest 'Running';if($active.Count){Start-Sleep -Milliseconds 250}
::TBOK-REMOTELIST-PS:: }
::TBOK-REMOTELIST-PS::}
::TBOK-REMOTELIST-PS::catch{foreach($a in @($active)){try{$a.PowerShell.Stop()}catch{};try{$a.PowerShell.Dispose()}catch{}};Save-Manifest 'OrchestrationFailed';Write-Error $_.Exception.Message;exit 13}
::TBOK-REMOTELIST-PS::finally{try{$pool.Close()}catch{};try{$pool.Dispose()}catch{}}
::TBOK-REMOTELIST-PS::$ordered=@($results|Sort-Object Ordinal);$lines=New-Object Collections.Generic.List[string];$lines.Add('================================================================');$lines.Add(' TBOK REMOTE-LIST SUMMARY');$lines.Add('================================================================');$lines.Add('Run ID              : '+$runId);$lines.Add('Run directory       : '+$runRoot);$lines.Add('Requested entries   : '+($raw|Where-Object{([string]$_).Trim()-and-not([string]$_).Trim().StartsWith('#')}).Count);$lines.Add('Valid unique targets: '+$hosts.Count);$lines.Add('Duplicate entries   : '+$duplicates.Count);$lines.Add('Invalid entries     : '+$invalid.Count)
::TBOK-REMOTELIST-PS::foreach($r in $ordered){$lines.Add(('[{0:D4}] {1} | Exit={2} | Stage={3} | Duration={4}s'-f$r.Ordinal,$r.ComputerName,$r.ExitCode,$r.FailureStage,$r.DurationSeconds));if($r.Message){$lines.Add('  Detail : '+(($r.Message-replace'[\r\n]+',' ').Trim()))};if($r.LocalLogPath){$lines.Add('  Log    : '+$r.LocalLogPath)};if($r.LocalConsolePath){$lines.Add('  Console: '+$r.LocalConsolePath)}}
::TBOK-REMOTELIST-PS::$lines.Add('================================================================');[IO.File]::WriteAllLines($summaryPath,$lines,$utf8);$lines|ForEach-Object{Write-Host $_}
::TBOK-REMOTELIST-PS::Save-Manifest 'Complete'
::TBOK-REMOTELIST-PS::if($ordered.Count-ne$hosts.Count){exit 14};if($invalid.Count){exit 2};if(@($ordered|Where-Object{$_.ExitCode-eq14}).Count){exit 14};if(@($ordered|Where-Object{$_.ExitCode-eq13}).Count){exit 13};if(@($ordered|Where-Object{$_.ExitCode-eq12}).Count){exit 12};if(@($ordered|Where-Object{$_.ExitCode-eq11}).Count){exit 11};if(@($ordered|Where-Object{$_.ExitCode-eq10}).Count){exit 10};if(@($ordered|Where-Object{$_.ExitCode-eq3}).Count){exit 3};if(@($ordered|Where-Object{$_.ExitCode-ne0}).Count){exit 1};exit 0

::TBOK-REMOTE-PS::[CmdletBinding()]
::TBOK-REMOTE-PS::param(
::TBOK-REMOTE-PS::    [Parameter(Mandatory = $true)]
::TBOK-REMOTE-PS::    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9._-]*$')]
::TBOK-REMOTE-PS::    [string]$ComputerName,
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    [Parameter(Mandatory = $true)]
::TBOK-REMOTE-PS::    [ValidateScript({ Test-Path -LiteralPath $_ -PathType Leaf })]
::TBOK-REMOTE-PS::    [string]$BatchPath,
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    [Parameter(Mandatory = $true)]
::TBOK-REMOTE-PS::    [string]$LocalOutputPath,
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    [Parameter(Mandatory = $true)]
::TBOK-REMOTE-PS::    [string]$ArgumentText
::TBOK-REMOTE-PS::)
::TBOK-REMOTE-PS::    Write-Host ('ArgumentText = [' + $ArgumentText + ']')
::TBOK-REMOTE-PS::    Write-Host ('LocalOutputPath = [' + $LocalOutputPath + ']')
::TBOK-REMOTE-PS::$ErrorActionPreference = 'Stop'
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::$remoteDirectory = Join-Path $env:ProgramData ('TBOK-' + [guid]::NewGuid().ToString('N'))
::TBOK-REMOTE-PS::$remoteBatchName = Split-Path -Leaf $BatchPath
::TBOK-REMOTE-PS::$remoteBatchPath = Join-Path $remoteDirectory $remoteBatchName
::TBOK-REMOTE-PS::$session = $null
::TBOK-REMOTE-PS::$targetExitCode = $null
::TBOK-REMOTE-PS::$controllerExitCode = 0
::TBOK-REMOTE-PS::$logRetrievalFailed = $false
::TBOK-REMOTE-PS::$cleanupFailed = $false
::TBOK-REMOTE-PS::$restartFailed = $false
::TBOK-REMOTE-PS::$infrastructureFailure = $false
::TBOK-REMOTE-PS::$targetStarted = $false
::TBOK-REMOTE-PS::$failureStage = 'Initialize'
::TBOK-REMOTE-PS::$localLogFile = $null
::TBOK-REMOTE-PS::$localConsoleFile = $null
::TBOK-REMOTE-PS::$message = 'Remote controller initialized.'
::TBOK-REMOTE-PS::$exceptionType = $null
::TBOK-REMOTE-PS::$fullyQualifiedErrorId = $null
::TBOK-REMOTE-PS::$remoteFreeBytes = $null
::TBOK-REMOTE-PS::$remoteRequiredBytes = 100MB
::TBOK-REMOTE-PS::$bootstrapRecoveredBytes = 0
::TBOK-REMOTE-PS::if (-not (Test-Path -LiteralPath $LocalOutputPath -PathType Container)) { throw ('Local output directory does not exist: ' + $LocalOutputPath) }
::TBOK-REMOTE-PS::$outputProbe=Join-Path $LocalOutputPath ('.tbok-write-test-'+[guid]::NewGuid().ToString('N')+'.tmp')
::TBOK-REMOTE-PS::try { [IO.File]::WriteAllText($outputProbe,'TBOK',[Text.Encoding]::ASCII); Remove-Item -LiteralPath $outputProbe -Force } catch { throw ('Local output directory is not writable: ' + $_.Exception.Message) }
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::$arguments = @(
::TBOK-REMOTE-PS::    $ArgumentText -split '\s+' |
::TBOK-REMOTE-PS::        Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
::TBOK-REMOTE-PS::)
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::$allowedArguments = @(
::TBOK-REMOTE-PS::    '/AUDIT'
::TBOK-REMOTE-PS::    '/OPTIMIZE'
::TBOK-REMOTE-PS::    '/ALLOWFORCECLOSE'
::TBOK-REMOTE-PS::    '/RESETEXPLORERVIEWS'
::TBOK-REMOTE-PS::    '/CLEANUP'
::TBOK-REMOTE-PS::    '/GAMING'
::TBOK-REMOTE-PS::    '/WINGET'
::TBOK-REMOTE-PS::    '/UNDO'
::TBOK-REMOTE-PS::    '/NEWLOG'
::TBOK-REMOTE-PS::    '/RESTART'
::TBOK-REMOTE-PS::)
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::foreach ($argument in $arguments) {
::TBOK-REMOTE-PS::    if ($allowedArguments -notcontains $argument.ToUpperInvariant()) {
::TBOK-REMOTE-PS::        throw "Unsupported remote TBOK argument: $argument"
::TBOK-REMOTE-PS::    }
::TBOK-REMOTE-PS::}
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::$normalizedArguments=New-Object Collections.Generic.List[string]
::TBOK-REMOTE-PS::$seenArguments=@{}
::TBOK-REMOTE-PS::foreach($argument in $arguments){$key=$argument.ToUpperInvariant();if(-not$seenArguments.ContainsKey($key)){$seenArguments[$key]=$true;$normalizedArguments.Add($key)}else{Write-Warning ('Duplicate remote argument ignored: '+$argument)}}
::TBOK-REMOTE-PS::$arguments=@($normalizedArguments)
::TBOK-REMOTE-PS::$restartRequested = $arguments -contains '/RESTART'
::TBOK-REMOTE-PS::$remoteArguments = @(
::TBOK-REMOTE-PS::    $arguments |
::TBOK-REMOTE-PS::        Where-Object { $_ -ine '/RESTART' }
::TBOK-REMOTE-PS::)
::TBOK-REMOTE-PS::if (-not ($remoteArguments | Where-Object { $_ -ieq '/NEWLOG' })) { $remoteArguments += '/NEWLOG' }
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::try {
::TBOK-REMOTE-PS::    $failureStage='Connect'
::TBOK-REMOTE-PS::    Write-Host "Connecting to $ComputerName..."
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    $session = New-PSSession -ComputerName $ComputerName -ErrorAction Stop
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    $failureStage='PrepareStaging'
::TBOK-REMOTE-PS::    Write-Host 'Verifying administrative access and preparing secured staging in one remote call...'
::TBOK-REMOTE-PS::    Invoke-Command -Session $session -ScriptBlock {
::TBOK-REMOTE-PS::        param($Directory)
::TBOK-REMOTE-PS::        & "$env:SystemRoot\System32\fltmc.exe" *> $null
::TBOK-REMOTE-PS::        if ($LASTEXITCODE -ne 0) { throw 'The remote PowerShell session does not have administrative rights.' }
::TBOK-REMOTE-PS::        New-Item -Path $Directory -ItemType Directory -Force | Out-Null
::TBOK-REMOTE-PS::        & "$env:SystemRoot\System32\icacls.exe" $Directory /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
::TBOK-REMOTE-PS::        if ($LASTEXITCODE -ne 0) { Remove-Item -LiteralPath $Directory -Recurse -Force -ErrorAction SilentlyContinue; throw 'The remote staging ACL could not be secured.' }
::TBOK-REMOTE-PS::    } -ArgumentList $remoteDirectory
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    $failureStage='PreflightDiskSpace'
::TBOK-REMOTE-PS::    $sourceFile=Get-Item -LiteralPath $BatchPath -ErrorAction Stop
::TBOK-REMOTE-PS::    $sourceHash=(Get-FileHash -LiteralPath $BatchPath -Algorithm SHA256 -ErrorAction Stop).Hash
::TBOK-REMOTE-PS::    $space=Invoke-Command -Session $session -ScriptBlock {param($Directory,$Required);$root=[IO.Path]::GetPathRoot($Directory);$drive=Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='"+$root.TrimEnd('\')+"'") -ErrorAction Stop;[pscustomobject]@{Root=$root;FreeBytes=[int64]$drive.FreeSpace;RequiredBytes=[int64]$Required}} -ArgumentList $remoteDirectory,$remoteRequiredBytes
::TBOK-REMOTE-PS::    $remoteFreeBytes=[int64]$space.FreeBytes
::TBOK-REMOTE-PS::    Write-Host ('Remote staging free space: {0:N2} MB; required reserve: {1:N2} MB.' -f ($remoteFreeBytes/1MB),($remoteRequiredBytes/1MB))
::TBOK-REMOTE-PS::    if($remoteFreeBytes -lt $remoteRequiredBytes -and ($remoteArguments -contains '/CLEANUP')){
::TBOK-REMOTE-PS::        Write-Warning 'Insufficient staging space. Running conservative cleanup bootstrap before retrying the script transfer.'
::TBOK-REMOTE-PS::        $bootstrap=Invoke-Command -Session $session -ScriptBlock {param($Required);$before=[int64](Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace;$cutoff=(Get-Date).AddDays(-2);$paths=@("$env:SystemRoot\Temp","$env:ProgramData\Microsoft\Windows\WER\ReportQueue");foreach($path in $paths){if(Test-Path -LiteralPath $path){Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue|Where-Object{$_.LastWriteTime-lt$cutoff}|Remove-Item -Recurse -Force -ErrorAction SilentlyContinue}};if(Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue){try{Delete-DeliveryOptimizationCache -Force -ErrorAction Stop}catch{}};$after=[int64](Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace;[pscustomobject]@{Before=$before;After=$after;Recovered=[Math]::Max(0,$after-$before);Sufficient=($after-ge$Required)}} -ArgumentList $remoteRequiredBytes
::TBOK-REMOTE-PS::        $bootstrapRecoveredBytes=[int64]$bootstrap.Recovered;$remoteFreeBytes=[int64]$bootstrap.After
::TBOK-REMOTE-PS::        Write-Host ('Cleanup bootstrap recovered {0:N2} MB; free space is now {1:N2} MB.' -f ($bootstrapRecoveredBytes/1MB),($remoteFreeBytes/1MB))
::TBOK-REMOTE-PS::    }
::TBOK-REMOTE-PS::    if($remoteFreeBytes -lt $remoteRequiredBytes){throw ('Insufficient free space on remote staging volume. Available={0:N2} MB; required reserve={1:N2} MB.' -f ($remoteFreeBytes/1MB),($remoteRequiredBytes/1MB))}
::TBOK-REMOTE-PS::    $failureStage='CopyScript'
::TBOK-REMOTE-PS::    Write-Host "Copying $remoteBatchName to $ComputerName..."
::TBOK-REMOTE-PS::    $copyComplete=$false
::TBOK-REMOTE-PS::    for($copyAttempt=1;$copyAttempt-le2-and-not$copyComplete;$copyAttempt++){try{Copy-Item -LiteralPath $BatchPath -Destination $remoteBatchPath -ToSession $session -Force -ErrorAction Stop;$copyComplete=$true}catch{if($copyAttempt-ge2){throw};Write-Warning ('Script transfer attempt 1 failed: '+$_.Exception.Message+' Retrying once.');Start-Sleep -Seconds 2}}
::TBOK-REMOTE-PS::    $failureStage='VerifyScriptCopy'
::TBOK-REMOTE-PS::    $remoteFile=Invoke-Command -Session $session -ScriptBlock {param($Path);if(-not(Test-Path -LiteralPath $Path -PathType Leaf)){throw 'Staged script was not found after transfer.'};$item=Get-Item -LiteralPath $Path;[pscustomobject]@{Length=[int64]$item.Length;Hash=(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash}} -ArgumentList $remoteBatchPath
::TBOK-REMOTE-PS::    if([int64]$remoteFile.Length-ne[int64]$sourceFile.Length){throw ('Staged script length mismatch. Source='+$sourceFile.Length+'; remote='+$remoteFile.Length)}
::TBOK-REMOTE-PS::    if([string]$remoteFile.Hash-ne[string]$sourceHash){throw 'Staged script SHA-256 does not match the source.'}
::TBOK-REMOTE-PS::    Write-Host ('Verified staged script: '+$remoteFile.Length+' bytes; SHA-256 '+$remoteFile.Hash)
::TBOK-REMOTE-PS::    Write-Host ('Starting remote operations: ' + ($remoteArguments -join ' '))
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    $remoteExitCode = Invoke-Command -Session $session -ScriptBlock {
::TBOK-REMOTE-PS::        param(
::TBOK-REMOTE-PS::            $WorkingDirectory,
::TBOK-REMOTE-PS::            $RemoteBatch,
::TBOK-REMOTE-PS::            [string[]]$Arguments
::TBOK-REMOTE-PS::        )
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::        $argumentLine = $Arguments -join ' '
::TBOK-REMOTE-PS::        $commandLine = '/d /c ""{0}" {1}"' -f $RemoteBatch, $argumentLine
::TBOK-REMOTE-PS::        $env:TBOK_SKIP_AUTO_UPDATE = '1'
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::        $process = Start-Process `
::TBOK-REMOTE-PS::            -FilePath $env:ComSpec `
::TBOK-REMOTE-PS::            -ArgumentList $commandLine `
::TBOK-REMOTE-PS::            -WorkingDirectory $WorkingDirectory `
::TBOK-REMOTE-PS::            -NoNewWindow `
::TBOK-REMOTE-PS::            -Wait `
::TBOK-REMOTE-PS::            -PassThru
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::        return [int]$process.ExitCode
::TBOK-REMOTE-PS::    } -ArgumentList $remoteDirectory, $remoteBatchPath, $remoteArguments
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    Write-Host "Remote TBOK exit code: $remoteExitCode"
::TBOK-REMOTE-PS::    $failureStage='ExecuteTarget'
::TBOK-REMOTE-PS::    $exitResult = @(
::TBOK-REMOTE-PS::        Invoke-Command -Session $session -ScriptBlock {
::TBOK-REMOTE-PS::            param($WorkingDirectory,$RemoteBatch,[string[]]$Arguments)
::TBOK-REMOTE-PS::            $allowed=@('/AUDIT','/OPTIMIZE','/ALLOWFORCECLOSE','/RESETEXPLORERVIEWS','/CLEANUP','/GAMING','/WINGET','/UNDO','/NEWLOG')
::TBOK-REMOTE-PS::            foreach($argument in $Arguments){if($allowed -notcontains $argument.ToUpperInvariant()){throw "Unsupported target argument: $argument"}}
::TBOK-REMOTE-PS::            $argumentLine=$Arguments -join ' '
::TBOK-REMOTE-PS::            $consolePath=Join-Path $WorkingDirectory ('TBOK-RemoteConsole-'+$env:COMPUTERNAME+'.log')
::TBOK-REMOTE-PS::            $startInfo=New-Object System.Diagnostics.ProcessStartInfo
::TBOK-REMOTE-PS::            $startInfo.FileName=$env:ComSpec
::TBOK-REMOTE-PS::            $startInfo.WorkingDirectory=$WorkingDirectory
::TBOK-REMOTE-PS::            $startInfo.UseShellExecute=$false
::TBOK-REMOTE-PS::            $startInfo.CreateNoWindow=$true
::TBOK-REMOTE-PS::            $startInfo.EnvironmentVariables['TBOK_REMOTE_EXECUTION']='1'
::TBOK-REMOTE-PS::            $escapedBatch=$RemoteBatch.Replace('"','""')
::TBOK-REMOTE-PS::            $escapedConsole=$consolePath.Replace('"','""')
::TBOK-REMOTE-PS::            $startInfo.Arguments='/d /s /c ""'+$escapedBatch+'" '+$argumentLine+' > "'+$escapedConsole+'" 2>&1"'
::TBOK-REMOTE-PS::            $process=New-Object System.Diagnostics.Process
::TBOK-REMOTE-PS::            $process.StartInfo=$startInfo
::TBOK-REMOTE-PS::            if(-not $process.Start()){throw 'The remote TBOK process could not be started.'}
::TBOK-REMOTE-PS::            $timeoutMilliseconds=14400000
::TBOK-REMOTE-PS::            if(-not $process.WaitForExit($timeoutMilliseconds)){
::TBOK-REMOTE-PS::                try{$process.Kill()}catch{}
::TBOK-REMOTE-PS::                $process.Dispose()
::TBOK-REMOTE-PS::                throw 'The remote TBOK process exceeded the 4-hour execution timeout and was terminated.'
::TBOK-REMOTE-PS::            }
::TBOK-REMOTE-PS::            $code=[int]$process.ExitCode
::TBOK-REMOTE-PS::            $process.Dispose()
::TBOK-REMOTE-PS::            return $code
::TBOK-REMOTE-PS::        } -ArgumentList $remoteDirectory,$remoteBatchPath,$remoteArguments -ErrorAction Stop
::TBOK-REMOTE-PS::    )
::TBOK-REMOTE-PS::    $targetStarted=$true
::TBOK-REMOTE-PS::    if($exitResult.Count -ne 1){throw "Remote TBOK returned $($exitResult.Count) success-stream objects; exactly one exit code was expected."}
::TBOK-REMOTE-PS::    $parsedCode=0
::TBOK-REMOTE-PS::    if(-not [int]::TryParse([string]$exitResult[0],[ref]$parsedCode)){throw "Remote TBOK returned an invalid exit code: $($exitResult[0])"}
::TBOK-REMOTE-PS::    $targetExitCode=[int]$parsedCode
::TBOK-REMOTE-PS::    Write-Host "Remote TBOK exit code: $targetExitCode"
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    try {
::TBOK-REMOTE-PS::    Write-Host 'Locating remote TBOK log file...'
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    $failureStage='LocateLog'
::TBOK-REMOTE-PS::    $logFile = Invoke-Command -Session $session -ScriptBlock {
::TBOK-REMOTE-PS::        param($Directory,$Computer)
::TBOK-REMOTE-PS::        $candidates=@()
::TBOK-REMOTE-PS::        foreach($path in @($Directory,(Join-Path $env:ProgramData 'TBOK\Logs'))){
::TBOK-REMOTE-PS::            if(Test-Path -LiteralPath $path){$candidates+=@(Get-ChildItem -LiteralPath $path -Filter ('TBOKwinOptimizer-'+$Computer+'-*.log') -File -ErrorAction SilentlyContinue)}
::TBOK-REMOTE-PS::        }
::TBOK-REMOTE-PS::        $candidates | Sort-Object LastWriteTime -Descending | Select-Object -First 1
::TBOK-REMOTE-PS::    } -ArgumentList $remoteDirectory,$ComputerName
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    if ($null -eq $logFile) {
::TBOK-REMOTE-PS::        $recoveryName='TBOKwinOptimizer-'+$ComputerName+'-REMOTE-FAILURE.log'
::TBOK-REMOTE-PS::        $recoveryPath=Join-Path $remoteDirectory $recoveryName
::TBOK-REMOTE-PS::        Invoke-Command -Session $session -ScriptBlock {param($Path,$Code)@('TBOK remote execution failed before a normal logfile was located.',('Remote exit code: '+$Code),('Computer: '+$env:COMPUTERNAME),('Timestamp: '+(Get-Date -Format o))) | Set-Content -LiteralPath $Path -Encoding UTF8} -ArgumentList $recoveryPath,$targetExitCode
::TBOK-REMOTE-PS::        $logFile=Invoke-Command -Session $session -ScriptBlock {param($Path)Get-Item -LiteralPath $Path -ErrorAction Stop} -ArgumentList $recoveryPath
::TBOK-REMOTE-PS::    }
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    Write-Host ('Remote log identified: ' + $logFile.FullName)
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    $remoteLogPath = [string]$logFile.FullName
::TBOK-REMOTE-PS::    $remoteLogName = Split-Path -Leaf $remoteLogPath
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    $localLogFile = Join-Path `
::TBOK-REMOTE-PS::        $LocalOutputPath `
::TBOK-REMOTE-PS::        $remoteLogName
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    Write-Host ('Remote path type : ' + $logFile.GetType().FullName)
::TBOK-REMOTE-PS::    Write-Host ('Remote path value: ' + $remoteLogPath)
::TBOK-REMOTE-PS::    Write-Host ('Remote file name : ' + $remoteLogName)
::TBOK-REMOTE-PS::    Write-Host ('Local output    : ' + $LocalOutputPath)
::TBOK-REMOTE-PS::    Write-Host ('Local log path  : ' + $localLogFile)
::TBOK-REMOTE-PS::    Write-Host ('Destination type : ' + $localLogFile.GetType().FullName)
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    Copy-Item `
::TBOK-REMOTE-PS::        -LiteralPath $remoteLogPath `
::TBOK-REMOTE-PS::        -Destination $localLogFile `
::TBOK-REMOTE-PS::        -FromSession $session `
::TBOK-REMOTE-PS::        -Force `
::TBOK-REMOTE-PS::        -ErrorAction Stop
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    if (-not (Test-Path -LiteralPath $localLogFile -PathType Leaf)) {
::TBOK-REMOTE-PS::        throw 'The remote log file was not copied to the local computer.'
::TBOK-REMOTE-PS::    }
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    Write-Host ('Retrieved log file: ' + $localLogFile)
::TBOK-REMOTE-PS::    $remoteConsolePath=Join-Path $remoteDirectory ('TBOK-RemoteConsole-'+$ComputerName+'.log')
::TBOK-REMOTE-PS::    if(Test-Path -LiteralPath $remoteConsolePath -PathType Leaf){$localConsoleFile=Join-Path $LocalOutputPath ('TBOK-RemoteConsole-'+$ComputerName+'-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.log');Copy-Item -LiteralPath $remoteConsolePath -Destination $localConsoleFile -FromSession $session -Force -ErrorAction Stop;Write-Host ('Retrieved console transcript: '+$localConsoleFile)}
::TBOK-REMOTE-PS::    $diskWarnings=@(Select-String -LiteralPath $localLogFile -SimpleMatch 'DISK SPACE:' -ErrorAction SilentlyContinue | ForEach-Object { ($_.Line -replace '^.*?DISK SPACE:\s*','').Trim() } | Select-Object -Unique)
::TBOK-REMOTE-PS::    foreach($diskWarning in $diskWarnings){Write-Warning ('DISK SPACE: '+$diskWarning)}
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    } catch {
::TBOK-REMOTE-PS::        $logRetrievalFailed=$true
::TBOK-REMOTE-PS::        [Console]::Error.WriteLine(('Remote log retrieval failed: '+$_.Exception.Message))
::TBOK-REMOTE-PS::    }
::TBOK-REMOTE-PS::    try {
::TBOK-REMOTE-PS::    Write-Host 'Removing remote TBOK execution artifacts...'
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    Invoke-Command -Session $session -ScriptBlock {
::TBOK-REMOTE-PS::        param($Directory)
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::        if (Test-Path -LiteralPath $Directory -PathType Container) {
::TBOK-REMOTE-PS::            Remove-Item `
::TBOK-REMOTE-PS::                -LiteralPath $Directory `
::TBOK-REMOTE-PS::                -Recurse `
::TBOK-REMOTE-PS::                -Force `
::TBOK-REMOTE-PS::                -ErrorAction Stop
::TBOK-REMOTE-PS::        }
::TBOK-REMOTE-PS::    } -ArgumentList $remoteDirectory -ErrorAction Stop
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::        Write-Host 'Remote staging directory and execution artifacts removed successfully.'
::TBOK-REMOTE-PS::    } catch {
::TBOK-REMOTE-PS::        $cleanupFailed=$true
::TBOK-REMOTE-PS::        Write-Warning ('Remote artifact cleanup failed: '+$_.Exception.Message)
::TBOK-REMOTE-PS::    }
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::    if($restartRequested){
::TBOK-REMOTE-PS::        if(($targetExitCode -eq 0) -and (-not $logRetrievalFailed) -and (-not $cleanupFailed)){
::TBOK-REMOTE-PS::            try {
::TBOK-REMOTE-PS::                $restartResult=Invoke-Command -Session $session -ScriptBlock {& "$env:SystemRoot\System32\shutdown.exe" /r /t 120 /d p:0:0 /c "Windows Optimization completed. This computer will restart in 2 minutes. Please save your work.";return [int]$LASTEXITCODE} -ErrorAction Stop
::TBOK-REMOTE-PS::                if([int]$restartResult -ne 0){$restartFailed=$true;Write-Warning "Remote restart scheduling failed with exit code $restartResult."}else{Write-Host "Remote restart scheduled successfully for $ComputerName after artifact retrieval and cleanup. Restart occurs in 120 seconds."}
::TBOK-REMOTE-PS::            } catch {$restartFailed=$true;Write-Warning ('Remote restart scheduling failed: '+$_.Exception.Message)}
::TBOK-REMOTE-PS::        } else {
::TBOK-REMOTE-PS::            Write-Warning '/RESTART was requested, but required success conditions were not met.'
::TBOK-REMOTE-PS::            Write-Warning 'The remote computer was not restarted.'
::TBOK-REMOTE-PS::        }
::TBOK-REMOTE-PS::    }
::TBOK-REMOTE-PS::}
::TBOK-REMOTE-PS::catch {
::TBOK-REMOTE-PS::    $infrastructureFailure=$true
::TBOK-REMOTE-PS::    $message=$_.Exception.Message
::TBOK-REMOTE-PS::    $exceptionType=$_.Exception.GetType().FullName
::TBOK-REMOTE-PS::    $fullyQualifiedErrorId=$_.FullyQualifiedErrorId
::TBOK-REMOTE-PS::    Write-Error ('Remote controller failure at stage '+$failureStage+': '+$message) -ErrorAction Continue
::TBOK-REMOTE-PS::}
::TBOK-REMOTE-PS::finally {
::TBOK-REMOTE-PS::    if ($null -ne $session) {
::TBOK-REMOTE-PS::        try { Invoke-Command -Session $session -ScriptBlock { param($Directory) if(Test-Path -LiteralPath $Directory){Remove-Item -LiteralPath $Directory -Recurse -Force -ErrorAction SilentlyContinue} } -ArgumentList $remoteDirectory -ErrorAction SilentlyContinue } catch {}
::TBOK-REMOTE-PS::        Remove-PSSession -Session $session -ErrorAction SilentlyContinue
::TBOK-REMOTE-PS::    }
::TBOK-REMOTE-PS::}
::TBOK-REMOTE-PS::
::TBOK-REMOTE-PS::if($infrastructureFailure){$controllerExitCode=10;if([string]::IsNullOrWhiteSpace($message)){$message='Remote infrastructure or controller execution failed.'}}
::TBOK-REMOTE-PS::elseif(($null -ne $targetExitCode) -and ($targetExitCode -ne 0)){$controllerExitCode=[int]$targetExitCode;$failureStage='TargetOperation';$message='The target TBOK operation returned a nonzero exit code.'}
::TBOK-REMOTE-PS::elseif($logRetrievalFailed){$controllerExitCode=3;$failureStage='RetrieveArtifacts';$message='The target completed, but required log retrieval failed.'}
::TBOK-REMOTE-PS::elseif($cleanupFailed){$controllerExitCode=4;$failureStage='CleanupArtifacts';$message='The target completed, but remote staging cleanup failed.'}
::TBOK-REMOTE-PS::elseif($restartFailed){$controllerExitCode=5;$failureStage='ScheduleRestart';$message='The target completed, but the requested restart could not be scheduled.'}
::TBOK-REMOTE-PS::else{$controllerExitCode=0;$failureStage='Complete';$message='Remote TBOK execution, artifact retrieval, cleanup, and requested restart handling completed successfully.'}
::TBOK-REMOTE-PS::[pscustomobject]@{RecordType='TBOKRemoteResult';ComputerName=$ComputerName;ExitCode=[int]$controllerExitCode;TargetExitCode=$targetExitCode;FailureStage=$failureStage;Message=$message;ExceptionType=$exceptionType;FullyQualifiedErrorId=$fullyQualifiedErrorId;RemoteFreeBytes=$remoteFreeBytes;RemoteRequiredBytes=$remoteRequiredBytes;BootstrapRecoveredBytes=$bootstrapRecoveredBytes;InfrastructureFailure=$infrastructureFailure;LogRetrievalFailed=$logRetrievalFailed;CleanupFailed=$cleanupFailed;RestartFailed=$restartFailed;LocalLogPath=$localLogFile;LocalConsolePath=$localConsoleFile}
::TBOK-CAPTURE-COMMIT-PS::$ErrorActionPreference='Stop'
::TBOK-CAPTURE-COMMIT-PS::$global:LASTEXITCODE=0
::TBOK-CAPTURE-COMMIT-PS::$root=$env:TBOK_COMMIT_ROOT
::TBOK-CAPTURE-COMMIT-PS::$journal=Join-Path $root 'pending-capture.journal'
::TBOK-CAPTURE-COMMIT-PS::$manifest=Join-Path $root 'manifest.jsonl'
::TBOK-CAPTURE-COMMIT-PS::$index=Join-Path $root 'captured.index'
::TBOK-CAPTURE-COMMIT-PS::if(-not(Test-Path -LiteralPath $journal -PathType Leaf)){Write-Output 'CAPTURE COMMIT: no pending journal.';return}
::TBOK-CAPTURE-COMMIT-PS::$oemCp=[Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage
::TBOK-CAPTURE-COMMIT-PS::$bytes=[IO.File]::ReadAllBytes($journal)
::TBOK-CAPTURE-COMMIT-PS::$nl=[Array]::IndexOf($bytes,[byte]10)
::TBOK-CAPTURE-COMMIT-PS::$head=if($nl -gt 0){[Text.Encoding]::ASCII.GetString($bytes,0,$nl)}else{''}
::TBOK-CAPTURE-COMMIT-PS::$cpMatch=[regex]::Match($head,'^#TBOKJOURNAL\|\d+\|\D*(\d+)')
::TBOK-CAPTURE-COMMIT-PS::$cp=if($cpMatch.Success){[int]$cpMatch.Groups[1].Value}else{$oemCp}
::TBOK-CAPTURE-COMMIT-PS::$enc=$null;try{$enc=[Text.Encoding]::GetEncoding($cp)}catch{$enc=[Text.Encoding]::GetEncoding($oemCp)}
::TBOK-CAPTURE-COMMIT-PS::$lines=$enc.GetString($bytes) -split "`r?`n"
::TBOK-CAPTURE-COMMIT-PS::$typeMap=@{'REG_SZ'='String';'REG_EXPAND_SZ'='ExpandString';'REG_DWORD'='DWord';'REG_QWORD'='QWord';'REG_BINARY'='Binary';'REG_MULTI_SZ'='MultiString';'REG_NONE'='None'}
::TBOK-CAPTURE-COMMIT-PS::$sha=[Security.Cryptography.SHA256]::Create()
::TBOK-CAPTURE-COMMIT-PS::$records=New-Object 'System.Collections.Generic.List[string]'
::TBOK-CAPTURE-COMMIT-PS::$hashes=New-Object 'System.Collections.Generic.List[string]'
::TBOK-CAPTURE-COMMIT-PS::$rejected=New-Object 'System.Collections.Generic.List[string]'
::TBOK-CAPTURE-COMMIT-PS::function ConvertFrom-RegHex([string]$text){$h=($text -replace '[^0-9A-Fa-f]','');if($h.Length -band 1){throw ('Odd-length hex data: '+$text)};$out=New-Object byte[] ($h.Length/2);for($i=0;$i -lt $out.Length;$i++){$out[$i]=[Convert]::ToByte($h.Substring($i*2,2),16)};return ,$out}
::TBOK-CAPTURE-COMMIT-PS::function NormPath([string]$x){if($null -eq $x){return ''};return ($x -replace '^(?i)HKEY_USERS(?=\\|$)','HKU' -replace '^(?i)HKEY_LOCAL_MACHINE(?=\\|$)','HKLM' -replace '^(?i)HKEY_CURRENT_USER(?=\\|$)','HKCU')}
::TBOK-CAPTURE-COMMIT-PS::function New-CaptureRecord($cur,[string]$rc,$body){
::TBOK-CAPTURE-COMMIT-PS::  $cur.Path=NormPath ([string]$cur.Path)
::TBOK-CAPTURE-COMMIT-PS::  $kind=([string]$cur.Kind).ToUpperInvariant()
::TBOK-CAPTURE-COMMIT-PS::  $view=if([string]::IsNullOrEmpty($cur.View)){'Registry64'}else{[string]$cur.View}
::TBOK-CAPTURE-COMMIT-PS::  $identity=('Registry|'+$cur.Kind+'|'+$cur.Path+'|'+$cur.Name+'|'+$view).ToUpperInvariant()
::TBOK-CAPTURE-COMMIT-PS::  $hash=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($identity))).Replace('-','')
::TBOK-CAPTURE-COMMIT-PS::  $exists=($rc -eq '0');$type=$null;$data=$null;$dataEncoding='Null'
::TBOK-CAPTURE-COMMIT-PS::  if($exists -and $kind -eq 'VALUE'){
::TBOK-CAPTURE-COMMIT-PS::    $rx='^\s{4}'+[regex]::Escape([string]$cur.Name)+'\s{4}(REG_[A-Z_]+)(?:\s{4}(.*))?$'
::TBOK-CAPTURE-COMMIT-PS::    $vm=$null;foreach($b in $body){$t=[regex]::Match($b,$rx,[Text.RegularExpressions.RegexOptions]::IgnoreCase);if($t.Success){$vm=$t;break}}
::TBOK-CAPTURE-COMMIT-PS::    if(-not$vm){throw ('Captured value line could not be parsed for '+$cur.Path+'\'+$cur.Name)}
::TBOK-CAPTURE-COMMIT-PS::    $rt=$vm.Groups[1].Value.ToUpperInvariant();$rd=if($vm.Groups[2].Success){$vm.Groups[2].Value}else{''}
::TBOK-CAPTURE-COMMIT-PS::    if(-not$typeMap.ContainsKey($rt)){throw ('Unsupported registry type '+$rt+' for '+$cur.Path+'\'+$cur.Name)}
::TBOK-CAPTURE-COMMIT-PS::    $type=$typeMap[$rt]
::TBOK-CAPTURE-COMMIT-PS::    switch($rt){
::TBOK-CAPTURE-COMMIT-PS::      'REG_DWORD'{$data=[Convert]::ToUInt32(($rd.Trim() -replace '^0[xX]',''),16);$dataEncoding='UInt32'}
::TBOK-CAPTURE-COMMIT-PS::      'REG_QWORD'{$data=[Convert]::ToUInt64(($rd.Trim() -replace '^0[xX]',''),16);$dataEncoding='UInt64'}
::TBOK-CAPTURE-COMMIT-PS::      'REG_BINARY'{$data=[Convert]::ToBase64String((ConvertFrom-RegHex $rd));$dataEncoding='Base64'}
::TBOK-CAPTURE-COMMIT-PS::      'REG_NONE'{$data=[Convert]::ToBase64String((ConvertFrom-RegHex $rd));$dataEncoding='Base64'}
::TBOK-CAPTURE-COMMIT-PS::      'REG_MULTI_SZ'{$data=[string[]]@();if($rd -ne ''){$data=[string[]]($rd -split '\\0')};$dataEncoding='StringArray'}
::TBOK-CAPTURE-COMMIT-PS::      default{$data=[string]$rd;$dataEncoding='String'}
::TBOK-CAPTURE-COMMIT-PS::    }
::TBOK-CAPTURE-COMMIT-PS::  }
::TBOK-CAPTURE-COMMIT-PS::  $r=[ordered]@{Kind='Registry';Identity=$identity;RegistryKind=[string]$cur.Kind;Path=[string]$cur.Path;Name=[string]$cur.Name;View=$view;Existed=$exists;Type=$type;Data=$data;DataEncoding=$dataEncoding;AppliedState=$null;Operation=[string]$cur.Op;Captured=(Get-Date).ToString('o')}
::TBOK-CAPTURE-COMMIT-PS::  return [pscustomobject]@{Hash=$hash;Json=($r|ConvertTo-Json -Compress -Depth 4)}
::TBOK-CAPTURE-COMMIT-PS::}
::TBOK-CAPTURE-COMMIT-PS::$mutex=New-Object System.Threading.Mutex($false,'Global\TBOKSelectiveManifest')
::TBOK-CAPTURE-COMMIT-PS::if(-not$mutex.WaitOne(30000)){throw 'Timed out waiting for the selective-manifest mutex.'}
::TBOK-CAPTURE-COMMIT-PS::try{
::TBOK-CAPTURE-COMMIT-PS::  $seen=New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
::TBOK-CAPTURE-COMMIT-PS::  if(Test-Path -LiteralPath $index -PathType Leaf){foreach($h in [IO.File]::ReadAllLines($index)){$t=$h.Trim();if($t){[void]$seen.Add($t)}}}
::TBOK-CAPTURE-COMMIT-PS::  $cur=$null;$body=$null;$locked=0;$unreadable=0
::TBOK-CAPTURE-COMMIT-PS::  foreach($line in $lines){
::TBOK-CAPTURE-COMMIT-PS::    if($line.StartsWith('#TBOKJOURNAL|')){continue}
::TBOK-CAPTURE-COMMIT-PS::    if($line.StartsWith('#TBOKCAP2|')){
::TBOK-CAPTURE-COMMIT-PS::      if($cur){$rejected.Add('Unterminated capture block for '+$cur.Path+' '+$cur.Name)}
::TBOK-CAPTURE-COMMIT-PS::      $p=$line.Substring(10).Split([char[]]@([char]'|'),5)
::TBOK-CAPTURE-COMMIT-PS::      if($p.Count -lt 5){$rejected.Add('Malformed capture header: '+$line);$cur=$null;continue}
::TBOK-CAPTURE-COMMIT-PS::      $cur=[pscustomobject]@{Op=$p[0];Kind=$p[1];View=$p[2];Path=$p[3];Name=$p[4]};$body=New-Object 'System.Collections.Generic.List[string]';continue
::TBOK-CAPTURE-COMMIT-PS::    }
::TBOK-CAPTURE-COMMIT-PS::    if($line.StartsWith('#TBOKCAP|')){
::TBOK-CAPTURE-COMMIT-PS::      if($cur){$rejected.Add('Unterminated capture block for '+$cur.Path+' '+$cur.Name)}
::TBOK-CAPTURE-COMMIT-PS::      $p=$line.Substring(9).Split([char[]]@([char]'|'),4)
::TBOK-CAPTURE-COMMIT-PS::      if($p.Count -lt 4){$rejected.Add('Malformed capture header: '+$line);$cur=$null;continue}
::TBOK-CAPTURE-COMMIT-PS::      $cur=[pscustomobject]@{Kind=$p[0];View=$p[1];Path=$p[2];Name=$p[3]};$body=New-Object 'System.Collections.Generic.List[string]';continue
::TBOK-CAPTURE-COMMIT-PS::    }
::TBOK-CAPTURE-COMMIT-PS::    if($line.StartsWith('#TBOKEND|')){
::TBOK-CAPTURE-COMMIT-PS::      if(-not$cur){$rejected.Add('Capture terminator without a header.');continue}
::TBOK-CAPTURE-COMMIT-PS::      $endRc=$line.Substring(9).Trim();if($endRc -eq 'X'){$unreadable++;$cur=$null;continue}
::TBOK-CAPTURE-COMMIT-PS::      try{$rec=New-CaptureRecord $cur $endRc $body;if($seen.Add($rec.Hash)){$records.Add($rec.Json);$hashes.Add($rec.Hash)}else{$locked++}}catch{$rejected.Add($_.Exception.Message)}
::TBOK-CAPTURE-COMMIT-PS::      $cur=$null;continue
::TBOK-CAPTURE-COMMIT-PS::    }
::TBOK-CAPTURE-COMMIT-PS::    if($cur){$body.Add($line)}
::TBOK-CAPTURE-COMMIT-PS::  }
::TBOK-CAPTURE-COMMIT-PS::  if($cur){$rejected.Add('Unterminated capture block for '+$cur.Path+' '+$cur.Name)}
::TBOK-CAPTURE-COMMIT-PS::  $utf8=New-Object Text.UTF8Encoding($false)
::TBOK-CAPTURE-COMMIT-PS::  if($records.Count){[IO.File]::AppendAllLines($manifest,[string[]]$records.ToArray(),$utf8);[IO.File]::AppendAllLines($index,[string[]]$hashes.ToArray(),[Text.Encoding]::ASCII)}
::TBOK-CAPTURE-COMMIT-PS::  if($rejected.Count){$keep=Join-Path $root ('pending-capture.rejected-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.journal');Copy-Item -LiteralPath $journal -Destination $keep -Force}
::TBOK-CAPTURE-COMMIT-PS::  Remove-Item -LiteralPath $journal -Force
::TBOK-CAPTURE-COMMIT-PS::}finally{$mutex.ReleaseMutex();$mutex.Dispose();$sha.Dispose()}
::TBOK-CAPTURE-COMMIT-PS::Write-Output ('CAPTURE COMMIT: committed='+$records.Count+' alreadyLocked='+$locked+' unreadableNotApplied='+$unreadable+' rejected='+$rejected.Count+' codepage='+$enc.CodePage)
::TBOK-CAPTURE-COMMIT-PS::foreach($x in $rejected){Write-Output ('ERROR: CAPTURE COMMIT '+$x)}
::TBOK-CAPTURE-COMMIT-PS::if($rejected.Count){$global:LASTEXITCODE=3}else{$global:LASTEXITCODE=0}
::TBOK-VERIFY-RESTORE-PS::$ErrorActionPreference='Continue'
::TBOK-VERIFY-RESTORE-PS::$regExe=Join-Path $env:SystemRoot 'System32\reg.exe'
::TBOK-VERIFY-RESTORE-PS::$failed=0;$skipped=0
::TBOK-VERIFY-RESTORE-PS::function NormPath([string]$x){if($null -eq $x){return ''};return ($x -replace '^(?i)HKEY_USERS(?=\\|$)','HKU' -replace '^(?i)HKEY_LOCAL_MACHINE(?=\\|$)','HKLM' -replace '^(?i)HKEY_CURRENT_USER(?=\\|$)','HKCU')}
::TBOK-VERIFY-RESTORE-PS::$all=@(Get-Content -LiteralPath $env:VerifyManifest|ForEach-Object{try{$_|ConvertFrom-Json}catch{$null}}|Where-Object{$_})
::TBOK-VERIFY-RESTORE-PS::$seenId=@{};$records=@()
::TBOK-VERIFY-RESTORE-PS::foreach($r in $all){if($r.Kind -eq 'Registry'){$r.Path=NormPath ([string]$r.Path);$vw=if([string]::IsNullOrEmpty([string]$r.View)){'Registry64'}else{[string]$r.View};$id=('Registry|'+[string]$r.RegistryKind+'|'+$r.Path+'|'+[string]$r.Name+'|'+$vw).ToUpperInvariant();if($seenId.ContainsKey($id)){continue};$seenId[$id]=1};$records+=$r}
::TBOK-VERIFY-RESTORE-PS::$scope=[string]$env:TBOK_UNDO_SCOPE;if(-not $scope){$scope='ALL'}
::TBOK-VERIFY-RESTORE-PS::function GameReg([string]$gp,[string]$gn){$gp=$gp.ToUpperInvariant();$gn=$gn.ToUpperInvariant();if($gp -match '\\MULTIMEDIA\\SYSTEMPROFILE\\TASKS\\(GAMES|AUDIO)$' -and @('PRIORITY','SCHEDULING CATEGORY','LATENCY SENSITIVE','SYSTEMRESPONSIVENESS') -contains $gn){return $true};if($gp -match '\\GAMEDVR\\GRAPHICS$' -and $gn -eq 'OPTIMIZATIONSFORWINDOWEDGAMES'){return $true};if($gp -match '\\CONTROL\\POWER\\POWERTHROTTLING$' -and @('POWERTHROTTLINGOFF','NOLAZYMODE','ALWAYSON') -contains $gn){return $true};if($gp -match '\\CONTROL\\GRAPHICSDRIVERS$' -and $gn -eq 'HWSCHMODE'){return $true};return $false}
::TBOK-VERIFY-RESTORE-PS::function InScope($x){$o=[string]$x.Operation;if($o -ne 'OPTIMIZE' -and $o -ne 'GAMING' -and $o -ne 'TOOLS'){if($x.Kind -eq 'Registry' -and (GameReg ([string]$x.Path) ([string]$x.Name))){$o='GAMING'}elseif($x.Kind -eq 'Registry' -or $x.Kind -eq 'Service' -or $x.Kind -eq 'Task'){$o='OPTIMIZE'}else{$o='LEGACY'}};if($scope -eq 'ALL'){return $true};if($scope -eq 'GAMING'){return ($o -eq 'GAMING')};if($scope -eq 'OPTIMIZE'){return ($o -eq 'OPTIMIZE' -or $o -eq 'TOOLS')};return $true}
::TBOK-VERIFY-RESTORE-PS::foreach($r in $records){
::TBOK-VERIFY-RESTORE-PS:: if(-not (InScope $r)){continue}
::TBOK-VERIFY-RESTORE-PS:: if([string]$r.Path -match '(?i)\\Control\\Power\\User\\PowerSchemes'){continue}
::TBOK-VERIFY-RESTORE-PS:: try{
::TBOK-VERIFY-RESTORE-PS::  if($r.Kind-eq'Registry'){
::TBOK-VERIFY-RESTORE-PS::   # Profile hives (HKU) are verified by the generated Undo script while each hive is loaded.
::TBOK-VERIFY-RESTORE-PS::   if([string]$r.Path -match '^(?i)(HKU|HKEY_USERS)\\'){$skipped++}
::TBOK-VERIFY-RESTORE-PS::   else{
::TBOK-VERIFY-RESTORE-PS::    $q=@('query',[string]$r.Path);if($r.RegistryKind-eq'DEFAULT'){$q+='/ve'}elseif($r.RegistryKind-eq'VALUE'){$q+=@('/v',[string]$r.Name)}
::TBOK-VERIFY-RESTORE-PS::    if($r.View-eq'Registry64'){$q+='/reg:64'}elseif($r.View-eq'Registry32'){$q+='/reg:32'}
::TBOK-VERIFY-RESTORE-PS::    & $regExe @q 2>$null|Out-Null;$exists=($LASTEXITCODE-eq0)
::TBOK-VERIFY-RESTORE-PS::    if($r.RegistryKind-eq'DEFAULT' -and -not $r.Existed){}
::TBOK-VERIFY-RESTORE-PS::    elseif($r.RegistryKind-eq'KEY' -and -not $r.Existed -and $exists){Write-Output ('VERIFY NOTICE Registry key created by TBOK left in place; its TBOK values were removed: '+$r.Path)}
::TBOK-VERIFY-RESTORE-PS::    elseif($exists-ne[bool]$r.Existed){$failed++;Write-Output ('VERIFY FAILED Registry '+$r.Path+' '+$r.Name)}
::TBOK-VERIFY-RESTORE-PS::   }
::TBOK-VERIFY-RESTORE-PS::  }elseif($r.Kind-eq'Service'){
::TBOK-VERIFY-RESTORE-PS::   if(-not(Get-Service -Name $r.Name -ErrorAction SilentlyContinue)){$failed++;Write-Output ('VERIFY FAILED Service not installed '+$r.Name)}
::TBOK-VERIFY-RESTORE-PS::  }elseif($r.Kind-eq'Task'){
::TBOK-VERIFY-RESTORE-PS::   $t=Get-ScheduledTask -TaskPath $r.TaskPath -TaskName $r.TaskName -ErrorAction SilentlyContinue
::TBOK-VERIFY-RESTORE-PS::   if($r.Existed-and-not$t){$failed++;Write-Output ('VERIFY FAILED Task '+$r.TaskPath+$r.TaskName)}
::TBOK-VERIFY-RESTORE-PS::  }
::TBOK-VERIFY-RESTORE-PS:: }catch{$failed++;Write-Output ('VERIFY FAILED '+$r.Identity+': '+$_.Exception.Message)}
::TBOK-VERIFY-RESTORE-PS::}
::TBOK-VERIFY-RESTORE-PS::Write-Output ('Post-Undo verification failures='+$failed+'; profile-hive records verified by the generated script='+$skipped)
::TBOK-VERIFY-RESTORE-PS::if($failed){$global:LASTEXITCODE=1}else{$global:LASTEXITCODE=0}
::TBOK-APPX-RESTORE-PS::$ErrorActionPreference='Stop'
::TBOK-APPX-RESTORE-PS::$global:LASTEXITCODE=0
::TBOK-APPX-RESTORE-PS::$list=Join-Path $env:ProgramData 'TBOK\Rollback\Baseline\OriginalState\removed-appx.list'
::TBOK-APPX-RESTORE-PS::$catalog=@{
::TBOK-APPX-RESTORE-PS:: 'MicrosoftWindows.Client.WebExperience'=@('msstore','9MSSGKG348SP','Windows Web Experience Pack - Widgets');
::TBOK-APPX-RESTORE-PS:: 'Microsoft.BingSearch'=@('msstore','9NZBF4GT040C','Microsoft Bing');
::TBOK-APPX-RESTORE-PS:: 'Microsoft.Copilot'=@('winget','Microsoft.Copilot','Microsoft Copilot');
::TBOK-APPX-RESTORE-PS:: 'Microsoft.WidgetsPlatformRuntime'=@('dependency','','Widgets Platform Runtime')
::TBOK-APPX-RESTORE-PS::}
::TBOK-APPX-RESTORE-PS::$entries=@()
::TBOK-APPX-RESTORE-PS::if(Test-Path -LiteralPath $list){foreach($line in @(Get-Content -LiteralPath $list)){$f=([string]$line).Split('|');if($f.Count -ge 5){$entries+=[pscustomobject]@{Kind=$f[0];Name=$f[1];Full=$f[2];Pfn=$f[3];Label=$f[4]}}}}
::TBOK-APPX-RESTORE-PS::$present=@{}
::TBOK-APPX-RESTORE-PS::foreach($a in @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue)){$present[[string]$a.PackageFamilyName]=1}
::TBOK-APPX-RESTORE-PS::$installedNames=@{}
::TBOK-APPX-RESTORE-PS::foreach($up in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')){foreach($u in @(Get-ItemProperty -Path $up -ErrorAction SilentlyContinue)){if($u.DisplayName){$installedNames[[string]$u.DisplayName]=1}}}
::TBOK-APPX-RESTORE-PS::$done=@{}
::TBOK-APPX-RESTORE-PS::foreach($e in $entries){
::TBOK-APPX-RESTORE-PS:: if($done.ContainsKey($e.Pfn)){continue};$done[$e.Pfn]=1
::TBOK-APPX-RESTORE-PS:: $c=$catalog[($e.Pfn -split '_')[0]]
::TBOK-APPX-RESTORE-PS:: $name=if($c){$c[2]}else{$e.Label}
::TBOK-APPX-RESTORE-PS:: if($env:TBOK_RA_MODE -eq 'Check'){
::TBOK-APPX-RESTORE-PS::  if($c -and $c[0] -eq 'dependency'){continue}
::TBOK-APPX-RESTORE-PS::  if($present.ContainsKey($e.Pfn)){Write-Output ('RESTORED|'+$name+'|'+$e.Pfn)}elseif($installedNames.ContainsKey($name)){Write-Output ('RESTORED|'+$name+' - desktop app|'+$e.Pfn)}else{Write-Output ('MISSING|'+$name+'|'+$e.Pfn)}
::TBOK-APPX-RESTORE-PS::  continue
::TBOK-APPX-RESTORE-PS:: }
::TBOK-APPX-RESTORE-PS:: if($present.ContainsKey($e.Pfn)){Write-Output ('# ALREADY PRESENT: '+$name);continue}
::TBOK-APPX-RESTORE-PS:: if(-not $c){Write-Output ('none|-|'+$name+'|'+$e.Pfn);continue}
::TBOK-APPX-RESTORE-PS:: if($c[0] -eq 'dependency'){Write-Output ('# DEPENDENCY: '+$name+' is reinstalled with the package that uses it');continue}
::TBOK-APPX-RESTORE-PS:: Write-Output ($c[0]+'|'+$c[1]+'|'+$name+'|'+$e.Pfn)
::TBOK-APPX-RESTORE-PS::}
::TBOK-POWERMODE-PS::$ErrorActionPreference='Stop'
::TBOK-POWERMODE-PS::$global:LASTEXITCODE=0
::TBOK-POWERMODE-PS::$best=[guid]'ded574b5-45a0-4f42-8737-46345c09c238'
::TBOK-POWERMODE-PS::$regPath='HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes'
::TBOK-POWERMODE-PS::$q=[char]34
::TBOK-POWERMODE-PS::$sig='[DllImport('+$q+'powrprof.dll'+$q+')] public static extern uint PowerSetActiveOverlayScheme(Guid OverlaySchemeGuid);'
::TBOK-POWERMODE-PS::if(-not ('TBOK.PowerMode' -as [type])){Add-Type -Namespace TBOK -Name PowerMode -MemberDefinition $sig}
::TBOK-POWERMODE-PS::Add-Type -AssemblyName System.Windows.Forms
::TBOK-POWERMODE-PS::function OnAC{return ([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus -eq [System.Windows.Forms.PowerLineStatus]::Online)}
::TBOK-POWERMODE-PS::function AcOverlay{try{return [string](Get-ItemPropertyValue -LiteralPath $regPath -Name ActiveOverlayAcPowerScheme -ErrorAction Stop)}catch{return ''}}
::TBOK-POWERMODE-PS::function SameGuid([string]$a,[string]$b){$ga=[guid]::Empty;$gb=[guid]::Empty;if($a){[void][guid]::TryParse($a,[ref]$ga)};if($b){[void][guid]::TryParse($b,[ref]$gb)};return ($ga -eq $gb)}
::TBOK-POWERMODE-PS::switch($env:TBOK_PM_MODE){
::TBOK-POWERMODE-PS:: 'APPLY'{
::TBOK-POWERMODE-PS::  if(SameGuid (AcOverlay) $best.ToString()){Write-Output 'MATCH: Plugged-in power mode is already Best performance.';$global:LASTEXITCODE=0;break}
::TBOK-POWERMODE-PS::  if(-not (OnAC)){Write-Output 'NOTICE: The PC is on battery. Plugged-in power mode can only be set while the PC is plugged in.';$global:LASTEXITCODE=3;break}
::TBOK-POWERMODE-PS::  $rc=[TBOK.PowerMode]::PowerSetActiveOverlayScheme($best)
::TBOK-POWERMODE-PS::  if($rc -ne 0){Write-Output ('ERROR: PowerSetActiveOverlayScheme returned '+$rc);$global:LASTEXITCODE=1;break}
::TBOK-POWERMODE-PS::  if(SameGuid (AcOverlay) $best.ToString()){Write-Output 'CHANGED: Plugged-in power mode set to Best performance.';$global:LASTEXITCODE=0}else{Write-Output ('ERROR: Power mode did not verify. Current plugged-in overlay: '+(AcOverlay));$global:LASTEXITCODE=1}
::TBOK-POWERMODE-PS:: }
::TBOK-POWERMODE-PS:: 'RESTORE'{
::TBOK-POWERMODE-PS::  $f=$env:TBOK_GP_FILE
::TBOK-POWERMODE-PS::  if(-not $f -or -not (Test-Path -LiteralPath $f)){Write-Output 'NOTICE: No original Gaming power values were saved.';$global:LASTEXITCODE=0;break}
::TBOK-POWERMODE-PS::  $m=[ordered]@{};foreach($l in [IO.File]::ReadAllLines($f)){$i=$l.IndexOf('=');if($i -gt 0){$m[$l.Substring(0,$i).Trim()]=$l.Substring($i+1).Trim()}}
::TBOK-POWERMODE-PS::  $fail=0;$warn=0;$pc=Join-Path $env:SystemRoot 'System32\powercfg.exe'
::TBOK-POWERMODE-PS::  foreach($k in @($m.Keys)){
::TBOK-POWERMODE-PS::   if($k -notlike 'BAL.*'){continue}
::TBOK-POWERMODE-PS::   $p=$k.Split('.');if($p.Count -ne 4){continue}
::TBOK-POWERMODE-PS::   $v=[string]$m[$k];if(-not $v){continue}
::TBOK-POWERMODE-PS::   try{$n=[Convert]::ToUInt32(($v -replace '^0[xX]',''),16)}catch{Write-Output ('FAILED Balanced value could not be read: '+$k);$fail++;continue}
::TBOK-POWERMODE-PS::   $sw=if($p[3] -eq 'AC'){'/setacvalueindex'}else{'/setdcvalueindex'}
::TBOK-POWERMODE-PS::   & $pc $sw '381b4222-f694-41f0-9685-ff5bb260df2e' $p[1] $p[2] $n | Out-Null
::TBOK-POWERMODE-PS::   if($LASTEXITCODE -ne 0){Write-Output ('FAILED Balanced '+$p[2]+' '+$p[3]);$fail++}else{Write-Output ('RESTORED Balanced '+$p[2]+' '+$p[3])}
::TBOK-POWERMODE-PS::  }
::TBOK-POWERMODE-PS::  if($m.Contains('OVERLAY_AC')){
::TBOK-POWERMODE-PS::   $t=[string]$m['OVERLAY_AC'];$g=[guid]::Empty;if($t -and $t -ne 'NONE'){[void][guid]::TryParse($t,[ref]$g)}
::TBOK-POWERMODE-PS::   if(SameGuid (AcOverlay) $g.ToString()){Write-Output 'MATCH: Plugged-in power mode already matches the original.'}
::TBOK-POWERMODE-PS::   elseif(-not (OnAC)){Write-Output 'NOTICE: The PC is on battery, so the original plugged-in power mode was not restored. Plug in and run Undo Gaming again, or set it in Settings, System, Power.';$warn++}
::TBOK-POWERMODE-PS::   else{$rc=[TBOK.PowerMode]::PowerSetActiveOverlayScheme($g);if($rc -eq 0 -and (SameGuid (AcOverlay) $g.ToString())){Write-Output 'RESTORED Plugged-in power mode'}else{Write-Output ('NOTICE: Plugged-in power mode could not be restored automatically, code '+$rc+'. Set it in Settings, System, Power.');$warn++}}
::TBOK-POWERMODE-PS::  }
::TBOK-POWERMODE-PS::  if($fail){$global:LASTEXITCODE=1}elseif($warn){$global:LASTEXITCODE=3}else{$global:LASTEXITCODE=0}
::TBOK-POWERMODE-PS:: }
::TBOK-POWERMODE-PS:: default{Write-Output ('ERROR: Unknown power-mode action '+$env:TBOK_PM_MODE);$global:LASTEXITCODE=2}
::TBOK-POWERMODE-PS::}

:SYSTEMTWEAKS
REM Fix9: original values captured from here on belong to Undo Optimize.
set "TBOK_CAPTURE_OP=OPTIMIZE"
call :ResolveSettingGates
call :Status "[01/17] Preparing system optimization..."
call :LOG TIMING: Optimize operation started. Compare stage timestamps to identify device-specific bottlenecks.
set "TBOK_SYSTEMTWEAKS_FAILED=0"
set "TBOK_DISK_SPACE_WARNING="
call :CleanupTemporaryPlans
call :InitializeTemporaryPlans
if not defined TBOK_SYSTEM_PROFILE_READY call :GetSystemProfile
if errorlevel 1 (
    call :LOG ERROR: The hardware profile could not be completed. System optimizations are canceled.
    exit /b 1
)
ECHO Creating Log file and adding system information
call :LOG Detected:
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction SilentlyContinue;" ^
    "$system = Get-CimInstance -ClassName Win32_ComputerSystemProduct -ErrorAction SilentlyContinue;" ^
    "if ($os) {" ^
    "    Write-Output ('OS Name: ' + $os.Caption);" ^
    "    Write-Output ('OS Version: ' + $os.Version + ' Build ' + $os.BuildNumber);" ^
    "};" ^
    "if ($system) {" ^
    "    $system | Select-Object Vendor,Name,IdentifyingNumber | Format-List;" ^
    "}" >>"%LOGFILE%" 2>&1

::get installed memory total variable
set "InstalledMemoryRC=0"
if not defined TBOK_MEMORY_MB (
set "InstalledMemoryRC=1"
)
if not "!InstalledMemoryRC!"=="0" (
    call :LOG WARNING: Installed physical memory could not be determined.
) else (
    call :LOG Installed physical memory: !TBOK_MEMORY_MB! MB
)

:BaselineMemUseSnapshot
call :Status "[02/17] Capturing baseline memory and startup state..."
call :LOG Capturing baseline memory usage before modifications...
call :CaptureMemorySnapshot "BEFORE SYSTEM AND USER OPTIMIZATIONS"
set "BaselineMemoryRC=!ERRORLEVEL!"
if not "!BaselineMemoryRC!"=="0" (
    call :LOG WARNING: The baseline memory snapshot could not be completed.
)
call :AuditStartupItems
set "StartupAuditRC=!ERRORLEVEL!"
if "!StartupAuditRC!"=="0" (
    set "TBOK_SU_LINE=      Startup items enabled: !TBOK_AUDIT_CURRENT_STARTUP_COUNT!"
    if defined TBOK_AUDIT_STARTUP_TOP_NAME_1 set "TBOK_SU_LINE=!TBOK_SU_LINE!. Largest: !TBOK_AUDIT_STARTUP_TOP_NAME_1! - !TBOK_AUDIT_STARTUP_TOP_MB_1! MB"
    echo(!CLR_STATUS!!TBOK_SU_LINE!!CLR_RESET!
    set "TBOK_SU_LINE="
)
if not "!StartupAuditRC!"=="0" (
    call :LOG WARNING: The startup-item audit could not be completed.
)
call :DetectWindowsInsiderState
set "InsiderDetectionRC=!ERRORLEVEL!"
call :LOG Insider Build: !TBOK_WINDOWS_INSIDER!
if "!InsiderDetectionRC!"=="0" (
    call :LOG NOTICE: Windows Insider protection is active for this optimization run.
    call :LOG NOTICE: Optimization results will differ from a full non-Insider build because related diagnostic and telemetry changes are omitted.
) else if "!InsiderDetectionRC!"=="2" (
    call :LOG WARNING: Windows Insider protection is active fail-safe because detection was indeterminate.
    call :LOG WARNING: Optimization results may differ from a full non-Insider build because protected changes are omitted.
)
call :RequireRollbackProtection "System and user optimization changes"
if errorlevel 1 (
    call :LOG ERROR: System and user optimizations were canceled because complete rollback protection could not be created.
    exit /b 1
)

:MemoryUseOptimization
set "TBOK_DEFER_MANIFEST_INTEGRITY=1"
call :Status "[03/17] Applying memory feature policy..."
call :ResolveSystemPolicy
set "MemoryPolicyRC=!ERRORLEVEL!"

if not "!MemoryPolicyRC!"=="0" (
    call :LOG ERROR: The SysMain and MMAgent policy could not be resolved. System optimizations are canceled.
    exit /b 1
) else (
    call :ConfigureMemoryFeatures
    set "MemoryFeaturesRC=!ERRORLEVEL!"

    if not "!MemoryFeaturesRC!"=="0" (
    call :LOG WARNING: One or more MMAgent memory settings could not be verified or configured.
    set "TBOK_SYSTEMTWEAKS_FAILED=1"
)
)

call :LOG Resolving Current and Default control-set mappings...
call :InitializeControlSetTargets
set "ControlSetMappingRC=!ERRORLEVEL!"
if not "!ControlSetMappingRC!"=="0" (
    call :LOG CRITICAL: Control-set role mappings could not be determined.
    call :LOG System and user optimizations were stopped before control-set-specific changes were applied.
    exit /b 1
)



call :LOG **********************************************************
call :LOG              Starting System Optimizations
call :LOG **********************************************************
:hibernation
call :Status "[04/17] Applying chassis-aware hibernation policy..."
call :LOG Setting Hibernation Mode based on PC chassis type
call :LOG Should be disabled for desktops-especially with SSD or NVME
::	Reasons to leave Hibernation/Fast Startup/Hybrid Shutdown disabled on desktops...
::	1. Most modern PC's come with an SSD or m2 NVME drive and fast startup is not required
::     it was made to improve performance for systems with slower spinning disks
::	2. Hybrid shutdown/hibernation/fast startup often causes Windows Updates to NOT install properly.
::	3. "system up time" timer in task manager keeps running with this enabled.
::	4. Software with poor memory management design can cause excess ram usage
::	Only Reason to enable it is on a laptop:
::	Only good thing from Hibernate/Fast Startup is if your Laptop/Tablet battery reaches critical while in sleep/standby mode...
::	your open files are saved because the laptop will wake and save data in ram to hibernation file, then shutdown.

:detectchassis
call :LOG Detected chassis category: !CHASSISTYPE!
if /I "!TBOK_HIBERNATION_POLICY!"=="Enabled" (
    call :LOG Laptop policy detected. Enabling hibernation and Fast Startup.
    "%SystemRoot%\System32\powercfg.exe" /hibernate on >>"%LOGFILE%" 2>&1
) else if /I "!TBOK_HIBERNATION_POLICY!"=="Disabled" (
    call :LOG Desktop policy detected. Disabling hibernation and Fast Startup.
    "%SystemRoot%\System32\powercfg.exe" /hibernate off >>"%LOGFILE%" 2>&1
) else (
    call :LOG Hibernation policy is unchanged because chassis type could not be determined.
)
goto f8startup

:F8startup
set "TBOK_F8_STAGE_ORIGINAL_CD="
pushd "%SystemRoot%\System32" >nul 2>&1
set "TBOK_F8_STAGE_PUSHD_RC=!ERRORLEVEL!"
if not "!TBOK_F8_STAGE_PUSHD_RC!"=="0" (
    echo WARNING: Legacy startup-menu review was skipped because %SystemRoot%\System32 could not be established as the working directory.
    call :LOG WARNING: Optional legacy startup-menu review was skipped. PUSHD exit code !TBOK_F8_STAGE_PUSHD_RC!.
    goto :F8StartupComplete
)
call :Status "[05/17] Reviewing legacy startup menu policy..."
call :CheckBitLockerBeforeLegacyBoot
if /I not "!TBOK_BITLOCKER_STATUS!"=="Off" (
    call :LOG WARNING: BitLocker status is !TBOK_BITLOCKER_STATUS! on %SystemDrive%. Skipping legacy bootmenupolicy to avoid recovery-key prompts.
) else (
    call :LOG Restoring the much beloved F8 Startup menu availability - WHY DID THEY REMOVE THAT
REM This is optional to enable but a good default to Restore
REM Microsoft wants you to power cycle your PC 2 times before giving you boot options - waste of time
REM If you have bitlocker enabled - using F8 will prompt you for the recovery key if you use the legacy boot menu - be aware
    set "TBOK_F8_REPORT=%TEMP%\TBOK-F8-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
REM The outer F8 stage already established System32. No nested PUSHD is needed.
    if exist "%SystemRoot%\System32\bcdedit.exe" (
        "%SystemRoot%\System32\bcdedit.exe" /set "{default}" bootmenupolicy legacy >"!TBOK_F8_REPORT!" 2>&1
        set "TBOK_F8_BCDEDIT_RC=!ERRORLEVEL!"
        if exist "!TBOK_F8_REPORT!" type "!TBOK_F8_REPORT!" >>"%LOGFILE%"
        if not "!TBOK_F8_BCDEDIT_RC!"=="0" (
            call :LOG WARNING: Optional legacy F8 boot menu could not be enabled. BCDEDIT exit code !TBOK_F8_BCDEDIT_RC!.
            call :LOG DEBUG: F8 diagnostic working directory: %SystemRoot%\System32
        ) else (
            call :LOG Legacy F8 boot menu enabled successfully.
        )
    ) else (
        call :LOG DEBUG: BCDEDIT existence test failed. SystemRoot=%SystemRoot%; SystemDrive=%SystemDrive%; CD=!CD!; ComSpec=%ComSpec%.
        call :LOG WARNING: Optional BCDEDIT update skipped; executable not found.
    )
    if exist "!TBOK_F8_REPORT!" del /q "!TBOK_F8_REPORT!" >nul 2>&1
    set "TBOK_F8_REPORT="
    set "TBOK_F8_PUSHD_RC="
    set "TBOK_F8_BCDEDIT_RC="
)

:F8StartupComplete
if "!TBOK_F8_STAGE_PUSHD_RC!"=="0" popd >nul 2>&1
set "TBOK_F8_STAGE_PUSHD_RC="
set "TBOK_F8_STAGE_ORIGINAL_CD="
:virtualmemory
call :DiscoverPagefileState
call :Status "[06/17] Reviewing virtual-memory configuration..."
call :LOG Reviewing Windows page-file placement and sizing
call :LOG Existing page-file locations will be retained
call :LOG Systems with at least 32 GB of installed RAM will be left unchanged

set "PageFileRamMB=!TBOK_MEMORY_MB!"
set "PageFileInitialMB="
set "PageFileMaximumMB="
set "PageFileName="
set "PageFileCurrentInitialMB=0"
set "PageFileCurrentMaximumMB=0"
set "PageFileFreeMB="
set "PageFileAutomatic="
set "PageFileSettingCount=0"
set "PageFileActiveCount=0"

if not defined PageFileRamMB (
    call :LOG ERROR: Installed memory could not be determined.
    call :LOG Page-file settings were left unchanged.
    goto :SERVICES
)
call :LOG Installed RAM: !PageFileRamMB! MB

if /I "!TBOK_PAGEFILE_POLICY!"=="Unchanged" (
    call :LOG Resolved page-file policy is Unchanged.
    call :LOG Page-file management mode, locations, and sizes were left unchanged.
    goto :SERVICES
)
set "PageFileInitialMB=!TBOK_PAGEFILE_INITIAL_MB!"
set "PageFileMaximumMB=!TBOK_PAGEFILE_MAXIMUM_MB!"

if not defined PageFileInitialMB (
    call :LOG ERROR: The resolved page-file initial size is unavailable.
    goto :SERVICES
)
if not defined PageFileMaximumMB (
    call :LOG ERROR: The resolved page-file maximum size is unavailable.
    goto :SERVICES
)

call :LOG Target page-file sizes: Initial=!PageFileInitialMB! MB; Maximum=!PageFileMaximumMB! MB

  :: Reuse the consolidated page-file discovery result to avoid repeated CIM process launches.
  set "PageFileAutomatic=!TBOK_PAGEFILE_AUTO!"
  set "PageFileSettingCount=!TBOK_PAGEFILE_SET_COUNT!"
  set "PageFileActiveCount=!TBOK_PAGEFILE_USE_COUNT!"
  set "PageFileName=!TBOK_PAGEFILE_NAME!"
  set "PageFileCurrentInitialMB=!TBOK_PAGEFILE_INITIAL!"
  set "PageFileCurrentMaximumMB=!TBOK_PAGEFILE_MAXIMUM!"
  set "PageFileFreeMB=!TBOK_PAGEFILE_FREE_MB!"
  if "!PageFileAutomatic!"=="1" (set "PageFileAutomatic=True") else if "!PageFileAutomatic!"=="0" (set "PageFileAutomatic=False")
  if not defined PageFileSettingCount set "PageFileSettingCount=0"
  if not defined PageFileActiveCount set "PageFileActiveCount=0"
  call :LOG Automatic page-file management: !PageFileAutomatic!
  if !PageFileSettingCount! EQU 0 if !PageFileActiveCount! GTR 1 (
      call :LOG Multiple automatically managed page files were found.
      call :LOG Their locations and settings were left unchanged.
      goto :SERVICES
  )
  if not defined PageFileName (
      call :LOG ERROR: A page-file location could not be determined.
      call :LOG Page-file settings were left unchanged.
      goto :SERVICES
  )
  call :LOG Selected page-file location: !PageFileName!
  if !PageFileSettingCount! GTR 0 call :LOG Current sizes: Initial=!PageFileCurrentInitialMB! MB; Maximum=!PageFileCurrentMaximumMB! MB
if not defined PageFileFreeMB (
    set "TBOK_PAGEFILE_NAME="
    call :LOG WARNING: DISK SPACE: Free space on the selected page-file drive could not be determined; page-file settings were preserved.
    call :LOG Page-file settings were left unchanged.
    goto :SERVICES
)

:: Only the additional growth requires new free space.
set /a "PageFileGrowthMB=PageFileMaximumMB-PageFileCurrentMaximumMB"

if !PageFileGrowthMB! LSS 0 set "PageFileGrowthMB=0"

set /a "PageFileRequiredMB=PageFileGrowthMB+1024"

call :LOG Available drive space: !PageFileFreeMB! MB
call :LOG Required additional space including reserve: !PageFileRequiredMB! MB

if !PageFileFreeMB! LSS !PageFileRequiredMB! (
    set /a "PageFileShortfallMB=PageFileRequiredMB-PageFileFreeMB"
    call :LOG WARNING: DISK SPACE: Page-file resize was skipped because the selected drive has !PageFileFreeMB! MB free but !PageFileRequiredMB! MB is required including the 1024 MB reserve.
    call :LOG WARNING: DISK SPACE: Free an additional !PageFileShortfallMB! MB or select a larger page-file drive, then rerun Optimize.
    call :LOG WARNING: Page-file settings were preserved. Insufficient disk space is an environmental warning and does not fail Optimize.
    set "TBOK_DISK_SPACE_WARNING=1"
    set "TBOK_PAGEFILE_NAME="
    goto :SERVICES
)

:: Export simple values for the short configuration commands.
set "TBOK_PAGEFILE_INITIAL=!PageFileInitialMB!"
set "TBOK_PAGEFILE_MAXIMUM=!PageFileMaximumMB!"

if !PageFileSettingCount! GTR 0 goto :UpdateExistingPageFile
goto :CreateExplicitPageFile

:UpdateExistingPageFile
if "!PageFileCurrentInitialMB!"=="!PageFileInitialMB!" if "!PageFileCurrentMaximumMB!"=="!PageFileMaximumMB!" (
    call :LOG The page file is already configured correctly.
    set "PageFileRC=0"
    goto :PageFileComplete
)
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$name=$env:TBOK_PAGEFILE_NAME;$initial=[uint32]$env:TBOK_PAGEFILE_INITIAL;$maximum=[uint32]$env:TBOK_PAGEFILE_MAXIMUM;try{$p=Get-CimInstance Win32_PageFileSetting -ErrorAction Stop|Where-Object{$_.Name -ieq $name}|Select-Object -First 1;if(-not $p){throw 'The existing page-file setting was not found.'};Set-CimInstance -InputObject $p -Property @{InitialSize=$initial;MaximumSize=$maximum} -ErrorAction Stop|Out-Null;$v=Get-CimInstance Win32_PageFileSetting -ErrorAction Stop|Where-Object{$_.Name -ieq $name}|Select-Object -First 1;if(-not $v -or [uint32]$v.InitialSize -ne $initial -or [uint32]$v.MaximumSize -ne $maximum){throw 'Page-file size verification failed.'};exit 0}catch{Write-Output ('ERROR: '+$_.Exception.Message);exit 1}" >>"%LOGFILE%" 2>&1
set "PageFileRC=!ERRORLEVEL!"
if "!PageFileRC!"=="0" (
    call :Status "      Page-file sizes were updated. A restart is required."
    set "TBOK_RESTART_RECOMMENDED=1"
)
goto :PageFileComplete

:CreateExplicitPageFile
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$name=$env:TBOK_PAGEFILE_NAME;$initial=[uint32]$env:TBOK_PAGEFILE_INITIAL;$maximum=[uint32]$env:TBOK_PAGEFILE_MAXIMUM;$c=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop;$was=[bool]$c.AutomaticManagedPagefile;try{if($was){Set-CimInstance -InputObject $c -Property @{AutomaticManagedPagefile=$false} -ErrorAction Stop|Out-Null};$p=Get-CimInstance Win32_PageFileSetting -ErrorAction Stop|Where-Object{$_.Name -ieq $name}|Select-Object -First 1;if($p){Set-CimInstance -InputObject $p -Property @{InitialSize=$initial;MaximumSize=$maximum} -ErrorAction Stop|Out-Null}else{New-CimInstance Win32_PageFileSetting -Property @{Name=$name;InitialSize=$initial;MaximumSize=$maximum} -ErrorAction Stop|Out-Null};$v=Get-CimInstance Win32_PageFileSetting -ErrorAction Stop|Where-Object{$_.Name -ieq $name}|Select-Object -First 1;if(-not $v -or [uint32]$v.InitialSize -ne $initial -or [uint32]$v.MaximumSize -ne $maximum){throw 'Explicit page-file verification failed.'};exit 0}catch{if($was){$r=Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue;if($r){Set-CimInstance -InputObject $r -Property @{AutomaticManagedPagefile=$true} -ErrorAction SilentlyContinue|Out-Null}};Write-Output ('ERROR: '+$_.Exception.Message);exit 1}" >>"%LOGFILE%" 2>&1
set "PageFileRC=!ERRORLEVEL!"
if "!PageFileRC!"=="0" (
    call :Status "      The page-file setting was updated. A restart is required."
    set "TBOK_RESTART_RECOMMENDED=1"
)

:PageFileComplete
set "TBOK_PAGEFILE_NAME="
set "TBOK_PAGEFILE_INITIAL="
set "TBOK_PAGEFILE_MAXIMUM="
if "!PageFileRC!"=="0" (
    call :LOG Virtual-memory configuration completed successfully.
) else (
    call :LOG ERROR: Virtual-memory configuration failed with exit code !PageFileRC!.
    set "TBOK_SYSTEMTWEAKS_FAILED=1"
)

:SERVICES
call :Status "[07/17] Applying service startup policy..."
::Configure Windows system services to an optimized state
:svcHostThresholdStart
call :LOG Attempting to set Modern SvHost split process grouping behaviour according to currently installed RAM
call :LOG This changes the svhost process grouping to slightly reduce RAM overhead by encouraging grouping
call :LOG Microsoft documents that systems above the applicable threshold separate eligible services
call :LOG Microsoft also notes that some services remain grouped regardless
call :LOG The threshold is capped at 4294967295 KB, the largest DWORD value, which covers about 4 TB of RAM
::Grouping reduces the number of svchost.exe processes; the same services still run
set "MemoryKB=!TBOK_MEMORY_KB!"
set "SvcHostThresholdKB="
if not defined MemoryKB (
    call :LOG WARNING: Unable to determine installed RAM. SvcHostSplitThresholdInKB was not changed.
    goto :SvcHostThresholdComplete
)
call :LOG Installed RAM: !MemoryKB! KB
set "TBOK_SVCHOST_MEMORY_KB=!MemoryKB!"
for /f "usebackq delims=" %%A in (`powershell.exe -NoLogo -NoProfile -NonInteractive -Command "$n=[uint64]$env:TBOK_SVCHOST_MEMORY_KB+262144;if($n -gt 4294967295){$n=4294967295};[uint64]$n" 2^>nul`) do (
    set "SvcHostThresholdKB=%%A"
)
set "TBOK_SVCHOST_MEMORY_KB="
if not defined SvcHostThresholdKB (
    call :LOG ERROR: Could not calculate SvcHostSplitThresholdInKB.
    goto :SvcHostThresholdComplete
)
call :SetRequiredControlSetValue "Control" "SvcHostSplitThresholdInKB" "REG_DWORD" "!SvcHostThresholdKB!" "SvcHostSplitThresholdInKB"
:svcHostThresholdComplete

:windowsservicedisable


call :LOG Setting Windows Services to Optimized State

call :LOG **********************************************************
call :LOG              Starting Services Optimizations
call :LOG **********************************************************

call :DetectEnterpriseSKU
call :LOG Disabling services that are not used or should be disabled
::deprecated means service not in current versions of windows 10 or 11pro-ent-ltsc
::deprecated call :SetServiceStartup AJRouter disabled
call :SetServiceStartup AppVClient disabled
call :SetServiceStartup NetTcpPortSharing disabled
call :SetServiceStartup DialogBlockingService disabled
if /I not "!TBOK_WINDOWS_INSIDER_STATE!"=="NotActive" (
    call :LOG NOTICE: DiagTrack is left unchanged to preserve Windows Insider and preview-build servicing prerequisites.
) else if "!TBOK_DOMAIN_JOINED!"=="1" (
    call :LOG NOTICE: Domain or Microsoft Entra ID joined PC detected. DiagTrack is left unchanged for the organization to manage.
) else (
    call :SetServiceStartup DiagTrack disabled
)
call :SetServiceStartup UevAgentService disabled
call :LOG NOTICE: ssh-agent startup is left unchanged to preserve SSH key and developer workflows.

call :LOG Applying the resolved SysMain service policy
:: All resolved RAM and storage profiles require SysMain Automatic.
:: ConfigureMemoryFeatures has already ensured SysMain is Running before
:: applying the MMAgent Memory Compression and Page Combining settings.
call :LOG Installed RAM: !TBOK_MEMORY_MB! MB
call :LOG Storage profile: !TBOK_DRIVETYPE!
call :LOG Low-memory policy: !TBOK_LOW_MEMORY_POLICY!
call :LOG SysMain target mode: !TBOK_SYSMAIN_MODE!

if /I "!TBOK_SYSMAIN_MODE!"=="auto" (
    call :LOG Keeping SysMain Automatic according to the resolved system policy.
    call :SetServiceStartup SysMain auto
) else (
    call :LOG WARNING: No valid SysMain target was resolved. SysMain startup mode was left unchanged.
)


call :LOG Done with services to disable

:windowsservicedemand
call :LOG Setting non-critical Windows services to manual startup
call :LOG They still function when needed but are not auto running on startup
call :LOG Many of these are manual by default anyway -FYI
call :LOG Some of this process is just to restore that behaviour in case something changed them
call :SetServiceStartup ALG demand
call :SetServiceStartup AppMgmt demand
call :SetServiceStartup AppReadiness demand
call :SetServiceStartup Appinfo demand
call :SetServiceStartup AssignedAccessManagerSvc demand
call :SetServiceStartup AxInstSV demand
call :SetServiceStartup BDESVC demand
call :SetServiceStartup BTAGService demand
call :SetServiceStartup bthserv demand
call :SetServiceStartup CertPropSvc demand
call :SetServiceStartup cloudidsvc demand
call :SetServiceStartup COMSysApp demand
call :SetServiceStartup CscService demand
call :SetServiceStartup DcpSvc demand
call :SetServiceStartup dcsvc demand
call :SetServiceStartup defragsvc demand
call :SetServiceStartup DevQueryBroker demand
call :SetServiceStartup DeviceAssociationService demand
if /I "!CHASSISTYPE!"=="Laptop" (
    call :SetServiceStartup DeviceInstall auto
) else (
    call :SetServiceStartup DeviceInstall demand
)
call :SetServiceStartup diagnosticshub.standardcollector.service demand
call :SetServiceStartup diagsvc demand
call :SetServiceStartup DisplayEnhancementService demand
call :SetServiceStartup DmEnrollmentSvc demand
call :SetServiceStartup dmwappushservice demand
call :SetServiceStartup dot3svc demand
call :SetServiceStartup fdPHost demand
call :SetServiceStartup fhsvc demand
call :SetServiceStartup hidserv demand
call :SetServiceStartup icssvc demand
call :SetServiceStartup EapHost demand
call :SetServiceStartup edgeupdate demand
call :SetServiceStartup edgeupdatem demand
call :SetServiceStartup EFS demand
call :SetServiceStartup FDResPub demand
call :SetServiceStartup Fax demand
call :SetServiceStartup FrameServer demand
call :SetServiceStartup FrameServerMonitor demand
call :SetServiceStartup GraphicsPerfSvc demand
call :SetServiceStartup HvHost demand
call :SetServiceStartup IEEtwCollectorService demand
call :SetServiceStartup IpxlatCfgSvc demand
call :SetServiceStartup lfsvc demand
call :SetServiceStartup lltdsvc demand
call :SetServiceStartup lmhosts demand
call :SetServiceStartup LxpSvc demand
call :SetServiceStartup McpManagementService demand
call :SetServiceStartup MicrosoftEdgeElevationService demand
call :SetServiceStartup MixedRealityOpenXRSvc demand
call :SetServiceStartup MSDTC demand
call :SetServiceStartup MsKeyboardFilter demand
call :SetServiceStartup MSiSCSI demand
call :SetServiceStartup NaturalAuthentication demand
call :SetServiceStartup NcaSvc demand
call :SetServiceStartup NcbService demand
call :SetServiceStartup NcdAutoSetup demand
call :SetServiceStartup NetSetupSvc demand
call :SetServiceStartup Netman demand
call :SetServiceStartup p2pimsvc demand
call :SetServiceStartup p2psvc demand
call :SetServiceStartup PcaSvc demand
call :SetServiceStartup PeerDistSvc demand
call :SetServiceStartup perceptionsimulation demand
call :SetServiceStartup PerfHost demand
call :SetServiceStartup PhoneSvc demand
call :SetServiceStartup pla demand
call :SetServiceStartup PlugPlay demand
call :SetServiceStartup PNRPAutoReg demand
call :SetServiceStartup PNRPsvc demand
call :SetServiceStartup PolicyAgent demand
call :SetServiceStartup PrintNotify demand
call :SetServiceStartup PushToInstall demand
call :SetServiceStartup QWAVE demand
call :SetServiceStartup RasAuto demand
call :SetServiceStartup RasMan demand
call :SetServiceStartup RetailDemo demand
call :SetServiceStartup RmSvc demand
call :SetServiceStartup RpcLocator demand
call :SetServiceStartup SCPolicySvc demand
call :SetServiceStartup ScDeviceEnum demand
call :SetServiceStartup SCardSvr demand
call :SetServiceStartup SDRSVC demand
call :SetServiceStartup seclogon demand
call :SetServiceStartup SEMgrSvc demand
call :SetServiceStartup SensorDataService demand
call :SetServiceStartup SensorService demand
call :SetServiceStartup SensrSvc demand
call :SetServiceStartup SharedAccess demand
call :SetServiceStartup SharedRealitySvc demand
call :SetServiceStartup shpamsvc demand
call :SetServiceStartup SmsRouter demand
call :SetServiceStartup smphost demand
call :SetServiceStartup SNMPTrap demand
call :SetServiceStartup spectrum demand
call :SetServiceStartup SstpSvc demand
call :SetServiceStartup SSDPSRV demand
call :SetServiceStartup StiSvc demand
call :SetServiceStartup StorSvc demand
call :SetServiceStartup svsvc demand
call :SetServiceStartup swprv demand
call :SetServiceStartup TabletInputService demand
call :SetServiceStartup TapiSrv demand
call :SetServiceStartup TieringEngineService demand
call :SetServiceStartup TimeBroker demand
call :SetServiceStartup TroubleshootingSvc demand
call :SetServiceStartup tzautoupdate demand
call :SetServiceStartup UI0Detect demand
call :SetServiceStartup upnphost demand
call :SetServiceStartup VacSvc demand
call :SetServiceStartup vds demand
call :SetServiceStartup vmicguestinterface demand
call :SetServiceStartup vmicheartbeat demand
call :SetServiceStartup vmickvpexchange demand
call :SetServiceStartup vmicshutdown demand
call :SetServiceStartup vmictimesync demand
call :SetServiceStartup vmicvmsession demand
call :SetServiceStartup vmicvss demand
call :SetServiceStartup VSS demand
call :SetServiceStartup WalletService demand
call :SetServiceStartup wbengine demand
call :SetServiceStartup WcsPlugInService demand
call :SetServiceStartup wcncsvc demand
call :SetServiceStartup WdiServiceHost demand
call :SetServiceStartup WdiSystemHost demand
call :SetServiceStartup WebClient demand
call :SetServiceStartup Wecsvc demand
call :SetServiceStartup wercplsupport demand
call :SetServiceStartup WEPHOSTSVC demand
call :SetServiceStartup WerSvc demand
call :SetServiceStartup WFDSConMgrSvc demand
call :SetServiceStartup WiaRpc demand
call :SetServiceStartup wisvc demand
call :SetServiceStartup wlidsvc demand
call :SetServiceStartup wlpasvc demand
call :SetServiceStartup wmiApSrv demand
call :SetServiceStartup WMPNetworkSvc demand
call :SetServiceStartup WManSvc demand
call :SetServiceStartup WPDBusEnum demand
call :SetServiceStartup WpcMonSvc demand
call :SetServiceStartup workfolderssvc demand
call :SetServiceStartup wuauserv demand
call :SetServiceStartup XblAuthManager demand
call :SetServiceStartup XblGameSave demand
call :SetServiceStartup XboxGipSvc demand
call :SetServiceStartup XboxNetApiSvc demand
::protectedCOREservice call :SetServiceStartup AppIDSvc demand
::ignored call :SetServiceStartup BcastDVRUserService_* demand
::ignored call :SetServiceStartup BluetoothUserService_* demand
::deprecated call :SetServiceStartup 'Browser' demand
::ignored call :SetServiceStartup CaptureService_* demand
::ignored call :SetServiceStartup cbdhsvc_* demand
::deprecated call :SetServiceStartup CDPSvc demand
::protectedCOREservice call :SetServiceStartup ClipSVC demand
::ignored call :SetServiceStartup ConsentUxUserSvc_* demand
::ignored call :SetServiceStartup CredentialEnrollmentManagerUserSvc_* demand
::ignored call :SetServiceStartup DeviceAssociationBroker_* demand
::ignored call :SetServiceStartup DevicePickerUserSvc_* demand
::ignored call :SetServiceStartup DevicesFlowUserSvc_* demand
::protectedCOREservice call :SetServiceStartup DoSvc demand
::protectedCOREservice call :SetServiceStartup embeddedmode demand
::protectedCOREservice call :SetServiceStartup EntAppSvc demand
::deprecated call :SetServiceStartup  HomeGroupListener demand
::deprecated call :SetServiceStartup  HomeGroupProvider demand
::omitforEnterprise IPsec and VPN call :SetServiceStartup IKEEXT demand
::ignored call :SetServiceStartup InstallService demand
::ignored call :SetServiceStartup LicenseManager demand
::ignored call :SetServiceStartup MessagingService_* demand
::protectedCOREservice call :SetServiceStartup msiserver demand
::ignored call :SetServiceStartup NPSMSvc_* demand
::protectedCOREservice call :SetServiceStartup NgcCtnrSvc demand
::protectedCOREservice call :SetServiceStartup NgcSvc demand
::omitforENTERPRISE call :SetServiceStartup NlaSvc demand
::omitforENTERPRISE call :SetServiceStartup netprofm demand
::ignored call :SetServiceStartup P9RdrService_* demand
::ignored call :SetServiceStartup PenService_* demand
::ignored call :SetServiceStartup PimIndexMaintenanceSvc_* demand
::ignored call :SetServiceStartup PrintWorkflowUserSvc_* demand
::omitforENTERPRISE RDP call :SetServiceStartup SessionEnv demand
::protectedCOREservice call :SetServiceStartup TimeBrokerSvc demand
::omitforENTERPRISE call :SetServiceStartup TokenBroker demand
::ignored call :SetServiceStartup UdkUserSvc_* demand
::omitforENTERPRISE RDP call :SetServiceStartup UmRdpService demand
::ignored call :SetServiceStartup UnistoreSvc_* demand
::ignored call :SetServiceStartup UserDataSvc_* demand
::omitforENTERPRISE call :SetServiceStartup UsoSvc demand
::omitforENTERPRISE RDP call :SetServiceStartup vmicrdv demand
::protectedCOREservice call :SetServiceStartup WdNisSvc demand
::protectedCOREservice call :SetServiceStartup WinHttpAutoProxySvc demand
::omitforENTERPRISE call :SetServiceStartup WinRM demand
::omitforENTERPRISE call :SetServiceStartup WpnService demand
::deprecated call :SetServiceStartup  WSService demand
call :LOG Done with manual services


:windowsserviceauto

call :LOG Ensuring required services are set to automatic State
call :LOG This is just in case you used a previous utility that set the services incorrectly
call :SetServiceStartup AudioEndpointBuilder auto
call :SetServiceStartup AudioSrv auto
call :SetServiceStartup BthHFSrv auto
call :SetServiceStartup CryptSvc auto
call :SetServiceStartup DPS auto
call :SetServiceStartup Dhcp auto
call :SetServiceStartup DispBrokerDesktopSvc auto
call :SetServiceStartup dusmsvc auto
call :SetServiceStartup EventLog auto
call :SetServiceStartup EventSystem auto
call :SetServiceStartup FontCache auto
call :SetServiceStartup iphlpsvc auto
call :SetServiceStartup LanmanServer auto
call :SetServiceStartup LanmanWorkstation auto
call :SetServiceStartup nsi auto
call :SetServiceStartup Power auto
call :SetServiceStartup ProfSvc auto
call :SetServiceStartup SENS auto
call :SetServiceStartup SamSs auto
call :SetServiceStartup ShellHWDetection auto
call :SetServiceStartup Spooler auto
call :SetServiceStartup Themes auto
call :SetServiceStartup tiledatamodelsvc auto
call :SetServiceStartup TrkWks auto
call :SetServiceStartup uhssvc auto
call :SetServiceStartup UserManager auto
call :SetServiceStartup W32Time auto
call :SetServiceStartup Wcmsvc auto
call :SetServiceStartup Winmgmt auto
call :SetServiceStartup WlanSvc auto
::protectedCOREservice call :SetServiceStartup BFE auto
::protectedCOREservice call :SetServiceStartup BrokerInfrastructure auto
::ignored call :SetServiceStartup CDPUserSvc_* auto
::protectedCOREservice call :SetServiceStartup CoreMessagingRegistrar auto
::protectedCOREservice call :SetServiceStartup DcomLaunch auto
::protectedCOREservice call :SetServiceStartup Dnscache auto
::protectedCOREservice call :SetServiceStartup gpsvc auto
::protectedCOREservice call :SetServiceStartup LSM auto
::protectedCOREservice call :SetServiceStartup MpsSvc auto
::ignored call :SetServiceStartup OneSyncSvc_* auto
::protectedCOREservice call :SetServiceStartup RpcEptMapper auto
::protectedCOREservice call :SetServiceStartup RpcSs auto
::omitforENTERPRISE call :SetServiceStartup RemoteAccess auto
::omitforENTERPRISE call :SetServiceStartup RemoteRegistry auto
::protectedCOREservice call :SetServiceStartup Schedule auto
::protectedCOREservice call :SetServiceStartup sppsvc auto
::protectedCOREservice call :SetServiceStartup SystemEventsBroker auto
::ignore due to possible conflict with third-party antivitus call :SetServiceStartup WinDefend auto
::ignored call :SetServiceStartup WpnUserService_* auto
call :LOG Auto services complete


:windowsservicedelayedauto
Call :LOG Changing less essential services to delayed-auto
call :SetServiceStartup BITS delayed-auto
call :SetServiceStartup WSearch delayed-auto
call :SetServiceStartup wudfsvc delayed-auto
::omit call :SetServiceStartup MapsBroker delayed-auto
::protectedCOREservice call :SetServiceStartup SecurityHealthService delayed-auto
::protectedCOREservice call :SetServiceStartup wscsvc delayed-auto


call :ApplyServiceStartupPlan
set "ServiceBatchRC=!ERRORLEVEL!"

if "!ServiceBatchRC!"=="0" (
    call :LOG Windows Services Changes Completed successfully.
) else (
    call :LOG WARNING: The service section completed with one or more failures.
    set "TBOK_SYSTEMTWEAKS_FAILED=1"
)



:machine-wide-registry
call :Status "[08/17] Applying machine-wide registry policy..."
call :LOG ********************************************************************************
call :LOG        Enabling System-wide Registry Improvements
call :LOG ********************************************************************************
call :LOG Applying resolved Windows Prefetch and PreLaunch policy

set "TBOK_PREFETCH_POLICY_CHANGED=0"
set "TBOK_PRELAUNCH_POLICY_CHANGED=0"
set "TBOK_SYSMAIN_REFRESH_RC="

if /I "!TBOK_PREFETCH_POLICY!"=="Unchanged" (
    call :LOG Windows EnablePrefetcher configuration was left unchanged.
) else (
    call :SetRequiredRegistryValue ^
        "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters" ^
        "EnablePrefetcher" ^
        "REG_DWORD" ^
        "!TBOK_PREFETCH_POLICY!" ^
        "Windows EnablePrefetcher"

    if errorlevel 1 (
        call :LOG ERROR: Windows EnablePrefetcher policy could not be applied.
        set "TBOK_SYSTEMTWEAKS_FAILED=1"
    ) else (
        set "TBOK_PREFETCH_POLICY_CHANGED=1"
    )
)

if /I "!TBOK_PRELAUNCH_POLICY!"=="Unchanged" (
    call :LOG Windows Application PreLaunch configuration was left unchanged.
) else (
    if "!TBOK_PRELAUNCH_POLICY!"=="0" (
        call :LOG Applying supported MMAgent Application PreLaunch policy; legacy EnableSuperfetch registry value is preserved.
        "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop';$before=Get-MMAgent -ErrorAction Stop;if($null-eq$before.ApplicationPreLaunch){exit 2};if($before.ApplicationPreLaunch){Disable-MMAgent -ApplicationPreLaunch -ErrorAction Stop};$after=Get-MMAgent -ErrorAction Stop;if($after.ApplicationPreLaunch -eq $false){exit 0};exit 1" >>"!LOGFILE!" 2>&1
        set "TBOK_PRELAUNCH_EFFECTIVE_RC=!ERRORLEVEL!"
        if "!TBOK_PRELAUNCH_EFFECTIVE_RC!"=="2" (
            call :LOG WARNING: Application PreLaunch state is unavailable; no legacy registry fallback was attempted.
        ) else if not "!TBOK_PRELAUNCH_EFFECTIVE_RC!"=="0" (
            call :LOG ERROR: Supported Application PreLaunch configuration or verification failed.
            set "TBOK_SYSTEMTWEAKS_FAILED=1"
        ) else (
            call :LOG Application PreLaunch is disabled according to Get-MMAgent.
        )
    ) else (
        call :LOG NOTICE: No supported MMAgent mapping for the requested nonzero legacy Application PreLaunch policy; setting preserved.
    )
)

:: Attempt an immediate effective-state refresh only when TBOK applied one
:: or both persistent PrefetchParameters policy targets.
if "!TBOK_PREFETCH_POLICY_CHANGED!"=="1" goto :RefreshSysMainForPrefetchPolicy
goto :VerifyPrefetchPolicyAfterRefresh

:RefreshSysMainForPrefetchPolicy
call :LOG Refreshing SysMain after applying the PrefetchParameters policy...

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" ^
    -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "try {" ^
    "    $service=Get-Service -Name 'SysMain' -ErrorAction Stop;" ^
    "    if($service.Status -ne 'Running') {" ^
    "        Write-Output ('SysMain was not restarted because its state is ' + $service.Status + '.');" ^
    "        exit 2;" ^
    "    };" ^
    "    Restart-Service -Name 'SysMain' -Force -ErrorAction Stop;" ^
    "    $service=Get-Service -Name 'SysMain' -ErrorAction Stop;" ^
    "    $service.WaitForStatus('Running',(New-TimeSpan -Seconds 30));" ^
    "    $service=Get-Service -Name 'SysMain' -ErrorAction Stop;" ^
    "    if($service.Status -ne 'Running') {" ^
    "        throw 'SysMain did not return to the Running state.';" ^
    "    };" ^
    "    Start-Sleep -Seconds 2;" ^
    "    Write-Output 'SysMain restarted successfully.';" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"!LOGFILE!" 2>&1

set "TBOK_SYSMAIN_REFRESH_RC=!ERRORLEVEL!"

if "!TBOK_SYSMAIN_REFRESH_RC!"=="0" (
    call :LOG SysMain was restarted to refresh the effective Prefetch and Application PreLaunch state.
) else if "!TBOK_SYSMAIN_REFRESH_RC!"=="2" (
    call :LOG NOTICE: SysMain was not running, so TBOK did not start it solely to refresh the effective state.
) else (
    call :LOG WARNING: SysMain could not be restarted after applying the PrefetchParameters policy.
    call :LOG WARNING: Persistent registry verification will continue; effective-state verification may require a Windows restart.
)

:VerifyPrefetchPolicyAfterRefresh
call :VerifyResolvedPrefetchPolicy
set "PrefetchVerificationRC=!ERRORLEVEL!"

set "TBOK_PREFETCH_POLICY_CHANGED="
set "TBOK_PRELAUNCH_POLICY_CHANGED="
set "TBOK_SYSMAIN_REFRESH_RC="

if "!PrefetchVerificationRC!"=="1" (
    call :LOG WARNING: Windows Prefetch and PreLaunch verification found a persistent mismatch.
    call :LOG NOTICE: Continuing with the remaining optimization stages.
) else if "!PrefetchVerificationRC!"=="2" (
    call :LOG WARNING: Windows Prefetch and PreLaunch verification is incomplete on this Windows build.
    call :LOG NOTICE: Continuing with the remaining optimization stages.
)

call :Status "      Auditing network performance settings..."
call :LOG Performing measured network configuration audit.
call :AssessAndRepairNetworkPerformance
set "NetworkPerformanceRC=!ERRORLEVEL!"

if not "!NetworkPerformanceRC!"=="0" (
    call :LOG WARNING: Network optimization continued without completing every measured correction.
)

call :LOG Optimize system responsiveness - 10 is optimal - setting to 0 actually clamps it to 20 - Microsoft Docs
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "SystemResponsiveness" "REG_DWORD" "10" "SystemResponsiveness"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Resetting WaitToKillServiceTimeout to the Windows default of 5000 ms - undoes shorter values set by other tools
call :SetRequiredControlSetValue "Control" "WaitToKillServiceTimeout" "REG_SZ" "5000" "WaitToKillServiceTimeout"

call :LOG Enabling long file system path support -why is this disabled by default Microsoft
call :SetRequiredControlSetValue "Control\FileSystem" "LongPathsEnabled" "REG_DWORD" "1" "LongPathsEnabled"

call :LOG Disabling the setting allowing hardware to install whatever software addon - LG Monitor McAffee Incident
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\Device Metadata" "PreventDeviceMetadataFromNetwork" "REG_DWORD" "1" "PreventDeviceMetadataFromNetwork"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disable Webview dependency for Search - breaks nothing - puts search back into classic mode
call :SetRequiredControlSetValue "Control\FeatureManagement\Overrides\8\1694661260" "EnabledState" "REG_DWORD" "1" "Search WebView override EnabledState"
call :SetRequiredControlSetValue "Control\FeatureManagement\Overrides\8\1694661260" "EnabledStateOptions" "REG_DWORD" "0" "Search WebView override EnabledStateOptions"
call :SetRequiredControlSetValue "Control\FeatureManagement\Overrides\8\1694661260" "Variant" "REG_DWORD" "0" "Search WebView override Variant"
call :SetRequiredControlSetValue "Control\FeatureManagement\Overrides\8\1694661260" "VariantPayload" "REG_DWORD" "0" "Search WebView override VariantPayload"
call :SetRequiredControlSetValue "Control\FeatureManagement\Overrides\8\1694661260" "VariantPayloadKind" "REG_DWORD" "0" "Search WebView override VariantPayloadKind"

::Control OOBE experience for new users or major updates-testing needed to confirm but it is documented
call :LOG Disable privacy settings experience at first OOBE logon
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "DisablePrivacyExperience" "REG_DWORD" "1" "OOBE policy DisablePrivacyExperience"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
:: Fix15: read only during Windows setup; no effect afterwards.
::call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "BypassNRO" "REG_DWORD" "1" "BypassNRO policy"
::if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
:: Fix15: read only during Windows setup; no effect afterwards.
::call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "SkipMachineOOBE" "REG_DWORD" "1" "SkipMachineOOBE"
::if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
:: Fix15: read only during Windows setup; no effect afterwards.
::call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "DisableVoice" "REG_DWORD" "1" "DisableVoice"
::if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
:: Fix15: read only during Windows setup; no effect afterwards.
::call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "PrivacyConsentStatus" "REG_DWORD" "1" "PrivacyConsentStatus"
::if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
:: Fix15: read only during Windows setup; no effect afterwards.
::call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "Protectyourpc" "REG_DWORD" "3" "ProtectYourPC"
::if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
:: Fix15: read only during Windows setup; no effect afterwards.
::call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "HideEULAPage" "REG_DWORD" "1" "HideEULAPage"
::if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Restore the lock screen now that personalized ads are removed.
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" "NoLockScreen" "REG_DWORD" "0" "NoLockScreen"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disabling Windows Platform Binary Table that allows vendors to execute programs at boot
call :SetRequiredControlSetValue "Control\Session Manager" "DisableWpbtExecution" "REG_DWORD" "1" "DisableWpbtExecution"

call :LOG Leaving the WPBT firmware resource untouched to preserve OEM boot utilities.

call :LOG Fix Network Data Usage Graph not working
call :SetRequiredControlSetValue "Services\Ndu" "Start" "REG_DWORD" "2" "Ndu service startup mode"

call :LOG Limiting Microsoft Defender scan CPU usage during scheduled and manual scans only - realtime protection is unaffected.
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Scan" "ScanAvgCPULoadFactor" "REG_DWORD" "25" "Defender ScanAvgCPULoadFactor"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Configuring Storage Sense for automatic disk cleanup in low disk space conditions
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "AllowStorageSenseGlobal" "REG_DWORD" "1" "AllowStorageSenseGlobal"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "AllowStorageSenseTemporaryFilesCleanup" "REG_DWORD" "1" "AllowStorageSenseTemporaryFilesCleanup"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "ConfigStorageSenseGlobalCadence" "REG_DWORD" "0" "Storage Sense cadence"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "ConfigStorageSenseRecycleBinCleanupThreshold" "REG_DWORD" "30" "Recycle Bin cleanup threshold"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
::call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "ConfigStorageSenseGlobalCadence" "REG_DWORD" "30" "Storage Sense monthly cadence"
call :LOG Storage Sense enabled with temporary-file cleanup when disk space is low.

:systemtelemetry
call :Status "[09/17] Applying telemetry and diagnostic policy..."
if /I not "!TBOK_WINDOWS_INSIDER_STATE!"=="NotActive" (
    call :LOG NOTICE: Windows Insider protection is active. Diagnostic-data policy, DiagTrack service, and Diagtrack-Listener changes are omitted.
    goto :systemtelemetrycomplete
)
if not defined TBOK_DOMAIN_JOINED call :DetectEnterpriseSKU
if "!TBOK_DOMAIN_JOINED!"=="1" (
    call :LOG NOTICE: Domain or Microsoft Entra ID joined PC detected. Telemetry services and policies are left unchanged for the organization to manage.
    goto :systemtelemetrycomplete
)
REM AllowTelemetry 0 is the Security level. Windows applies it on Enterprise, Education
REM and Server. Home and Pro have no lower level than Required, so Windows applies 0
REM there as 1 - Required. No other supported setting turns diagnostic data off on Home or Pro.
if "!TBOK_SKU_ENTERPRISE!"=="1" (call :LOG Diagnostic data level target: Security - 0.) else (call :LOG Diagnostic data level target: 0. Windows applies Required - 1 - on Home and Pro, the lowest level those editions support.)
call :LOG Disabling Windows System Telemetry Data Collection through Registry
call :LOG Turning off telemetry data collection Local Machine
call :SetRequiredControlSetValue "Control\WMI\AutoLogger\Diagtrack-Listener" "Start" "REG_DWORD" "0" "Diagtrack-Listener AutoLogger startup mode"
call :SetRequiredControlSetValue "Services\DiagTrack" "Start" "REG_DWORD" "4" "DiagTrack service startup mode"
REM Fix15: Desktop Analytics was retired in November 2022; this policy has no effect on any Windows build.
REM call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "AllowDesktopAnalyticsProcessing" "REG_DWORD" "0" "AllowDesktopAnalyticsProcessing"
REM if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" "REG_DWORD" "0" "DataCollection policy AllowTelemetry"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Wow6432Node\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" "REG_DWORD" "0" "Wow6432Node DataCollection policy AllowTelemetry"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" "AllowTelemetry" "REG_DWORD" "0" "CurrentVersion DataCollection AllowTelemetry"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "DoNotShowFeedbackNotifications" "REG_DWORD" "1" "DoNotShowFeedbackNotifications"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "DiagTrack" "REG_DWORD" "0" "DiagTrack"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "LimitEnhancedDiagnosticDataWindowsAnalytics" "REG_DWORD" "1" "LimitEnhancedDiagnosticDataWindowsAnalytics"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo" "DisabledByGroupPolicy" "REG_DWORD" "1" "DisabledByGroupPolicy"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

:systemtelemetrycomplete

call :LOG Disabling Windows Error Reporting through its independent machine setting
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting" "Disabled" "REG_DWORD" "1" "Disable Error Reporting"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disabling Windows Updated DeliveryOptimization network bandwidth use through Registry
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config" "DODownloadMode" "REG_DWORD" "0" "Current Version Delivery Optimization Config DODownloadMode"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

if not defined TBOK_DOMAIN_JOINED call :DetectEnterpriseSKU
if "!TBOK_DOMAIN_JOINED!"=="1" (
    call :LOG NOTICE: Domain or Microsoft Entra ID joined PC: the Delivery Optimization policy is left to the organization.
) else (
    call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" "DODownloadMode" "REG_DWORD" "0" "Delivery Optimization policy DODownloadMode"
    if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
)

call :LOG Disabling Windows Feeds through machine policy
call :EnsureRegistryKey "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds" "Windows Feeds policy key"
call :SetRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds" "EnableFeeds" "REG_DWORD" "0" "Machine policy EnableFeeds"
REM Fix20: Widgets policy keeps Widgets off even if a Store update reinstalls the package. Windows 11 only.
REM Fix21: managed PCs are left to the organization; elsewhere a blocked write is a warning only.
if %TBOK_OS_BUILD% GEQ 22000 (
    if "!TBOK_DOMAIN_JOINED!"=="1" (
        call :LOG NOTICE: Domain or Microsoft Entra ID joined PC: the Widgets policy is left to the organization.
    ) else (
        call :LOG Turning off Widgets through machine policy - Windows 11
        call :SetRegistryValueWarningOnly "HKLM\SOFTWARE\Policies\Microsoft\Dsh" "AllowNewsAndInterests" "REG_DWORD" "0" "Widgets policy AllowNewsAndInterests"
    )
)

:EdgeTweaks
call :Status "[10/17] Applying Microsoft Edge policy..."
call :LOG Disabling MS Edge Automatic Background Startup
call :LOG Disable Edge so-called start boost - Edge runs on startup even if you dont use it
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Edge" "StartupBoostEnabled" "REG_DWORD" "0" "StartupBoostEnabled"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Enabling Edge Efficiency Mode to save resources (is not enabled by default on desktops)
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Edge" "EfficiencyModeEnabled" "REG_DWORD" "1" "Edge Efficiency Mode Enabled"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Enable Edge Sleeping tabs when they are idle
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Edge" "SleepingTabsEnabled" "REG_DWORD" "1" "Edge Sleeping Tabs"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Edge" "SleepingTabsTimeout" "REG_DWORD" "900" "Edge Sleeping Tabs Timeout"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disable MS Edge from running in the background after close
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Edge" "BackgroundModeEnabled" "REG_DWORD" "0" "BackgroundModeEnabled"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disable MS Edge exhaustive Edge first run experience
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Edge" "HideFirstRunExperience" "REG_DWORD" "1" "HideFirstRunExperience"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disabling MS Edge submit user feedback
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Edge" "UserFeedbackAllowed" "REG_DWORD" "0" "UserFeedbackAllowed"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disabling MS Edge shopping assistant ads
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Edge" "EdgeShoppingAssistantEnabled" "REG_DWORD" "0" "EdgeShoppingAssistantEnabled"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Enabling MS Edge PC gaming mode for lower CPU usage while Gaming
::While this serves to lower CPU resource usage for the browser - it also monitors everything running
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Edge" "GamerModeEnabled" "REG_DWORD" "1" "GamerModeEnabled"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disable MS Edge Sending Browser Usage DiagnosticData 0
call :SetRequiredRegistryValue "HKLM\Software\Policies\Microsoft\Edge" "DiagnosticData" "REG_DWORD" "0" "DiagnosticData"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Disabling Microsoft Recall from being enabled
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "AllowRecallEnablement" "REG_DWORD" "0" "AllowRecallEnablement"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Enabling verbose startup, shutdown, sign-in and sign-out status messages - Tools option 3 can turn this off
call :LOG replaces windows starting and shutting down messages with what its actually doing
call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "VerboseStatus" "REG_DWORD" "1" "VerboseStatus"

::call :LOG Wi-Fi Sense Disable affects devices autoconnecting - leaving enabled
::REG ADD "HKLM\software\microsoft\wcmsvc\wifinetworkmanager" /v wifisensecredshared /t REG_DWORD /d 0 /f >>"%LOGFILE%" 2>&1
::REG ADD "HKLM\software\microsoft\wcmsvc\wifinetworkmanager" /v wifisenseopen /t REG_DWORD /d 0 /f >>"%LOGFILE%" 2>&1

::call :LOG Disable WAP Push Message Routing Service - Found Required for Enterprise MDM - excluding
::REG ADD "HKLM\SYSTEM\CurrentControlSet\Services\dmwappushservice" /v start /t REG_DWORD /d 00000004 /f >>"%LOGFILE%" 2>&1

::call :LOG Disabling Windows Defender sample reporting - sends all scanned unknown files to Microsoft and has an unfixed known vulnerability
::Microsoft protected these keys from being modified in an update
::REG ADD "HKLM\software\microsoft\windows defender\spynet" /v spynetreporting /t REG_DWORD /d 0 /f >>"%LOGFILE%" 2>&1
::REG ADD "HKLM\software\microsoft\windows defender\spynet" /v submitsamplesconsent /t REG_DWORD /d 0 /f >>"%LOGFILE%" 2>&1

::Optional For system hardening only - Clear pagefile at shutdown
:: sometimes slows shutdown time removing sensitive memory remnants from pagefile.sys - rebuilds each boot
::REG ADD "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" /v ClearPageFileAtShutdown /t REG_DWORD /d 1 /f >>"%LOGFILE%" 2>&1

::call :LOG Disable GameDVR - not recommended on AMD X3d chips due to CCD cache routing
::REG ADD "HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR\AllowGameDVR /t REG_DWORD /d 0 /f >>"%LOGFILE%" 2>&1
::REG ADD "HKLM\SOFTWARE\Microsoft\PolicyManager\default\ApplicationManagement" /v AllowGameDVR /t REG_DWORD /d 0 /f >>"%LOGFILE%" 2>&1

::Disable Windows Code Integrity app control - SmartAPPControl
::REG ADD "HKLM\SYSTEM\CurrentControlSet\Control\CI\Policy" /v VerifiedAndReputablePolicyState /t REG_DWORD /d 0 /f >>"%LOGFILE%" 2>&1

::Allow RDP remote assistance - leave enabled for business use
::call :SetRequiredRegistryValue "HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance" "fAllowToGetHelp" "REG_DWORD" "0" "for %BASE%"


:DEBLOAT
call :Status "[11/17] Processing nonessential AppX packages..."
call :LOG System level registry tweaks completed


call :LOG **********************************************************
call :LOG               Time for some bloat removal
call :LOG **********************************************************

call :Status "      Building AppX package inventories..."
call :LOG Building installed and provisioned AppX inventories concurrently...
call :BuildAppxInventoriesParallel
set "ProvisionedInventoryRC=!ERRORLEVEL!"

if not "!ProvisionedInventoryRC!"=="0" (
    call :LOG WARNING: Provisioned AppX inventory could not be created.
    call :LOG Provisioned-package processing will fall back to direct queries.
) else (
    call :LOG Provisioned AppX inventory created successfully.
)

call :LOG Disabling Windows Recall snapshot data analysis through policy
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableAIDataAnalysis" "REG_DWORD" "1" "DisableAIDataAnalysis"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
REM Fix20: Click to Do and the Settings agent exist only on Copilot+ PCs running 24H2 or later.
REM Managed PCs are left to the organization. Microsoft 365 Copilot is not affected.
set "TBOK_AI_GATE=0"
if %TBOK_OS_BUILD% GEQ 26100 call :DetectNpu
if %TBOK_OS_BUILD% GEQ 26100 if "!TBOK_HAS_NPU!"=="1" if not "!TBOK_DOMAIN_JOINED!"=="1" set "TBOK_AI_GATE=1"
if "!TBOK_AI_GATE!"=="1" (
    call :LOG Turning off Click to Do and the Settings agent - Copilot+ PC detected
    call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableClickToDo" "REG_DWORD" "1" "DisableClickToDo"
    if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
    call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableSettingsAgent" "REG_DWORD" "1" "DisableSettingsAgent"
    if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
) else (
    call :LOG Click to Do and Settings agent policies skipped - build !TBOK_OS_BUILD!, NPU !TBOK_HAS_NPU!, managed !TBOK_DOMAIN_JOINED!.
)
set "TBOK_AI_GATE="

call :LOG Remove and Disable Windows CoPilot -standard version NOT M365 CoPilot- machine wide
::Enable reg key that allows app to be disabled or uninstalled systemwide
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot" "TurnOffWindowsCopilot" "REG_DWORD" "1" "TurnOffWindowsCopilot"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :LOG Removing existing Microsoft Co-Pilot installed package
call :ProcessInstalledAppxPattern "*Microsoft.Copilot*" "Microsoft Copilot"

call :LOG Removing provisioned Microsoft Co-Pilot installed package
call :ProcessProvisionedAppxPattern "*Microsoft.Copilot*" "Microsoft Copilot"

call :LOG Configuring registry keys to prevent reinstallation through future updates. Does not affect M365 CoPilot
if %TBOK_OS_BUILD% GEQ 26100 (
    call :LOG Windows 11 24H2 or later: legacy Copilot sidebar keys are not used and were skipped.
    goto :CopilotLegacyKeysDone
)
call :SetRequiredRegistryValue "HKLM\SOFTWARE\Microsoft\Windows\Shell\Copilot" "IsCopilotAvailable" "REG_DWORD" "0" "IsCopilotAvailable"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :SetRequiredRegistryValue "HKLM\SOFTWARE\Microsoft\Windows\Shell\Copilot" "CopilotDisabledReason" "REG_SZ" "IsEnabledForGeographicRegionFailed" "CopilotDisabledReason"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :SetRequiredRegistryValue "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked" "{CB3B0003-8088-4EDE-8769-8B354AB2FF8C}" "REG_SZ" "1" "{CB3B0003-8088-4EDE-8769-8B354AB2FF8C}"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"

call :SetRequiredRegistryValue "HKLM\SOFTWARE\Microsoft\Windows\Shell\Copilot\BingChat" "IsUserEligible" "REG_DWORD" "0" "IsUserEligible"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
:CopilotLegacyKeysDone


call :LOG Removing Bing Search
call :LOG Removing installed Microsoft Bing Search packages...
call :ProcessInstalledAppxPattern "*Microsoft.BingSearch*" "Microsoft Bing Search"

call :LOG Removing provisioned Microsoft Bing Search packages...
call :ProcessProvisionedAppxPattern "*Microsoft.BingSearch*" "Microsoft Bing Search"

call :LOG Removing Taskbar Widgets that should have died with Vista because now they run an entire chromium browser process
call :LOG Stopping running Windows Widgets processes...

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $processes = @(Get-Process -Name '*Widget*' -ErrorAction SilentlyContinue);" ^
    "    if ($processes.Count -eq 0) {" ^
    "        Write-Output 'SKIPPED: No running Widgets processes found.';" ^
    "    } else {" ^
    "        $processes | Stop-Process -Force -ErrorAction Stop;" ^
    "        Write-Output ('SUCCESS: Stopped ' + $processes.Count + ' Widgets process(es).');" ^
    "    };" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Failed to stop Widgets processes: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

if errorlevel 1 (
    call :LOG WARNING: One or more Widgets processes could not be stopped.
)
call :LOG Removing installed Microsoft Widgets Platform Runtime packages...
call :ProcessInstalledAppxPattern "Microsoft.WidgetsPlatformRuntime" "Microsoft Widgets Platform Runtime"

call :LOG Removing provisioned Microsoft Widgets Platform Runtime packages...
call :ProcessProvisionedAppxPattern "*Microsoft.WidgetsPlatformRuntime*" "Microsoft Widgets Platform Runtime"

call :LOG Removing installed Microsoft WebExperience packages...
call :ProcessInstalledAppxPattern "MicrosoftWindows.Client.WebExperience" "Windows Web Experience"

call :LOG Removing provisioned Windows Web Experience packages...
call :ProcessProvisionedAppxPattern "*MicrosoftWindows.Client.WebExperience*" "Windows Web Experience"

:DeleteScheduledTasks
call :Status "[12/17] Applying scheduled-task policy..."
call :LOG **********************************************************
call :LOG           Removing Telemetry Scheduled Tasks
call :LOG **********************************************************
::==Remove wasteful Scheduled Tasks==
:officetelemetrytasks
call :LOG Disabling wasteful scheduled tasks
:: =======Disable Microsoft Office telemetry agent==========
call :LOG Disabling Microsoft Office 14-16 telemetry scheduled tasks -if found...

call :DisableTask "\Microsoft\Office\" "OfficeTelemetryAgent"
if errorlevel 1 call :LOG WARNING: Failed to disable OfficeTelemetryAgent.

call :DisableTask "\Microsoft\Office\" "OfficeTelemetryAgentFallBack"
if errorlevel 1 call :LOG WARNING: Failed to disable OfficeTelemetryAgentFallBack.

call :DisableTask "\Microsoft\Office\" "OfficeTelemetryAgentLogon"
if errorlevel 1 call :LOG WARNING: Failed to disable OfficeTelemetryAgentLogon.

call :DisableTask "\Microsoft\Office\" "OfficeTelemetryAgentFallBack2016"
if errorlevel 1 call :LOG WARNING: Failed to disable OfficeTelemetryAgentFallBack2016.

call :DisableTask "\Microsoft\Office\" "OfficeTelemetryAgentLogOn2016"
if errorlevel 1 call :LOG WARNING: Failed to disable OfficeTelemetryAgentLogOn2016.

:windowsTasks
call :LOG Disabling wasteful windows tasks
::customer experience improvement program tasks that run even if not joined in the program
call :DisableTask "\Microsoft\Windows\Application Experience\" "Microsoft Compatibility Appraiser"
if errorlevel 1 call :LOG WARNING: Failed to disable Microsoft Compatibility Appraiser.
::these next ones are ok because they download app compatibility information, not send
::call :DisableTask "Microsoft\Windows\Application Experience\" "ProgramDataUpdater"
::if errorlevel 1 call :LOG WARNING: Failed to disable ProgramDataUpdater.
::call :DisableTask "Microsoft\Windows\Application Experience\" "MareBackup"
::if errorlevel 1 call :LOG WARNING: Failed to disable MareBackup.
::*StartupAppTask below is useful because it notifies users when they have too many startup apps
::call :DisableTask "Microsoft\Windows\Application Experience\"  "StartupAppTask"
::if errorlevel 1 call :LOG WARNING: Failed to disable StartupAppTask.
::pcaPatchDbTask below updates the local database of what apps need to run in compatibility mode
::call :DisableTask "Microsoft\Windows\Application Experience\" "PcaPatchDbTask"
::if errorlevel 1 call :LOG WARNING: Failed to disable PcaPatchDbTask.
call :DisableTask "\Microsoft\Windows\Autochk\" "Proxy"
if errorlevel 1 call :LOG WARNING: Failed to disable Proxy.
call :DisableTask "\Microsoft\Windows\Customer Experience Improvement Program\" "Consolidator"
if errorlevel 1 call :LOG WARNING: Failed to disable Consolidator.
call :DisableTask "\Microsoft\Windows\Customer Experience Improvement Program\" "UsbCeip"
if errorlevel 1 call :LOG WARNING: Failed to disable UsbCeip.
call :DisableTask "\Microsoft\Windows\DiskDiagnostic\" "Microsoft-Windows-DiskDiagnosticDataCollector"
if errorlevel 1 call :LOG WARNING: Failed to disable Microsoft-Windows-DiskDiagnosticDataCollector.

::Microsoft Windows Feedback application background application collector
call :DisableTask "\Microsoft\Windows\Feedback\Siuf\" "DmClient"
if errorlevel 1 call :LOG WARNING: Failed to disable DmClient.
call :DisableTask "\Microsoft\Windows\Feedback\Siuf\" "DmClientOnScenarioDownload"
if errorlevel 1 call :LOG WARNING: Failed to disable DmClientOnScenarioDownload.

::Microsoft MAPS download task -runs hourly to update offline maps but found it runs even if you never use maps
call :DisableTask "\Microsoft\Windows\Maps\" "MapsUpdateTask"
if errorlevel 1 call :LOG WARNING: Failed to disable MapsUpdateTask.

::Windows Error reporting upload - runs at startup and ran again consistently 31 times per day on average
call :DisableTask "\Microsoft\Windows\Windows Error Reporting\" "QueueReporting"
if errorlevel 1 call :LOG WARNING: Failed to disable QueueReporting.

call :ApplyTaskPlan
if errorlevel 1 (
    call :LOG WARNING: One or more scheduled-task changes failed.
    set "TBOK_SYSTEMTWEAKS_FAILED=1"
) else (
    call :LOG Scheduled-task processing completed successfully.
)

::ENABLE THIS Task and test how annoying it would be. Linux notifies the user when their drive is about to die, why not windows
::Notifies you when your hard drive reports faults in S.M.A.R.T. data at logon - help in data loss prevention
::call :EnableTask "Microsoft\Windows\DiskDiagnostic\" "Microsoft-Windows-DiskDiagnosticResolver"
::if errorlevel 1 call :LOG WARNING: Failed to disable Microsoft-Windows-DiskDiagnosticDataCollector.


:USERTWEAKS
call :Status "[13/17] Preparing per-user optimization policy..."
call :LOG **********************************************************
call :LOG        Enabling User-level Registry Improvements
call :LOG **********************************************************
goto UserRegistryDeployment
:: ===============================================================
:: -START SECTION - APPLY PER USER REGISTRY SETTINGS TO ALL USERS
:: ===============================================================
:: PER USER REGISTRY KEYS TO APPLY - This section applies registry tweaks
:: This will loop through each existing user account on the pc and apply the registry settings below

:UserRegistryDeployment
call :Status "[14/17] Enumerating loaded, offline, and Default profiles..."
set "TBOK_PROFILE_INVENTORY=%TEMP%\TBOK-ProfileInventory-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command "$ProgressPreference='SilentlyContinue';$ErrorActionPreference='Stop';Get-CimInstance Win32_UserProfile|Sort-Object LocalPath -Unique|ForEach-Object{$p=[string]$_.LocalPath;if(-not$p){return};$n=Split-Path $p -Leaf;$nt=Test-Path -LiteralPath (Join-Path $p 'NTUSER.DAT');$uc=Test-Path -LiteralPath (Join-Path $p 'AppData\Local\Microsoft\Windows\UsrClass.dat');$eligible=(-not$_.Special)-and$nt;$reason=if($_.Special){'SPECIAL'}elseif(-not$nt){'NO_NTUSER'}elseif($_.Loaded){'LOADED'}else{'OFFLINE'};$hash=[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($p.ToUpperInvariant()))).Replace('-','').Substring(0,16);[pscustomobject]@{SID=$_.SID;LocalPath=$p;Name=$n;Special=[int]$_.Special;Loaded=[int]$_.Loaded;NTUser=[int]$nt;UsrClass=[int]$uc;Eligible=[int]$eligible;Mode=$reason;MountToken=$hash}}|ConvertTo-Csv -NoTypeInformation" >"!TBOK_PROFILE_INVENTORY!" 2>>"!LOGFILE!"
if exist "!TBOK_PROFILE_INVENTORY!" call :LOG Eligible profile inventory created before user-profile processing.

call :Status "[15/17] Applying user and Default-profile settings..."
call :LOG Starting per-user registry deployment...
if not defined TBOK_PROFILE_SETTINGS_LISTED (
    call :LOG Applying User Registry Policy Set: Explorer, taskbar, Search, background apps, gaming, visuals, advertising, Copilot, Office telemetry, and accessibility preferences.
    set "TBOK_PROFILE_SETTINGS_LISTED=1"
)
call :Status "      Processing loaded user registry hives..."
set "LoadedUserHiveCount=0"
for /f "delims=" %%U in ('%SystemRoot%\System32\reg.exe query HKEY_USERS 2^>nul ^| %SystemRoot%\System32\findstr.exe /B /I /L /C:"HKEY_USERS\S-1-5-21-" /C:"HKEY_USERS\S-1-12-1-" ^| %SystemRoot%\System32\findstr.exe /V /I /C:"_Classes"') do (
    set "LoadedHiveSID=%%U"
    set "LoadedHiveSID=!LoadedHiveSID:HKEY_USERS\=!"
    call :IsServiceSID "!LoadedHiveSID!"
    if "!ERRORLEVEL!"=="0" (
        call :LOG Skipping service profile SID: !LoadedHiveSID!
    ) else (
        set /a "LoadedUserHiveCount+=1"
        call :Status "      Loaded profile !LoadedUserHiveCount!: !LoadedHiveSID! - applying user policy..."
        call :ResetProfileCounters
        set "TBOK_PROFILE_SUMMARY_MODE=1"
        call :ApplySettings "%%U"
        set "LoadedUserSettingsRC=!ERRORLEVEL!"
        set "TBOK_PROFILE_SUMMARY_MODE="
        call :LOG PROFILE SUMMARY: %%U
        call :LOG Applied=!TBOK_PROFILE_APPLIED! Already Matched=!TBOK_PROFILE_SKIPPED! Failed=!TBOK_PROFILE_FAILED!
        call :Status "      Loaded profile !LoadedUserHiveCount! complete: Applied=!TBOK_PROFILE_APPLIED! Already Matched=!TBOK_PROFILE_SKIPPED! Failed=!TBOK_PROFILE_FAILED!"
        if not "!LoadedUserSettingsRC!"=="0" set "TBOK_SYSTEMTWEAKS_FAILED=1"
    )
)
if "!LoadedUserHiveCount!"=="0" call :LOG NOTICE: No loaded user SID hives were found for registry deployment.
call :Status "      Processing offline user profiles..."
set "OfflineProfileCount=0"
for /f "usebackq skip=1 tokens=2,8 delims=," %%D in ("!TBOK_PROFILE_INVENTORY!") do if /I "%%~E"=="OFFLINE" for %%P in ("%%~D") do (
    set /a "OfflineProfileCount+=1"
    call :Status "      Offline profile !OfflineProfileCount!: %%~nxD - loading and applying policy..."
    call :ProcessOfflineProfile "%%~fD" "%%~nxD"
    set "OfflineProfileRC=!ERRORLEVEL!"
    if "!OfflineProfileRC!"=="0" (
        call :Status "      Offline profile !OfflineProfileCount! complete: %%~nxD - Applied=!TBOK_LAST_PROFILE_APPLIED! Already Matched=!TBOK_LAST_PROFILE_SKIPPED! Failed=!TBOK_LAST_PROFILE_FAILED!"
    ) else if "!OfflineProfileRC!"=="2" (
        call :Status "      Offline profile !OfflineProfileCount! skipped: %%~nxD - ineligible, already loaded, or no NTUSER.DAT."
    ) else (
        set "TBOK_SYSTEMTWEAKS_FAILED=1"
        call :Status "      Offline profile !OfflineProfileCount! failed: %%~nxD"
    )
)
if "!OfflineProfileCount!"=="0" call :Status "      Offline profiles: none eligible."
call :Status "      Default profile: loading and applying user policy..."
call :ProcessDefaultProfile
set "DefaultProfileRC=!ERRORLEVEL!"
if "!DefaultProfileRC!"=="0" (call :Status "      Default profile complete.") else (set "TBOK_SYSTEMTWEAKS_FAILED=1"&call :Status "      Default profile failed.")
set "OfflineProfileCount="
if exist "!TBOK_PROFILE_INVENTORY!" del /q "!TBOK_PROFILE_INVENTORY!" >nul 2>&1
set "TBOK_PROFILE_INVENTORY="
set "DefaultProfileRC="
call :Status "      User and Default-profile processing complete."
call :Status "[16/17] Optimizing the system volume for its detected media type..."
call :OptimizeSystemVolume
set "OptimizeVolumeRC=!ERRORLEVEL!"
if not "!OptimizeVolumeRC!"=="0" set "TBOK_SYSTEMTWEAKS_FAILED=1"

set "LoadedUserHiveCount="
set "LoadedUserSettingsRC="
set "LoadedHiveSID="
call :Status "[17/17] Finalizing rollback manifest and Undo package..."
set "TBOK_DEFER_MANIFEST_INTEGRITY="
call :FinalizeUndoBaseline "OPTIMIZE" "!TBOK_SYSTEMTWEAKS_FAILED!"
if errorlevel 1 set "TBOK_SYSTEMTWEAKS_FAILED=1"
if defined TBOK_DISK_SPACE_WARNING call :LOG WARNING: Optimize completed with a disk-space warning. Review the DISK SPACE messages above; applicable non-page-file changes continued.
call :LOG OPTIMIZATION SUMMARY: 17 optimization stages processed; see preceding stage warnings and error codes for partial failures.
call :LOG ===== SYSTEM AND USER OPTIMIZATIONS COMPLETE =====
call :LOG System and user optimization log: %LOGFILE%
if "!TBOK_SYSTEMTWEAKS_FAILED!"=="1" (
    call :LOG WARNING: System and user optimizations completed with one or more failures.
    set "TBOK_SYSTEMTWEAKS_FAILED="
    exit /b 1
)
call :Status "      Optimization completed successfully."
set "TBOK_SYSTEMTWEAKS_FAILED="
exit /b 0

:: Perf3-Fix3: :SetServiceStartup is placed after its 184 callers in :SYSTEMTWEAKS
:: so CMD finds it with a short forward search instead of wrapping the file.
::This line is called to modify a service startup mode

:SetServiceStartup
setlocal DisableDelayedExpansion

set "TBOK_SERVICE=%~1"
set "TBOK_STARTMODE=%~2"
set "TBOK_STARTMODE_VALID=0"

if not defined TBOK_SERVICE (
    endlocal
    call :LOG ERROR: SetServiceStartup called without a service name.
    exit /b 2
)
if /I "%TBOK_STARTMODE%"=="auto" (
    set "TBOK_STARTMODE_VALID=1"
)
if /I "%TBOK_STARTMODE%"=="delayed-auto" (
    set "TBOK_STARTMODE_VALID=1"
)
if /I "%TBOK_STARTMODE%"=="demand" (
    set "TBOK_STARTMODE_VALID=1"
)
if /I "%TBOK_STARTMODE%"=="disabled" (
    set "TBOK_STARTMODE_VALID=1"
)
if "%TBOK_STARTMODE_VALID%"=="0" (
    endlocal
    call :LOG ERROR: Invalid startup mode "%~2" for service "%~1".
    exit /b 2
)
if not defined TBOK_SERVICE_PLAN (
    endlocal
    call :LOG ERROR: Service startup plan file has not been initialized.
    exit /b 3
)

>>"%TBOK_SERVICE_PLAN%" echo(%TBOK_SERVICE%^|%TBOK_STARTMODE%

if errorlevel 1 (
    endlocal
    call :LOG ERROR: Failed to queue startup mode "%~2" for service "%~1".
    exit /b 1
)
endlocal
exit /b 0


:GamingTweaks
REM Fix9: original values captured from here on belong to Undo Gaming.
set "TBOK_CAPTURE_OP=GAMING"
set "TBOK_GAMING_FAILED=0"
call :Status "[1/11] Preparing Gaming optimization..."
call :LOG TIMING: Gaming operation started. Compare stage timestamps to identify device-specific bottlenecks.
if not defined TBOK_POWERPLAN_POLICY (
    call :GetSystemProfile
    if errorlevel 1 (
        call :LOG WARNING: The hardware profile could not be completed for Gaming.
    )
    call :ResolveSystemPolicy
    if errorlevel 1 (
        call :LOG WARNING: The Gaming power policy could not be resolved.
    )
)

call :LOG ****************************************************************
call :LOG        Begin Gaming Improvements
call :LOG ****************************************************************


call :Status "[2/11] Attempting to Create a Restore point..."
set "TBOK_RESTORE_CONTEXT=GAMING"
call :RequireRollbackProtection "Gaming optimization changes"
set "TBOK_RESTORE_CONTEXT="
if errorlevel 1 (
    call :LOG ERROR: Gaming optimizations were canceled because complete rollback protection could not be created.
    exit /b 1
)

call :LOG Resolving Current and Default control-set mappings for gaming changes...
call :InitializeControlSetTargets
set "ControlSetMappingRC=!ERRORLEVEL!"

if not "!ControlSetMappingRC!"=="0" (
    call :LOG CRITICAL: Control-set role mappings could not be determined.
    call :LOG Gaming optimizations were stopped before control-set-specific changes were applied.
    exit /b 1
)

call :Status "[3/11] Checking boot timer configuration..."
call :LOG Deleting the forced HPET -High Precision Event Timer- boot setting useplatformclock
call :LOG so Windows can redetect and choose its timer on the next reboot
"%SystemRoot%\System32\bcdedit.exe" /enum {default} >nul 2>&1
if errorlevel 1 (
    call :LOG ERROR: Could not query the default boot entry; useplatformclock was not changed.
    set "TBOK_GAMING_FAILED=1"
) else (
    "%SystemRoot%\System32\bcdedit.exe" /enum {default} | findstr /I /C:"useplatformclock" >nul
    if errorlevel 1 (
        call :LOG useplatformclock is not explicitly configured; no change was needed.
    ) else (
        "%SystemRoot%\System32\bcdedit.exe" /deletevalue {default} useplatformclock >>"%LOGFILE%" 2>&1
        if errorlevel 1 (
            call :LOG ERROR: Failed to remove the explicit useplatformclock override.
            set "TBOK_GAMING_FAILED=1"
        ) else (
            call :LOG Removed explicit useplatformclock override.
        )
    )
)

call :Status "[4/11] Ensuring graphics scheduling registry request..."
call :ConfigureHAGSIfSupported
if errorlevel 1 (call :LOG ERROR: HAGS registry request configuration failed.&set "TBOK_GAMING_FAILED=1") else (call :Status "      HAGS registry key is set to enabled.")

call :Status "[5/11] Applying game responsiveness policy..."

call :LOG Increasing system responsiveness for Games
call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "SystemResponsiveness" "REG_DWORD" "0x0000000a" "SystemResponsiveness"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"

call :Status "[6/11] Applying multimedia scheduler tuning..."
call :LOG Applying Multimedia Class Scheduler Service tuning for Games and Audio workloads
::MMCSS Games task - Microsoft documents GPU Priority and SFIO Priority as not used
::Microsoft documents that with Scheduling Category High, Priority is always treated as 2,
::so Scheduling Category stays Medium and Priority 6 applies
::call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "GPU Priority" "REG_DWORD" "8" "GPU Priority 8 for Games"
call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Priority" "REG_DWORD" "6" "Priority"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
call :SetRegistryValueQuiet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Scheduling Category" "REG_SZ" "Medium" "Scheduling Category"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
::call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "SFIO Priority" "REG_SZ "High" "SFIO High Priority for Games"
::The Latency Sensitive value is defaulted to TRUE - this key is here to ensure defaults
call :SetRegistryValueQuiet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Latency Sensitive" "REG_SZ" "True" "Latency Sensitive"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"

::Audio Multimedia Class Scheduler Service - GPU priority SFIO priority and Affinity are all listed as not yet used
::call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio" "GPU Priority" "REG_DWORD" "8" "GPU Priority 8 for Audio"
call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio" "Priority" "REG_DWORD" "6" "Priority"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
call :SetRegistryValueQuiet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio" "Scheduling Category" "REG_SZ" "Medium" "Scheduling Category"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
::call :SetRegistryValue "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio" "SFIO Priority" "REG_SZ" "High" "SFIO High Priority for audio"
::The Latency Sensitive value is defaulted to TRUE - this key is here to ensure defaults
call :SetRegistryValueQuiet "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio" "Latency Sensitive" "REG_SZ" "True" "Latency Sensitive"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"

:: Expose every Windows/OEM power setting that already defines an
:: Attributes visibility property. Settings are discovered dynamically
:: so platform-specific power options are included without hard-coded GUIDs.
:: Registry containers without an existing Attributes property are preserved.
call :Status "[7/11] Exposing supported power-plan settings..."
call :UnlockHiddenPowerSettings
set "PowerSettingsRC=!ERRORLEVEL!"

if "!PowerSettingsRC!"=="0" (
    call :Status "      Power-setting visibility processing complete."
) else (
    call :LOG WARNING: One or more power-setting visibility changes could not be completed.
    call :LOG WARNING: Gaming will continue because visibility changes are not required for the remaining Gaming policy.
)
call :Status "[8/11] Applying chassis-aware Gaming power policy..."

call :LOG Detected chassis category: !CHASSISTYPE!
call :LOG Resolved Gaming power-plan policy: !TBOK_POWERPLAN_POLICY!

if "!TBOK_IS_VIRTUAL!"=="1" if /I "!CHASSISTYPE!"=="Desktop" goto :virtualgaming
if /I "!TBOK_POWERPLAN_POLICY!"=="Current" goto :laptopgaming
if /I "!TBOK_POWERPLAN_POLICY!"=="Ultimate Performance" goto :desktopgaming
goto :unknownchassisgaming

:virtualgaming
call :Status "      Virtual machine detected - power plan, power-throttling and processor boost changes skipped."
call :LOG Virtual machine detected. The host controls CPU power states, so power plan, power-throttling and processor boost changes were skipped.
call :Status "[9/11] Processor performance policy is left unchanged on virtual machines."
goto :GamingTweaksComplete

:laptopgaming
if "!TBOK_IS_VIRTUAL!"=="1" goto :virtualgaming
call :LOG Laptop detected - desktop-only power tweaks were skipped.
::Processor boost: Aggressive at Guaranteed (5) plugged in, Efficient Aggressive (4) on battery
call :Status "[9/11] Applying processor performance policy..."
call :ConfigureProcessorBoostMode 5 4 "Aggressive at Guaranteed plugged in, Efficient Aggressive on battery"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
call :ConfigureLaptopPowerMode
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
goto :GamingTweaksComplete

:desktopgaming
call :ResolveBuild26300OptimizationGate
if "!TBOK_BUILD_26300_9818_OR_NEWER!"=="1" goto :desktopgamingbuildexcluded
call :LOG Desktop detected - enabling desktop-only optimizations

call :LOG Disabling PowerThrottling
call :SetAllControlSetValues "Control\Power\PowerThrottling" "PowerThrottlingOff" "REG_DWORD" "1" "PowerThrottlingOff"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
call :LOG Disabling LazyMode CPU scheduling
call :SetAllControlSetValues "Control\Power\PowerThrottling" "NoLazyMode" "REG_DWORD" "1" "Power throttling NoLazyMode"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
call :LOG Setting the undocumented AlwaysOn power-throttling value to 0.
call :SetAllControlSetValues "Control\Power\PowerThrottling" "AlwaysOn" "REG_DWORD" "0" "Power throttling AlwaysOn"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
goto :desktopgamingpowerplan

:desktopgamingbuildexcluded
call :Status "      Windows build !TBOK_BUILD_MAJOR!.!TBOK_BUILD_UBR! detected."
call :Status "      Skipping Ultimate Performance and power-throttling registry changes to avoid conflicts with Update Optimizations."
call :LOG WARNING: Gaming preserved the active power plan, NoLazyMode, PowerThrottlingOff, and AlwaysOn for build !TBOK_BUILD_MAJOR!.!TBOK_BUILD_UBR!.
goto :desktopgamingboost

:desktopgamingpowerplan
call :CaptureGamingPowerPreferences
set "GamingPowerCaptureRC=!ERRORLEVEL!"

if not "!GamingPowerCaptureRC!"=="0" (
    call :LOG ERROR: Gaming could not capture all existing user power preferences; skipping power-plan activation.
    set "TBOK_GAMING_FAILED=1"
    goto :desktopgamingboost
)

call :LOG Enabling Ultimate Performance power plan for physical desktops only
set "ULTIMATE_GUID="

for /f "tokens=4" %%G in ('powercfg.exe /list 2^>nul ^| findstr /I /C:"Ultimate Performance"') do (
    if not defined ULTIMATE_GUID set "ULTIMATE_GUID=%%G"
)

if defined ULTIMATE_GUID (
    call :LOG Existing Ultimate Performance plan found: !ULTIMATE_GUID!
) else (
    call :LOG Ultimate Performance plan was not found. Creating it...
    for /f "tokens=4" %%G in ('powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2^>nul') do (
        if not defined ULTIMATE_GUID set "ULTIMATE_GUID=%%G"
    )
)

if not defined ULTIMATE_GUID (
    call :LOG ERROR: Could not find or create the Ultimate Performance power plan.
    set "TBOK_GAMING_FAILED=1"
) else (
    if "!GamingPowerCaptureRC!"=="0" (
        call :ApplyPreservedGamingPowerPreferences "!ULTIMATE_GUID!"
        set "GamingPowerPreserveRC=!ERRORLEVEL!"

        if not "!GamingPowerPreserveRC!"=="0" (
            call :LOG ERROR: User power preferences could not be preserved; skipping power-plan activation.
            set "TBOK_GAMING_FAILED=1"
            goto :desktopgamingboost
        )
    )

    "%SystemRoot%\System32\powercfg.exe" /setactive !ULTIMATE_GUID! >>"%LOGFILE%" 2>&1

    if errorlevel 1 (
        call :LOG ERROR: Failed to activate Ultimate Performance plan !ULTIMATE_GUID!.
        set "TBOK_GAMING_FAILED=1"
    ) else (
        call :LOG Ultimate Performance plan activated: !ULTIMATE_GUID!.
        call :RecordTBOKCreatedPowerScheme "!ULTIMATE_GUID!"
        if errorlevel 1 (
            call :LOG ERROR: Failed to record activated Ultimate Performance power plan for rollback.
            set "TBOK_GAMING_FAILED=1"
        )

        REM OPTIONAL CORE PARKING MODE - intentionally disabled by default.
        REM Uncomment both lines below to enable the conservative, topology-aware
        REM mode for eligible homogeneous desktop processors only.
        REM call :ConfigureCoreParkingForGaming "!ULTIMATE_GUID!"
        REM if errorlevel 1 set "TBOK_GAMING_FAILED=1"
    )
)

:desktopgamingboost
call :Status "[9/11] Applying processor performance policy..."
REM Processor Boost is intentionally independent of Ultimate Performance.
REM Running it after power-plan processing applies it to whichever plan is active.
call :ConfigureProcessorBoostMode 5 5 "Aggressive at Guaranteed"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"

set "ULTIMATE_GUID="
goto :GamingTweaksComplete

:unknownchassisgaming
call :Status "[9/11] Processor performance policy skipped because chassis type is unknown."
call :LOG Unable to determine chassis type. Additional Power Mode Settings unlocked, but tweaks were skipped.
goto :GamingTweaksComplete

:GamingTweaksComplete
call :Status "[10/11] Finalizing rollback manifest and Undo package..."
call :FinalizeUndoBaseline "GAMING" "!TBOK_GAMING_FAILED!"
if errorlevel 1 set "TBOK_GAMING_FAILED=1"
if "!TBOK_GAMING_FAILED!"=="1" (
    call :Status "[11/11] Gaming optimization completed with one or more failures."
    call :LOG **********************************************************************
    call :LOG Gaming Improvements completed with errors
    call :LOG **********************************************************************
    echo(
    set "TBOK_GAMING_FAILED="
    exit /b 1
)
call :LOG GAMING SUMMARY: All requested gaming stages completed; rollback manifest finalized; failure flag=!TBOK_GAMING_FAILED!.
call :Status "[11/11] Gaming optimization completed successfully."
call :LOG **********************************************************************
call :LOG Completed Gaming Improvements
call :LOG **********************************************************************
echo(
set "TBOK_GAMING_FAILED="
exit /b 0


:AuditComponentStore
call :AuditSectionHeader "COMPONENT STORE"
call :LOG NOTICE: Full DISM component-store analysis is intentionally omitted from the standard audit because it can take several minutes.
exit /b 0

:AuditConfigurationComparison
call :AuditSectionHeader "CURRENT STATE VERSUS TBOK TARGET"

set "CurrentSysMainStart=!TBOK_AUDIT_CURRENT_SYSMAIN_START!"
set "CurrentSysMainState=!TBOK_AUDIT_CURRENT_SYSMAIN_STATE!"
set "CurrentMemoryCompression=!TBOK_AUDIT_CURRENT_MEMORY_COMPRESSION!"
set "CurrentPageCombining=!TBOK_AUDIT_CURRENT_PAGE_COMBINING!"
set "CurrentOperationAPI=!TBOK_AUDIT_CURRENT_OPERATION_API!"
set "CurrentPhysicalUsedPercent=!TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT!"
set "CurrentCommitUsedPercent=!TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT!"
set "CurrentHibernation=!TBOK_AUDIT_CURRENT_HIBERNATION!"
set "CurrentLaunchPrefetch=!TBOK_AUDIT_CURRENT_APP_LAUNCH_PREFETCH!"
set "CurrentPreLaunch=!TBOK_AUDIT_CURRENT_APP_PRELAUNCH!"
set "CurrentPrefetcher=!TBOK_AUDIT_CURRENT_PREFETCHER!"
set "CurrentSuperfetch=!TBOK_AUDIT_CURRENT_SUPERFETCH!"
set "CurrentAutoPageFile=!TBOK_AUDIT_CURRENT_AUTO_PAGEFILE!"
set "CurrentPageFileName=!TBOK_AUDIT_CURRENT_PAGEFILE_NAME!"
set "CurrentPageFileInitial=!TBOK_AUDIT_CURRENT_PAGEFILE_INITIAL!"
set "CurrentPageFileMaximum=!TBOK_AUDIT_CURRENT_PAGEFILE_MAXIMUM!"
set "CurrentPowerPlan=!TBOK_AUDIT_CURRENT_POWER_PLAN!"
set "CurrentFreePercent=!TBOK_AUDIT_CURRENT_FREE_PERCENT!"
set "CurrentFreePercentInt=!TBOK_AUDIT_CURRENT_FREE_PERCENT_INT!"
set "CurrentTrimNTFS=!TBOK_AUDIT_CURRENT_TRIM!"
set "CurrentCoreParkingAC=!TBOK_AUDIT_CURRENT_CORE_PARKING_AC!"
set "CurrentCoreParkingDC=!TBOK_AUDIT_CURRENT_CORE_PARKING_DC!"
set "CurrentAutoTuning=!TBOK_AUDIT_CURRENT_AUTOTUNING!"
set "CurrentRssSupported=!TBOK_AUDIT_CURRENT_RSS_SUPPORTED!"
set "CurrentRssDisabled=!TBOK_AUDIT_CURRENT_RSS_DISABLED!"
set "CurrentStartupCount=!TBOK_AUDIT_CURRENT_STARTUP_COUNT!"

:: SysMain startup mode.
if /I "!CurrentSysMainStart!"=="Automatic" (
    call :AuditRecordPass "SysMain startup mode is Automatic."
) else if not defined CurrentSysMainStart (
    call :AuditRecordUnknown "SysMain startup mode" "The service startup mode was not returned."
) else if /I "!CurrentSysMainStart!"=="UNKNOWN" (
    call :AuditRecordUnknown "SysMain startup mode" "The service startup mode could not be queried."
) else (
    call :AuditRecordChange "SysMain startup mode" "!CurrentSysMainStart!" "Automatic" "OPTIMIZE" "Services"
)

:: SysMain runtime.
if /I "!CurrentSysMainState!"=="Running" (
    call :AuditRecordPass "SysMain is running."
) else if not defined CurrentSysMainState (
    call :AuditRecordUnknown "SysMain runtime state" "The service state was not returned."
) else if /I "!CurrentSysMainState!"=="UNKNOWN" (
    call :AuditRecordUnknown "SysMain runtime state" "The service state could not be queried."
) else (
    call :AuditRecordChange "SysMain runtime state" "!CurrentSysMainState!" "Running" "OPTIMIZE" "Services"
)

:: MMAgent memory features.
if /I "!CurrentMemoryCompression!"=="True" (
    call :AuditRecordPass "Memory Compression is enabled."
) else if /I "!CurrentMemoryCompression!"=="False" (
    call :AuditRecordChange "Memory Compression" "Disabled" "Enabled" "OPTIMIZE" "Memory"
) else (
    call :AuditRecordUnknown "Memory Compression" "Get-MMAgent did not return a reliable state."
)

if /I "!CurrentPageCombining!"=="True" (
    call :AuditRecordPass "Page Combining is enabled."
) else if /I "!CurrentPageCombining!"=="False" (
    call :AuditRecordChange "Page Combining" "Disabled" "Enabled" "OPTIMIZE" "Memory"
) else (
    call :AuditRecordUnknown "Page Combining" "Get-MMAgent did not return a reliable state."
)

if /I "!CurrentOperationAPI!"=="True" (
    call :AuditRecordPass "OperationAPI is enabled."
) else if /I "!CurrentOperationAPI!"=="False" (
    call :AuditRecordReview "OperationAPI" "Disabled or unsupported on this Windows build; TBOK preserves this build-dependent state."
) else (
    call :AuditRecordUnknown "OperationAPI" "Get-MMAgent did not return a reliable state."
)

:: Physical-memory pressure.
if /I "!CurrentPhysicalUsedPercent!"=="UNKNOWN" (
    call :AuditRecordUnknown "Physical-memory pressure" "Current physical-memory utilization could not be measured."
) else if not defined CurrentPhysicalUsedPercent (
    call :AuditRecordUnknown "Physical-memory pressure" "Current physical-memory utilization was not returned."
) else if !CurrentPhysicalUsedPercent! GEQ 90 (
    call :AuditRecordReview "Physical-memory pressure" "!CurrentPhysicalUsedPercent! percent of usable physical memory is in use. Memory pressure is high."
) else if !CurrentPhysicalUsedPercent! GEQ 80 (
    call :AuditRecordReview "Physical-memory pressure" "!CurrentPhysicalUsedPercent! percent of usable physical memory is in use. Review high-memory applications."
) else (
    call :AuditRecordPass "Physical-memory utilization is !CurrentPhysicalUsedPercent! percent and below the 80 percent review threshold."
)

:: Commit pressure.
if /I "!CurrentCommitUsedPercent!"=="UNKNOWN" (
    call :AuditRecordUnknown "Commit utilization" "Current committed-memory utilization could not be measured."
) else if not defined CurrentCommitUsedPercent (
    call :AuditRecordUnknown "Commit utilization" "Current committed-memory utilization was not returned."
) else if !CurrentCommitUsedPercent! GEQ 90 (
    call :AuditRecordReview "Commit utilization" "!CurrentCommitUsedPercent! percent of the commit limit is in use. Commit pressure is high."
) else if !CurrentCommitUsedPercent! GEQ 75 (
    call :AuditRecordReview "Commit utilization" "!CurrentCommitUsedPercent! percent of the commit limit is in use. Review memory demand and page-file sizing."
) else (
    call :AuditRecordPass "Commit utilization is !CurrentCommitUsedPercent! percent and below the 75 percent review threshold."
)

:: Registry Prefetch target.
if /I "!TBOK_PREFETCH_POLICY!"=="Unchanged" (
    call :AuditRecordPass "EnablePrefetcher is intentionally preserved for this hardware profile."
) else if /I "!CurrentPrefetcher!"=="UNKNOWN" (
    call :AuditRecordUnknown "EnablePrefetcher" "The registry value could not be queried."
) else if /I "!CurrentPrefetcher!"=="UNSET" (
    call :AuditRecordChange "EnablePrefetcher" "Not configured" "!TBOK_PREFETCH_POLICY!"
) else (
    call :DwordValuesMatch "!CurrentPrefetcher!" "!TBOK_PREFETCH_POLICY!"
    if errorlevel 1 (
        call :AuditRecordChange "EnablePrefetcher" "!CurrentPrefetcher!" "!TBOK_PREFETCH_POLICY!"
    ) else (
        call :AuditRecordPass "EnablePrefetcher matches the resolved TBOK target."
    )
)

:: Application PreLaunch is managed through the supported MMAgent interface.
if /I "!TBOK_PRELAUNCH_POLICY!"=="Unchanged" (
    call :AuditRecordPass "Application PreLaunch is intentionally preserved for this hardware profile."
) else if "!TBOK_PRELAUNCH_POLICY!"=="0" (
    if /I "!CurrentPreLaunch!"=="False" (
        call :AuditRecordPass "Application PreLaunch is effectively disabled (Get-MMAgent)."
    ) else if /I "!CurrentPreLaunch!"=="True" (
        call :AuditRecordChange "Application PreLaunch" "Enabled" "Disabled" "OPTIMIZE"
    ) else (
        call :AuditRecordUnknown "Application PreLaunch" "Get-MMAgent did not return a reliable state."
    )
) else (
    call :AuditRecordReview "Application PreLaunch" "This profile requests a nonzero legacy policy; no supported mapping is assumed."
)

:: MMAgent application properties remain effective-state observations.
call :LOG [INFO] Get-MMAgent effective application states:
call :LOG        ApplicationLaunchPrefetching: !CurrentLaunchPrefetch!
call :LOG        ApplicationPreLaunch: !CurrentPreLaunch!
call :LOG        Application PreLaunch is managed through MMAgent; legacy EnableSuperfetch is informational.

:: Page file.
if /I "!TBOK_PAGEFILE_POLICY!"=="Unchanged" (
    call :AuditRecordPass "Page-file policy is intentionally unchanged for this memory profile."
    call :LOG        Current page file: !CurrentPageFileName!
    call :LOG        Initial MB: !CurrentPageFileInitial!
    call :LOG        Maximum MB: !CurrentPageFileMaximum!
) else if /I "!CurrentPageFileName!"=="UNKNOWN" (
    call :AuditRecordUnknown "Page-file configuration" "The current page-file configuration could not be queried."
) else if /I "!CurrentPageFileName!"=="MULTIPLE" (
    call :AuditRecordReview "Page-file configuration" "Multiple explicit page files were found. TBOK will preserve placement and requires manual review."
) else (
    if "!CurrentPageFileInitial!"=="!TBOK_PAGEFILE_INITIAL_MB!" if "!CurrentPageFileMaximum!"=="!TBOK_PAGEFILE_MAXIMUM_MB!" (
        call :AuditRecordPass "Page-file sizes match the resolved TBOK target."
    ) else (
        call :AuditRecordChange "Page-file sizing" "!CurrentPageFileInitial!-!CurrentPageFileMaximum! MB" "!TBOK_PAGEFILE_INITIAL_MB!-!TBOK_PAGEFILE_MAXIMUM_MB! MB" "OPTIMIZE" "Memory"
    )
)

:: Hibernation.
if /I "!TBOK_HIBERNATION_POLICY!"=="Unchanged" (
    call :AuditRecordPass "Hibernation is intentionally preserved because chassis type is unknown."
) else if /I "!CurrentHibernation!"=="!TBOK_HIBERNATION_POLICY!" (
    call :AuditRecordPass "Hibernation matches the resolved chassis policy."
) else if not defined CurrentHibernation (
    call :AuditRecordUnknown "Hibernation" "The hibernation state could not be determined."
) else (
    call :AuditRecordChange "Hibernation" "!CurrentHibernation!" "!TBOK_HIBERNATION_POLICY!" "OPTIMIZE" "Power"
)

:: Gaming power plan: chassis and installed-build aware only.
call :ResolveBuild26300OptimizationGate
if /I "!CurrentPowerPlan!"=="UNKNOWN" (
    call :AuditRecordUnknown "Active power plan" "The active power-plan name could not be determined."
) else if not defined CurrentPowerPlan (
    call :AuditRecordUnknown "Active power plan" "The active power-plan name was not returned."
) else if /I "!TBOK_POWERPLAN_POLICY!"=="Current" (
    call :AuditRecordPass "The current power plan is intentionally preserved for this chassis."
) else if /I "!TBOK_POWERPLAN_POLICY!"=="Unchanged" (
    call :AuditRecordPass "The active power plan is intentionally unchanged for this chassis."
) else if "!TBOK_BUILD_26300_9818_OR_NEWER!"=="1" (
    call :AuditRecordPass "The active power plan is intentionally preserved on build !TBOK_BUILD_MAJOR!.!TBOK_BUILD_UBR!."
) else if /I "!CurrentPowerPlan!"=="!TBOK_POWERPLAN_POLICY!" (
    call :AuditRecordPass "The active power plan matches the resolved Gaming target."
) else (
    call :AuditRecordChange "Active power plan" "!CurrentPowerPlan!" "!TBOK_POWERPLAN_POLICY!" "GAMING" "Power"
)

:: Processor Performance Boost Mode follows the same chassis-aware Gaming decision.
set "TBOK_AUDIT_TARGET_BOOST_DC="
if "!TBOK_IS_VIRTUAL!"=="1" (
    set "TBOK_AUDIT_TARGET_BOOST=Virtual"
) else if /I "!CHASSISTYPE!"=="Laptop" (
    set "TBOK_AUDIT_TARGET_BOOST=5"
    set "TBOK_AUDIT_TARGET_BOOST_DC=4"
) else if /I "!CHASSISTYPE!"=="Desktop" (
    set "TBOK_AUDIT_TARGET_BOOST=5"
) else (
    set "TBOK_AUDIT_TARGET_BOOST=Unchanged"
)
if not defined TBOK_AUDIT_TARGET_BOOST_DC set "TBOK_AUDIT_TARGET_BOOST_DC=!TBOK_AUDIT_TARGET_BOOST!"
if /I "!TBOK_AUDIT_TARGET_BOOST!"=="Virtual" (
    call :AuditRecordPass "Processor Performance Boost Mode is preserved on virtual machines."
) else if /I "!TBOK_AUDIT_TARGET_BOOST!"=="Unchanged" (
    call :AuditRecordPass "Processor Performance Boost Mode is preserved because chassis type is unknown."
) else if /I "!TBOK_AUDIT_CURRENT_BOOST_AC!"=="UNKNOWN" (
    call :AuditRecordUnknown "Processor Performance Boost Mode" "Current AC/DC indices could not be determined."
) else (
    call :DwordValuesMatch "!TBOK_AUDIT_CURRENT_BOOST_AC!" "!TBOK_AUDIT_TARGET_BOOST!"
    set "BoostACMatch=!ERRORLEVEL!"
    call :DwordValuesMatch "!TBOK_AUDIT_CURRENT_BOOST_DC!" "!TBOK_AUDIT_TARGET_BOOST_DC!"
    set "BoostDCMatch=!ERRORLEVEL!"
    if "!BoostACMatch!!BoostDCMatch!"=="00" (
        call :AuditRecordPass "Processor Performance Boost Mode matches the chassis-aware Gaming target."
    ) else (
        call :AuditRecordChange "Processor Performance Boost Mode" "AC=!TBOK_AUDIT_CURRENT_BOOST_AC!, DC=!TBOK_AUDIT_CURRENT_BOOST_DC!" "AC=!TBOK_AUDIT_TARGET_BOOST!, DC=!TBOK_AUDIT_TARGET_BOOST_DC!" "GAMING" "Power"
    )
)
if /I "!CHASSISTYPE!"=="Laptop" if not "!TBOK_IS_VIRTUAL!"=="1" call :AuditLaptopPowerMode

:: Core Parking is currently audit-only. The optional Gaming call remains
:: commented out, so Audit must not claim CPMINCORES=100 is an active target.
:: Preserve Windows policy on laptops, hybrid/topology-sensitive CPUs, and
:: any processor that the conservative eligibility helper cannot classify.
if /I "!CurrentCoreParkingAC!"=="UNKNOWN" (
    call :AuditRecordUnknown "Core Parking minimum cores" "Current CPMINCORES AC state could not be determined."
) else if /I "!CurrentCoreParkingDC!"=="UNKNOWN" (
    call :AuditRecordUnknown "Core Parking minimum cores" "Current CPMINCORES DC state could not be determined."
) else (
    call :AuditRecordPass "Core Parking is audit-only and unchanged - CPMINCORES AC=!CurrentCoreParkingAC!, DC=!CurrentCoreParkingDC! percent."
)
:: System-drive capacity and BeardSweeper recommendation.
if /I "!CurrentFreePercent!"=="UNKNOWN" (
    call :AuditRecordUnknown "System-drive free space" "The free-space percentage could not be queried."
) else if not defined CurrentFreePercentInt (
    call :AuditRecordUnknown "System-drive free space" "The integer free-space threshold value was not returned."
) else if !CurrentFreePercentInt! LSS 10 (
    set "TBOK_AUDIT_BEARDSWEEPER_RECOMMENDED=1"
    set "TBOK_AUDIT_BEARDSWEEPER_REASON=System drive has only !CurrentFreePercent! percent free space."
    call :AuditRecordReview "System-drive free space" "!CurrentFreePercent! percent free. BeardSweeper is recommended. Storage expansion should also be considered."
) else if !CurrentFreePercentInt! LSS 20 (
    set "TBOK_AUDIT_BEARDSWEEPER_RECOMMENDED=1"
    set "TBOK_AUDIT_BEARDSWEEPER_REASON=System drive has !CurrentFreePercent! percent free space."
    call :AuditRecordReview "System-drive free space" "!CurrentFreePercent! percent free. BeardSweeper is recommended."
) else (
    set "TBOK_AUDIT_BEARDSWEEPER_RECOMMENDED=0"
    set "TBOK_AUDIT_BEARDSWEEPER_REASON=System drive has !CurrentFreePercent! percent free space."
    call :AuditRecordPass "System-drive free space is !CurrentFreePercent! percent and meets the 20 percent health threshold."
)

:: TRIM/DeleteNotify.
if "!CurrentTrimNTFS!"=="0" (
    call :AuditRecordPass "NTFS delete notification and TRIM support are enabled."
) else if "!CurrentTrimNTFS!"=="1" (
    call :AuditRecordReview "NTFS delete notification" "DisableDeleteNotify is 1. Confirm whether the storage stack supports TRIM."
) else (
    call :AuditRecordUnknown "NTFS delete notification" "FSUTIL did not return a recognized NTFS state."
)

:: TCP autotuning.
if /I "!CurrentAutoTuning!"=="Normal" (
    call :AuditRecordPass "TCP receive-window autotuning is Normal."
) else if /I "!CurrentAutoTuning!"=="Disabled" (
    call :AuditRecordChange "TCP receive-window autotuning" "Disabled" "Normal" "OPTIMIZE" "Network"
) else if /I "!CurrentAutoTuning!"=="Restricted" (
    call :AuditRecordChange "TCP receive-window autotuning" "Restricted" "Normal" "OPTIMIZE" "Network"
) else if /I "!CurrentAutoTuning!"=="HighlyRestricted" (
    call :AuditRecordChange "TCP receive-window autotuning" "HighlyRestricted" "Normal" "OPTIMIZE" "Network"
) else if /I "!CurrentAutoTuning!"=="UNKNOWN" (
    call :AuditRecordUnknown "TCP receive-window autotuning" "Get-NetTCPSetting failed."
) else (
    call :AuditRecordReview "TCP receive-window autotuning" "Current state is !CurrentAutoTuning! and is intentionally not auto-corrected."
)

:: Receive Side Scaling.
if /I "!CurrentRssSupported!"=="UNKNOWN" (
    call :AuditRecordUnknown "Receive Side Scaling" "RSS capability could not be queried."
) else if /I "!CurrentRssDisabled!"=="UNKNOWN" (
    call :AuditRecordUnknown "Receive Side Scaling" "RSS enabled state could not be queried."
) else if "!CurrentRssSupported!"=="0" (
    call :AuditRecordReview "Receive Side Scaling" "No connected physical adapter exposed RSS capability. No RSS change is recommended."
) else if not "!CurrentRssDisabled!"=="0" (
    call :AuditRecordChange "Receive Side Scaling" "!CurrentRssDisabled! capable connected adapter or adapters have RSS disabled" "Enabled on all capable connected adapters" "OPTIMIZE" "Network"
) else (
    call :AuditRecordPass "RSS is enabled on all capable connected physical adapters."
)

:: Enabled startup-item review threshold.
if /I "!CurrentStartupCount!"=="UNKNOWN" (
    call :AuditRecordUnknown "Enabled startup applications" "Enabled startup state could not be evaluated."
) else if not defined CurrentStartupCount (
    call :AuditRecordUnknown "Enabled startup applications" "The enabled startup count was not returned."
) else if !CurrentStartupCount! GEQ 20 (
    call :AuditRecordReview "Enabled startup applications" "!CurrentStartupCount! enabled startup items were found. Review the detailed enabled startup inventory in this log before disabling third-party entries."
) else (
    call :AuditRecordPass "Enabled startup-item count is !CurrentStartupCount! and below the review threshold of 20."
)

:: HAGS is intentionally excluded from /AUDIT recommendation accounting.
:: /GAMING always ensures HwSchMode=2 after undo captures the original state.
exit /b 0

:AuditGraphicsState
call :AuditSectionHeader "GRAPHICS AND GAMING"

set "AuditGraphicsRC=0"

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $controllers = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop);" ^
    "    if ($controllers.Count -eq 0) {" ^
    "        Write-Output 'NOTICE: No video controllers were returned.';" ^
    "    };" ^
    "    foreach ($controller in $controllers) {" ^
    "        Write-Output ('GPU=' + $controller.Name);" ^
    "        Write-Output ('DriverVersion=' + $controller.DriverVersion);" ^
    "        Write-Output ('DriverDate=' + $controller.DriverDate);" ^
    "        Write-Output ('VideoProcessor=' + $controller.VideoProcessor);" ^
    "    };" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Graphics information could not be queried: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

if errorlevel 1 set "AuditGraphicsRC=1"

:: HAGS registry state is intentionally excluded from /AUDIT.
if "!AuditGraphicsRC!"=="1" exit /b 1
exit /b 0


:AuditHardwareProfile
call :AuditSectionHeader "HARDWARE PROFILE"

if not defined TBOK_SYSTEM_PROFILE_READY (
    call :GetSystemProfile
    if errorlevel 1 (
        call :LOG WARNING: Hardware profile could not be completed.
        exit /b 1
    )
)

call :LOG Installed physical memory: !TBOK_MEMORY_GB! GB
call :LOG System-drive classification: !TBOK_DRIVETYPE!
call :LOG Chassis classification: !CHASSISTYPE!

>>"!LOGFILE!" echo([%DATE% %TIME%] Installed physical memory detail: !TBOK_MEMORY_MB! MB

call :LOG Processor information:

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop |" ^
    "        Select-Object Name,Manufacturer,NumberOfCores,NumberOfLogicalProcessors,MaxClockSpeed |" ^
    "        Format-List;" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Processor information could not be queried: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

if errorlevel 1 (
    call :LOG WARNING: Processor information was incomplete.
    exit /b 1
)

call :LOG Computer product information:

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    Get-CimInstance -ClassName Win32_ComputerSystemProduct -ErrorAction Stop |" ^
    "        Select-Object Vendor,Name,Version,IdentifyingNumber |" ^
    "        Format-List;" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR: Computer product information could not be queried: ' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >>"%LOGFILE%" 2>&1

if errorlevel 1 (
    call :LOG WARNING: Computer product information was incomplete.
    exit /b 1
)
exit /b 0


:AuditMemoryFeatures
call :AuditSectionHeader "WINDOWS MEMORY FEATURES"

set "TBOK_AUDIT_MMA_FILE=%TEMP%\TBOK-AuditMMAgent-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"

set "AuditMemoryCompression="
set "AuditPageCombining="
set "AuditOperationAPI="
set "AuditAppLaunchPrefetch="
set "AuditAppPreLaunch="

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $mma = Get-MMAgent -ErrorAction Stop;" ^
    "    Write-Output ('MEMORY_COMPRESSION=' + $mma.MemoryCompression);" ^
    "    Write-Output ('PAGE_COMBINING=' + $mma.PageCombining);" ^
    "    Write-Output ('APP_LAUNCH_PREFETCH=' + $mma.ApplicationLaunchPrefetching);" ^
    "    Write-Output ('APP_PRELAUNCH=' + $mma.ApplicationPreLaunch);" ^
    "    Write-Output ('OPERATION_API=' + $mma.OperationAPI);" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR=' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >"!TBOK_AUDIT_MMA_FILE!" 2>&1

set "AuditMemoryFeaturesRC=!ERRORLEVEL!"

if exist "!TBOK_AUDIT_MMA_FILE!" (
    type "!TBOK_AUDIT_MMA_FILE!" >>"!LOGFILE!"

    for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_AUDIT_MMA_FILE!") do (
        if /I "%%A"=="MEMORY_COMPRESSION" set "AuditMemoryCompression=%%B"
        if /I "%%A"=="PAGE_COMBINING" set "AuditPageCombining=%%B"
        if /I "%%A"=="OPERATION_API" set "AuditOperationAPI=%%B"
        if /I "%%A"=="APP_LAUNCH_PREFETCH" set "AuditAppLaunchPrefetch=%%B"
        if /I "%%A"=="APP_PRELAUNCH" set "AuditAppPreLaunch=%%B"
    )

    del /q "!TBOK_AUDIT_MMA_FILE!" >nul 2>&1
)

set "TBOK_AUDIT_MMA_FILE="

if not "!AuditMemoryFeaturesRC!"=="0" (
    set "TBOK_AUDIT_CURRENT_MEMORY_COMPRESSION=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_PAGE_COMBINING=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_OPERATION_API=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_APP_LAUNCH_PREFETCH=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_APP_PRELAUNCH=UNKNOWN"

    call :LOG WARNING: MMAgent state could not be audited.
    exit /b 1
)

if not defined AuditMemoryCompression set "AuditMemoryCompression=UNKNOWN"
if not defined AuditPageCombining set "AuditPageCombining=UNKNOWN"
if not defined AuditOperationAPI set "AuditOperationAPI=UNKNOWN"
if not defined AuditAppLaunchPrefetch set "AuditAppLaunchPrefetch=UNKNOWN"
if not defined AuditAppPreLaunch set "AuditAppPreLaunch=UNKNOWN"

set "TBOK_AUDIT_CURRENT_MEMORY_COMPRESSION=!AuditMemoryCompression!"
set "TBOK_AUDIT_CURRENT_PAGE_COMBINING=!AuditPageCombining!"
set "TBOK_AUDIT_CURRENT_OPERATION_API=!AuditOperationAPI!"
set "TBOK_AUDIT_CURRENT_APP_LAUNCH_PREFETCH=!AuditAppLaunchPrefetch!"
set "TBOK_AUDIT_CURRENT_APP_PRELAUNCH=!AuditAppPreLaunch!"

call :LOG MMAgent effective state:
call :LOG   MemoryCompression=!TBOK_AUDIT_CURRENT_MEMORY_COMPRESSION!
call :LOG   PageCombining=!TBOK_AUDIT_CURRENT_PAGE_COMBINING!
call :LOG   OperationAPI=!TBOK_AUDIT_CURRENT_OPERATION_API!
call :LOG   ApplicationLaunchPrefetching=!TBOK_AUDIT_CURRENT_APP_LAUNCH_PREFETCH!
call :LOG   ApplicationPreLaunch=!TBOK_AUDIT_CURRENT_APP_PRELAUNCH!

exit /b 0


:AuditMemoryState
call :AuditSectionHeader "MEMORY STATE"
set "TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT="
set "TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT="
set "TBOK_AUDIT_MEMORY_STATE_FILE=%TEMP%\TBOK-AuditMemoryState-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
set "TBOK_LOG_CONSOLE_SUPPRESS=1"
call :CaptureMemorySnapshot "READ-ONLY WORKSTATION AUDIT"
set "AuditMemoryRC=!ERRORLEVEL!"
set "TBOK_LOG_CONSOLE_SUPPRESS="

if not "!AuditMemoryRC!"=="0" (
    set "TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT=UNKNOWN"
    call :LOG WARNING: The memory snapshot could not be completed.
    exit /b 1
)

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $os=Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop;" ^
    "    $memory=Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Memory -ErrorAction Stop;" ^
    "    $totalKb=[double]$os.TotalVisibleMemorySize;" ^
    "    $freeKb=[double]$os.FreePhysicalMemory;" ^
    "    if($totalKb -le 0){throw 'Total visible memory was zero.'};" ^
    "    $physicalPercent=[math]::Round(100-(($freeKb/$totalKb)/0.01));" ^
    "    $commitLimit=[double]$memory.CommitLimit;" ^
    "    $committed=[double]$memory.CommittedBytes;" ^
    "    if($commitLimit -le 0){throw 'Commit limit was zero.'};" ^
    "    $commitPercent=[math]::Round(($committed/$commitLimit)/0.01);" ^
    "    Write-Output ('PHYSICAL_USED_PERCENT=' + $physicalPercent);" ^
    "    Write-Output ('COMMIT_USED_PERCENT=' + $commitPercent);" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR=' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >"!TBOK_AUDIT_MEMORY_STATE_FILE!" 2>&1

set "AuditMemoryPressureRC=!ERRORLEVEL!"

if exist "!TBOK_AUDIT_MEMORY_STATE_FILE!" (
    for /f "usebackq tokens=1,2 delims==" %%A in ("!TBOK_AUDIT_MEMORY_STATE_FILE!") do (
        if /I "%%A"=="PHYSICAL_USED_PERCENT" (
            set "TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT=%%B"
        )
        if /I "%%A"=="COMMIT_USED_PERCENT" (
            set "TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT=%%B"
        )
        if /I "%%A"=="ERROR" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] ERROR: Memory-pressure audit failed: %%B
        )
    )
    del /q "!TBOK_AUDIT_MEMORY_STATE_FILE!" >nul 2>&1
)
set "TBOK_AUDIT_MEMORY_STATE_FILE="

if not "!AuditMemoryPressureRC!"=="0" (
    set "TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT=UNKNOWN"
    call :LOG WARNING: Memory-pressure values could not be calculated.
    exit /b 1
)
if not defined TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT (
    set "TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT=UNKNOWN"
)
if not defined TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT (
    set "TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT=UNKNOWN"
)
call :LOG Physical-memory utilization for comparison: !TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT! percent.
call :LOG Commit utilization for comparison: !TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT! percent.
exit /b 0

:AuditNetworkState
call :AuditSectionHeader "NETWORK PERFORMANCE"
set "TBOK_AUDIT_NETWORK_FILE=%TEMP%\TBOK-AuditNetwork-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
set "AuditAutoTuning="
set "AuditRssSupported="
set "AuditRssDisabled="

:: Preserve the native Windows TCP and interface information in the
:: detailed Audit logfile.
"%SystemRoot%\System32\netsh.exe" interface tcp show global >>"!LOGFILE!" 2>&1
set "AuditTCPRC=!ERRORLEVEL!"

"%SystemRoot%\System32\netsh.exe" interface show interface >>"!LOGFILE!" 2>&1
set "AuditInterfaceRC=!ERRORLEVEL!"

:: Collect the values required by the policy comparison once.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$failure=$false;" ^
    "try {" ^
    "    $tcp=Get-NetTCPSetting -SettingName Internet -ErrorAction Stop;" ^
    "    Write-Output ('AUTOTUNING=' + [string]$tcp.AutoTuningLevelLocal);" ^
    "} catch {" ^
    "    $native=(& netsh.exe interface tcp show global 2>$null | Out-String);if($native -match '(?im)Receive Window Auto-Tuning Level\s*:\s*normal'){Write-Output 'AUTOTUNING=Normal'}else{Write-Output 'AUTOTUNING=UNKNOWN'};" ^
    "    Write-Output ('ERROR=TCP settings query failed: ' + $_.Exception.Message);" ^
    "    Write-Output 'NOTICE=NetTCP CIM class unavailable; NETSH compatibility result was used.';" ^
    "};" ^
    "try {" ^
    "    $rssSupported=0;" ^
    "    $rssDisabled=0;" ^
    "    $adapters=@(Get-NetAdapter -Physical -ErrorAction Stop | Sort-Object Name);" ^
    "    if($adapters.Count -eq 0){" ^
    "        Write-Output 'DETAIL=No physical network adapters were returned.';" ^
    "    };" ^
    "    foreach($adapter in $adapters){" ^
    "        Write-Output ('DETAIL=Adapter=' + $adapter.Name + '; Status=' + $adapter.Status + '; LinkSpeed=' + $adapter.LinkSpeed + '; Description=' + $adapter.InterfaceDescription);" ^
    "        if($adapter.Status -ne 'Up'){" ^
    "            continue;" ^
    "        };" ^
    "        try {" ^
    "            $rss=Get-NetAdapterRss -Name $adapter.Name -ErrorAction Stop;" ^
    "            $rssSupported++;" ^
    "            if(-not $rss.Enabled){$rssDisabled++};" ^
    "            Write-Output ('DETAIL=RSS ' + $adapter.Name + ': Enabled=' + $rss.Enabled + '; Queues=' + $rss.NumberOfReceiveQueues + '; Profile=' + $rss.Profile);" ^
    "        } catch {" ^
    "            Write-Output ('DETAIL=RSS ' + $adapter.Name + ': Adapter does not expose configurable RSS state; no change is required.');" ^
    "        };" ^
    "    };" ^
    "    Write-Output ('RSS_SUPPORTED=' + $rssSupported);" ^
    "    Write-Output ('RSS_DISABLED=' + $rssDisabled);" ^
    "} catch {" ^
    "    Write-Output 'RSS_SUPPORTED=UNKNOWN';" ^
    "    Write-Output 'RSS_DISABLED=UNKNOWN';" ^
    "    Write-Output ('NOTICE=Detailed physical-adapter RSS state unavailable: ' + $_.Exception.Message);" ^
    "    $failure=$true;" ^
    "};" ^
    "if($failure){exit 1}else{exit 0}" >"!TBOK_AUDIT_NETWORK_FILE!" 2>&1

set "AuditAdapterRC=!ERRORLEVEL!"

if exist "!TBOK_AUDIT_NETWORK_FILE!" (
    for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_AUDIT_NETWORK_FILE!") do (
        if /I "%%A"=="AUTOTUNING" set "AuditAutoTuning=%%B"
        if /I "%%A"=="RSS_SUPPORTED" set "AuditRssSupported=%%B"
        if /I "%%A"=="RSS_DISABLED" set "AuditRssDisabled=%%B"
        if /I "%%A"=="DETAIL" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] %%B
        )
        if /I "%%A"=="ERROR" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] ERROR: %%B
        )
    )
    del /q "!TBOK_AUDIT_NETWORK_FILE!" >nul 2>&1
)

set "TBOK_AUDIT_NETWORK_FILE="

if not defined AuditAutoTuning set "AuditAutoTuning=UNKNOWN"
if not defined AuditRssSupported set "AuditRssSupported=UNKNOWN"
if not defined AuditRssDisabled set "AuditRssDisabled=UNKNOWN"

set "TBOK_AUDIT_CURRENT_AUTOTUNING=!AuditAutoTuning!"
set "TBOK_AUDIT_CURRENT_RSS_SUPPORTED=!AuditRssSupported!"
set "TBOK_AUDIT_CURRENT_RSS_DISABLED=!AuditRssDisabled!"

call :LOG TCP AutoTuning: !TBOK_AUDIT_CURRENT_AUTOTUNING!
call :LOG RSS-capable connected physical adapters: !TBOK_AUDIT_CURRENT_RSS_SUPPORTED!
call :LOG RSS-capable connected adapters with RSS disabled: !TBOK_AUDIT_CURRENT_RSS_DISABLED!

set "AuditNetworkFailure=0"

if not "!AuditTCPRC!"=="0" (
    call :LOG WARNING: TCP global configuration could not be queried through NETSH.
    set "AuditNetworkFailure=1"
)
if not "!AuditInterfaceRC!"=="0" (
    call :LOG WARNING: Network-interface state could not be queried.
    set "AuditNetworkFailure=1"
)
if not "!AuditAdapterRC!"=="0" (
    call :LOG WARNING: Network performance state could not be fully audited.
    set "AuditNetworkFailure=1"
)
if "!AuditNetworkFailure!"=="1" exit /b 1

exit /b 0

:AuditOneService
setlocal DisableDelayedExpansion
set "AuditService=%~1"
set "AuditServiceFile=%TEMP%\TBOK-ServiceAudit-%RANDOM%-%RANDOM%.txt"

"%SystemRoot%\System32\sc.exe" query "%AuditService%" >"%AuditServiceFile%" 2>&1
set "AuditQueryRC=%ERRORLEVEL%"

if not "%AuditQueryRC%"=="0" (
    if exist "%AuditServiceFile%" del /q "%AuditServiceFile%" >nul 2>&1

    if /I "%AuditService%"=="SysMain" (
        endlocal
        set "TBOK_AUDIT_CURRENT_SYSMAIN_START=UNKNOWN"
        set "TBOK_AUDIT_CURRENT_SYSMAIN_STATE=UNKNOWN"
        call :LOG WARNING: SysMain is not installed or could not be queried.
        exit /b 1
    )
    endlocal
    call :LOG NOTICE: Service %~1 is not installed or could not be queried.
    exit /b 0
)
call :LOG Service: %~1

"%SystemRoot%\System32\sc.exe" qc "%AuditService%" >>"%AuditServiceFile%" 2>&1
set "AuditQCRC=%ERRORLEVEL%"

"%SystemRoot%\System32\findstr.exe" /I /C:"STATE" /C:"START_TYPE" "%AuditServiceFile%" >>"%LOGFILE%" 2>&1
set "AuditFindRC=%ERRORLEVEL%"

if /I "%AuditService%"=="SysMain" (
    set "AuditSysMainState="
    set "AuditSysMainStart="

    for /f "tokens=4" %%A in ('findstr /I /C:"STATE" "%AuditServiceFile%" 2^>nul') do (
        set "AuditSysMainState=%%A"
    )
    for /f "tokens=4" %%A in ('findstr /I /C:"START_TYPE" "%AuditServiceFile%" 2^>nul') do (
        set "AuditSysMainStart=%%A"
    )
)
if /I "%AuditService%"=="SysMain" (
    if not defined AuditSysMainState set "AuditSysMainState=UNKNOWN"
    if not defined AuditSysMainStart set "AuditSysMainStart=UNKNOWN"

    if /I "%AuditSysMainStart%"=="AUTO_START" set "AuditSysMainStart=Automatic"
    if /I "%AuditSysMainStart%"=="DEMAND_START" set "AuditSysMainStart=Manual"
    if /I "%AuditSysMainStart%"=="DISABLED" set "AuditSysMainStart=Disabled"
    if /I "%AuditSysMainState%"=="RUNNING" set "AuditSysMainState=Running"
    if /I "%AuditSysMainState%"=="STOPPED" set "AuditSysMainState=Stopped"
)
if exist "%AuditServiceFile%" del /q "%AuditServiceFile%" >nul 2>&1

if not "%AuditQCRC%"=="0" (
    endlocal
    call :LOG WARNING: Startup configuration could not be read for service %~1.
    exit /b 1
)
if not "%AuditFindRC%"=="0" (
    endlocal
    call :LOG WARNING: State details were not returned for service %~1.
    exit /b 1
)
if /I "%AuditService%"=="SysMain" (
    for /f "tokens=1,2 delims=|" %%A in ("%AuditSysMainStart%|%AuditSysMainState%") do (
        endlocal
        set "TBOK_AUDIT_CURRENT_SYSMAIN_START=%%A"
        set "TBOK_AUDIT_CURRENT_SYSMAIN_STATE=%%B"
    )
    exit /b 0
)
endlocal
exit /b 0


:AuditOperatingSystem
setlocal EnableExtensions EnableDelayedExpansion

call :AuditSectionHeader "OPERATING SYSTEM"
set "AuditOSName="
set "AuditDisplayVersion="
set "AuditBuild="
set "AuditEdition="
set "AuditInstallType="

for /f "usebackq delims=" %%A in (`powershell.exe -NoLogo -NoProfile -NonInteractive -Command "try{(Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).Caption}catch{exit 1}" 2^>nul`) do (
    set "AuditOSName=%%A"
)

for /f "tokens=2,*" %%A in ('REG QUERY "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v DisplayVersion /reg:64 2^>nul') do (
    set "AuditDisplayVersion=%%B"
)

for /f "tokens=2,*" %%A in ('REG QUERY "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v CurrentBuildNumber /reg:64 2^>nul') do (
    set "AuditBuild=%%B"
)

for /f "tokens=2,*" %%A in ('REG QUERY "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v EditionID /reg:64 2^>nul') do (
    set "AuditEdition=%%B"
)

for /f "tokens=2,*" %%A in ('REG QUERY "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion" /v InstallationType /reg:64 2^>nul') do (
    set "AuditInstallType=%%B"
)

if not defined AuditOSName (
    endlocal
    call :LOG WARNING: Windows product information could not be read.
    exit /b 1
)

call :LOG OS name: !AuditOSName!
call :LOG Display version: !AuditDisplayVersion!
call :LOG Build: !AuditBuild!
call :LOG Edition: !AuditEdition!
call :LOG Installation type: !AuditInstallType!
call :LOG Command processor version:

ver >>"%LOGFILE%" 2>&1

endlocal
exit /b 0


:AuditPageFileState
call :AuditSectionHeader "PAGE-FILE CONFIGURATION"

set "TBOK_AUDIT_PAGEFILE_FILE=%TEMP%\TBOK-AuditPageFile-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"

set "AuditAutoPageFile="
set "AuditPageFileName="
set "AuditPageFileInitial="
set "AuditPageFileMaximum="

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $computer = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop;" ^
    "    Write-Output ('AUTO_PAGEFILE=' + $computer.AutomaticManagedPagefile);" ^
    "" ^
    "    $settings = @(Get-CimInstance -ClassName Win32_PageFileSetting -ErrorAction SilentlyContinue);" ^
    "" ^
    "    if ($settings.Count -eq 0) {" ^
    "        Write-Output 'PAGEFILE_NAME=NONE';" ^
    "        Write-Output 'PAGEFILE_INITIAL=UNKNOWN';" ^
    "        Write-Output 'PAGEFILE_MAXIMUM=UNKNOWN';" ^
    "        Write-Output 'DETAIL=No explicit Win32_PageFileSetting entries were returned.';" ^
    "    } elseif ($settings.Count -eq 1) {" ^
    "        $setting = $settings[0];" ^
    "        Write-Output ('PAGEFILE_NAME=' + $setting.Name);" ^
    "        Write-Output ('PAGEFILE_INITIAL=' + $setting.InitialSize);" ^
    "        Write-Output ('PAGEFILE_MAXIMUM=' + $setting.MaximumSize);" ^
    "        Write-Output ('DETAIL=PageFileSetting=' + $setting.Name + '; InitialMB=' + $setting.InitialSize + '; MaximumMB=' + $setting.MaximumSize);" ^
    "    } else {" ^
    "        Write-Output 'PAGEFILE_NAME=MULTIPLE';" ^
    "        Write-Output 'PAGEFILE_INITIAL=UNKNOWN';" ^
    "        Write-Output 'PAGEFILE_MAXIMUM=UNKNOWN';" ^
    "        foreach ($setting in $settings) {" ^
    "            Write-Output ('DETAIL=PageFileSetting=' + $setting.Name + '; InitialMB=' + $setting.InitialSize + '; MaximumMB=' + $setting.MaximumSize);" ^
    "        };" ^
    "    };" ^
    "" ^
    "    $usageEntries = @(Get-CimInstance -ClassName Win32_PageFileUsage -ErrorAction SilentlyContinue);" ^
    "" ^
    "    if ($usageEntries.Count -eq 0) {" ^
    "        Write-Output 'DETAIL=No active page-file usage entries were returned.';" ^
    "    } else {" ^
    "        foreach ($usage in $usageEntries) {" ^
    "            Write-Output ('DETAIL=PageFileUsage=' + $usage.Name + '; AllocatedMB=' + $usage.AllocatedBaseSize + '; CurrentMB=' + $usage.CurrentUsage + '; PeakMB=' + $usage.PeakUsage);" ^
    "        };" ^
    "    };" ^
    "" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR=' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >"!TBOK_AUDIT_PAGEFILE_FILE!" 2>&1

set "AuditPageFileRC=!ERRORLEVEL!"

if exist "!TBOK_AUDIT_PAGEFILE_FILE!" (
    for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_AUDIT_PAGEFILE_FILE!") do (
        if /I "%%A"=="AUTO_PAGEFILE" set "AuditAutoPageFile=%%B"
        if /I "%%A"=="PAGEFILE_NAME" set "AuditPageFileName=%%B"
        if /I "%%A"=="PAGEFILE_INITIAL" set "AuditPageFileInitial=%%B"
        if /I "%%A"=="PAGEFILE_MAXIMUM" set "AuditPageFileMaximum=%%B"

        if /I "%%A"=="DETAIL" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] %%B
        )

        if /I "%%A"=="ERROR" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] ERROR: Page-file audit failed: %%B
        )
    )

    del /q "!TBOK_AUDIT_PAGEFILE_FILE!" >nul 2>&1
)

set "TBOK_AUDIT_PAGEFILE_FILE="

if not "!AuditPageFileRC!"=="0" (
    set "TBOK_AUDIT_CURRENT_AUTO_PAGEFILE=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_PAGEFILE_NAME=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_PAGEFILE_INITIAL=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_PAGEFILE_MAXIMUM=UNKNOWN"

    call :LOG WARNING: Page-file configuration could not be fully audited.
    exit /b 1
)

if not defined AuditAutoPageFile set "AuditAutoPageFile=UNKNOWN"
if not defined AuditPageFileName set "AuditPageFileName=UNKNOWN"
if not defined AuditPageFileInitial set "AuditPageFileInitial=UNKNOWN"
if not defined AuditPageFileMaximum set "AuditPageFileMaximum=UNKNOWN"

set "TBOK_AUDIT_CURRENT_AUTO_PAGEFILE=!AuditAutoPageFile!"
set "TBOK_AUDIT_CURRENT_PAGEFILE_NAME=!AuditPageFileName!"
set "TBOK_AUDIT_CURRENT_PAGEFILE_INITIAL=!AuditPageFileInitial!"
set "TBOK_AUDIT_CURRENT_PAGEFILE_MAXIMUM=!AuditPageFileMaximum!"

call :LOG AutomaticManagedPagefile=!TBOK_AUDIT_CURRENT_AUTO_PAGEFILE!
call :LOG PageFileSetting name=!TBOK_AUDIT_CURRENT_PAGEFILE_NAME!
call :LOG PageFileSetting initial MB=!TBOK_AUDIT_CURRENT_PAGEFILE_INITIAL!
call :LOG PageFileSetting maximum MB=!TBOK_AUDIT_CURRENT_PAGEFILE_MAXIMUM!

exit /b 0


:AuditPowerState
call :AuditSectionHeader "POWER CONFIGURATION"
set "AuditPowerPlan="
set "AuditPowerPlanRC=1"

:: Capture the active plan's friendly name while preserving the complete
:: POWERCFG output in the detailed logfile.
for /f "usebackq delims=" %%A in (`powercfg.exe /getactivescheme 2^>nul`) do (
    set "AuditPowerLine=%%A"
    >>"!LOGFILE!" echo([!DATE! !TIME!] %%A

    for /f "tokens=2 delims=()" %%P in ("%%A") do (
        set "AuditPowerPlan=%%P"
    )

    set "AuditPowerPlanRC=0"
)
if not "!AuditPowerPlanRC!"=="0" (
    set "TBOK_AUDIT_CURRENT_POWER_PLAN=UNKNOWN"
    call :LOG WARNING: Active power plan could not be queried.
) else if not defined AuditPowerPlan (
    set "TBOK_AUDIT_CURRENT_POWER_PLAN=UNKNOWN"
    call :LOG WARNING: Active power plan name could not be parsed.
    set "AuditPowerPlanRC=1"
) else (
    REM Trim leading/trailing spaces from the friendly plan name.
    for /f "tokens=*" %%P in ("!AuditPowerPlan!") do (
        set "AuditPowerPlan=%%P"
    )
    set "TBOK_AUDIT_CURRENT_POWER_PLAN=!AuditPowerPlan!"
    call :LOG Active power plan: !TBOK_AUDIT_CURRENT_POWER_PLAN!
)
:: Capture current hibernation state for the Audit comparison.
set "AuditHibernateValue="

for /f "tokens=3" %%A in ('REG QUERY "HKLM\SYSTEM\CurrentControlSet\Control\Power" /v HibernateEnabled /reg:64 2^>nul ^| findstr /I /C:"HibernateEnabled"') do (
    set "AuditHibernateValue=%%A"
)

if not defined AuditHibernateValue (
    set "TBOK_AUDIT_CURRENT_HIBERNATION=UNKNOWN"
    call :LOG WARNING: Hibernation state could not be determined.
) else (
    call :DwordValuesMatch "!AuditHibernateValue!" "0"

    if not errorlevel 1 (
        set "TBOK_AUDIT_CURRENT_HIBERNATION=Disabled"
    ) else (
        set "TBOK_AUDIT_CURRENT_HIBERNATION=Enabled"
    )

    call :LOG Hibernation state: !TBOK_AUDIT_CURRENT_HIBERNATION!
)
:: Capture Processor Performance Boost Mode for the same chassis-aware
:: comparison used by Gaming: laptop=5 plugged in and 4 on battery, desktop=5,
:: virtual machines and unknown chassis=preserved.
set "AuditBoostAC="
set "AuditBoostDC="
set "TBOK_AUDIT_CURRENT_BOOST_AC=UNKNOWN"
set "TBOK_AUDIT_CURRENT_BOOST_DC=UNKNOWN"
"%SystemRoot%\System32\powercfg.exe" /qh SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE >>"!LOGFILE!" 2>&1
for /f "tokens=6" %%A in ('powercfg.exe /qh SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 2^>nul ^| findstr /I /C:"Current AC Power Setting Index"') do set "AuditBoostAC=%%A"
for /f "tokens=6" %%A in ('powercfg.exe /qh SCHEME_CURRENT SUB_PROCESSOR PERFBOOSTMODE 2^>nul ^| findstr /I /C:"Current DC Power Setting Index"') do set "AuditBoostDC=%%A"
if defined AuditBoostAC set "TBOK_AUDIT_CURRENT_BOOST_AC=!AuditBoostAC!"
if defined AuditBoostDC set "TBOK_AUDIT_CURRENT_BOOST_DC=!AuditBoostDC!"
if not defined AuditBoostAC call :LOG NOTICE: Processor Performance Boost Mode AC state was unavailable or hidden.
:: Capture Core Parking minimum-core policy. A value of 100 percent means
:: the Core Parking algorithm is disabled for the active power scheme.
set "AuditCoreParkingAC="
set "AuditCoreParkingDC="
set "TBOK_AUDIT_CURRENT_CORE_PARKING_AC=UNKNOWN"
set "TBOK_AUDIT_CURRENT_CORE_PARKING_DC=UNKNOWN"
"%SystemRoot%\System32\powercfg.exe" /qh SCHEME_CURRENT SUB_PROCESSOR CPMINCORES >>"!LOGFILE!" 2>&1
for /f "tokens=6" %%A in ('powercfg.exe /qh SCHEME_CURRENT SUB_PROCESSOR CPMINCORES 2^>nul ^| findstr /I /C:"Current AC Power Setting Index"') do set /a "AuditCoreParkingAC=%%A"
for /f "tokens=6" %%A in ('powercfg.exe /qh SCHEME_CURRENT SUB_PROCESSOR CPMINCORES 2^>nul ^| findstr /I /C:"Current DC Power Setting Index"') do set /a "AuditCoreParkingDC=%%A"
if defined AuditCoreParkingAC set "TBOK_AUDIT_CURRENT_CORE_PARKING_AC=!AuditCoreParkingAC!"
if defined AuditCoreParkingDC set "TBOK_AUDIT_CURRENT_CORE_PARKING_DC=!AuditCoreParkingDC!"
if not defined AuditCoreParkingAC call :LOG NOTICE: Core Parking minimum-core AC state was unavailable or hidden.

set "AuditPowerLine="
set "AuditPowerPlan="
if not "!AuditPowerPlanRC!"=="0" exit /b 1
exit /b 0


:AuditPrefetchState
setlocal EnableExtensions EnableDelayedExpansion
call :AuditSectionHeader "PREFETCH AND APPLICATION PRELAUNCH"
set "AuditPrefetchPath=HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters"
set "AuditPrefetcher="
set "AuditSuperfetch="
for /f "tokens=3" %%A in ('REG QUERY "!AuditPrefetchPath!" /v EnablePrefetcher /reg:64 2^>nul ^| findstr /I /C:"EnablePrefetcher"') do (
    set "AuditPrefetcher=%%A"
)
for /f "tokens=3" %%A in ('REG QUERY "!AuditPrefetchPath!" /v EnableSuperfetch /reg:64 2^>nul ^| findstr /I /C:"EnableSuperfetch"') do (
    set "AuditSuperfetch=%%A"
)
if defined AuditPrefetcher (
    call :LOG EnablePrefetcher: !AuditPrefetcher!
) else (
    call :LOG EnablePrefetcher: Not explicitly configured.
    set "AuditPrefetcher=UNSET"
)
if defined AuditSuperfetch (
    call :LOG EnableSuperfetch / Application PreLaunch: !AuditSuperfetch!
) else (
    call :LOG EnableSuperfetch / Application PreLaunch: Not explicitly configured.
    set "AuditSuperfetch=UNSET"
)
for /f "tokens=1,2 delims=|" %%A in ("!AuditPrefetcher!|!AuditSuperfetch!") do (
    endlocal
    set "TBOK_AUDIT_CURRENT_PREFETCHER=%%A"
    set "TBOK_AUDIT_CURRENT_SUPERFETCH=%%B"
)
exit /b 0


:AuditRegistryOptimizationState
:: Complete static non-optional Optimization and Gaming registry comparison.
:: Hardware-detected targets are compared by state-aware audit helpers.
call :AuditSectionHeader "OPTIMIZE AND GAMING TARGET VERIFICATION"
set "TBOK_AUDIT_REGISTRY_CHECKS=0"
set "TBOK_AUDIT_REGISTRY_CHANGES=0"
set "TBOK_REG_AUDIT_PLAN=%TEMP%\TBOK-RegistryAuditPlan-%COMPUTERNAME%-%RANDOM%-%RANDOM%.tsv"
set "TBOK_REG_AUDIT_RESULTS=%TEMP%\TBOK-RegistryAuditResults-%COMPUTERNAME%-%RANDOM%-%RANDOM%.tsv"
set "TBOK_REG_AUDIT_BATCH=1"
call :ResolveSettingGates
call :ShowAnalysisProgress 87 "Preparing typed registry comparison plan"
>"!TBOK_REG_AUDIT_PLAN!" type nul
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "LaunchTo" "REG_DWORD" "1" "Explorer LaunchTo for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications" "GlobalUserDisabled" "REG_DWORD" "1" "GlobalUserDisabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\GameBar" "AutoGameModeEnabled" "REG_DWORD" "1" "AutoGameModeEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings" "TaskbarEndTask" "REG_DWORD" "1" "TaskbarEndTask for HKCU" "OPTIMIZE"
:: Optimize applies the classic context-menu key, and Tools option 2 lets the user
:: switch modes afterwards, so the context-menu choice is not audited.
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Search" "BingSearchEnabled" "REG_DWORD" "0" "BingSearchEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "Start_Layout" "REG_DWORD" "1" "Start_Layout Expanded Pinning for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Control Panel\Desktop" "MenuShowDelay" "REG_SZ" "10" "MenuShowDelay 10ms for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" "VisualFXSetting" "REG_DWORD" "3" "VisualFXSetting for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarAnimations" "REG_DWORD" "0" "TaskbarAnimations for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarAI" "REG_DWORD" "0" "TaskbarAI for HKCU" "OPTIMIZE"
if %TBOK_OS_BUILD% LSS 26100 call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ShowCopilotButton" "REG_DWORD" "0" "ShowCopilotButton for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ListviewAlphaSelect" "REG_DWORD" "1" "ListViewAlphaSelect for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ListviewShadow" "REG_DWORD" "1" "ListViewShadow for HKCU" "OPTIMIZE"
if %TBOK_OS_BUILD% GEQ 22000 if %TBOK_OS_BUILD% LSS 22631 call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "TaskbarMn" "REG_DWORD" "0" "TaskbarMn for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Control Panel\Desktop" "DragFullWindows" "REG_SZ" "1" "DragFullWindows for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Control Panel\Desktop\WindowMetrics" "MinAnimate" "REG_SZ" "0" "MinAnimate for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Control Panel\Keyboard" "KeyboardDelay" "REG_SZ" "0" "KeyboardDelay for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\DWM" "EnableAeroPeek" "REG_DWORD" "0" "DisableAeroPeek for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Policies\Microsoft\Windows\Explorer" "DisableSearchBoxSuggestions" "REG_DWORD" "1" "DisableSearchBoxSuggestions for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ShowSyncProviderNotifications" "REG_DWORD" "0" "ShowSyncProviderNotifications for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "Start_AccountNotifications" "REG_DWORD" "0" "Start_AccountNotifications for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement" "ScoobeSystemSettingEnabled" "REG_DWORD" "0" "ScoobeSystemSettingEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "RotatingLockScreenOverlayEnabled" "REG_DWORD" "0" "RotatingLockScreenOverlayEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo" "Enabled" "REG_DWORD" "0" "AdvertisingInfo Disabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-310093Enabled" "REG_DWORD" "0" "SubscribedContent-310093Enabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338387Enabled" "REG_DWORD" "0" "SubscribedContent-338387Enabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-353694Enabled" "REG_DWORD" "0" "SubscribedContent-353694Enabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-353696Enabled" "REG_DWORD" "0" "SubscribedContent-353696Enabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SystemPaneSuggestionsEnabled" "REG_DWORD" "0" "SystemPaneSuggestionsEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338388Enabled" "REG_DWORD" "0" "SubscribedContent-338388Enabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338389Enabled" "REG_DWORD" "0" "SubscribedContent-338389Enabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-338393Enabled" "REG_DWORD" "0" "SubscribedContent-338393Enabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SubscribedContent-353698Enabled" "REG_DWORD" "0" "SubscribedContent-353698Enabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "SilentInstalledAppsEnabled" "REG_DWORD" "0" "SilentInstalledAppsEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "ContentDeliveryAllowed" "REG_DWORD" "0" "ContentDeliveryAllowed for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "OemPreInstalledAppsEnabled" "REG_DWORD" "0" "OemPreInstalledAppsEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "PreInstalledAppsEnabled" "REG_DWORD" "0" "PreInstalledAppsEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager" "PreInstalledAppsEverEnabled" "REG_DWORD" "0" "PreInstalledAppsEverEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Siuf\Rules" "NumberOfSIUFInPeriod" "REG_DWORD" "0" "NumberOfSIUFInPeriod for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "ABSENT" "HKCU\SOFTWARE\Microsoft\Siuf\Rules" "PeriodInNanoSeconds" "" "" "Delete PeriodInNanoSeconds for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Policies\Microsoft\Windows\CloudContent" "DisableTailoredExperiencesWithDiagnosticData" "REG_DWORD" "1" "DisableTailoredExperiencesWithDiagnosticData for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager" "EnthusiastMode" "REG_DWORD" "1" "EnthusiastMode for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "Start_IrisRecommendations" "REG_DWORD" "0" "Start_IrisRecommendations HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Privacy" "TailoredExperiencesWithDiagnosticDataEnabled" "REG_DWORD" "0" "TailoredExperiencesWithDiagnosticDataEnabled for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ShowTaskViewButton" "REG_DWORD" "0" "ShowTaskViewButton for HKCU" "OPTIMIZE"
if %TBOK_OS_BUILD% LSS 22000 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced\People" "PeopleBand" "REG_DWORD" "0" "PeopleBand for HKCU" "OPTIMIZE"
if %TBOK_OS_BUILD% LSS 22000 call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" "HideSCAMeetNow" "REG_DWORD" "1" "HideSCAMeetNow for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\Search" "SearchboxTaskbarMode" "REG_DWORD" "1" "SearchboxTaskbarMode for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Microsoft\Windows\CurrentVersion\CrossDeviceResume\Configuration" "IsResumeAllowed" "REG_DWORD" "0" "IsResumeAllowed for HKCU" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKCU\Software\Policies\Microsoft\Windows\WindowsCopilot" "TurnOffWindowsCopilot" "REG_DWORD" "1" "TurnOffWindowsCopilot for HKCU" "OPTIMIZE"
if %TBOK_OS_BUILD% LSS 26100 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsCopilot" "AllowCopilotRuntime" "REG_DWORD" "0" "AllowCopilotRuntime for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE15 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\15.0\Outlook\Options\Mail" "EnableLogging" "REG_DWORD" "0" "EnableLogging Office 15.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\16.0\Outlook\Options\Mail" "EnableLogging" "REG_DWORD" "0" "EnableLogging Office 16.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE15 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\15.0\Outlook\Options\Calendar" "EnableCalendarLogging" "REG_DWORD" "0" "EnableCalendarLogging Office 15.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\16.0\Outlook\Options\Calendar" "EnableCalendarLogging" "REG_DWORD" "0" "EnableCalendarLogging Office 16.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE15 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\15.0\Word\Options" "EnableLogging" "REG_DWORD" "0" "EnableLogging Word 15.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\16.0\Word\Options" "EnableLogging" "REG_DWORD" "0" "EnableLogging Word 16.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE15 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Policies\Microsoft\Office\15.0\OSM" "EnableLogging" "REG_DWORD" "0" "Enable Logging OSM 15.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Policies\Microsoft\Office\16.0\OSM" "EnableLogging" "REG_DWORD" "0" "Enable Logging OSM 16.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE15 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Policies\Microsoft\Office\15.0\OSM" "EnableUpload" "REG_DWORD" "0" "EnableUpload OSM 15.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Policies\Microsoft\Office\16.0\OSM" "EnableUpload" "REG_DWORD" "0" "EnableUpload OSM 16.0 for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE15 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\15.0\Common" "QMEnable" "REG_DWORD" "0" "Office 15.0 QMEnable for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\16.0\Common" "QMEnable" "REG_DWORD" "0" "Office 16.0 QMEnable for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE15 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\15.0\Common\Feedback" "Enabled" "REG_DWORD" "0" "Office 15.0 Feedback for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\16.0\Common\Feedback" "Enabled" "REG_DWORD" "0" "Office 16.0 Feedback for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\Common\ClientTelemetry" "DisableTelemetry" "REG_DWORD" "1" "Disable Common Telemetry for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\16.0\Common\ClientTelemetry" "DisableTelemetry" "REG_DWORD" "1" "Office 16 Client Telemetry for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\Common\ClientTelemetry" "VerboseLogging" "REG_DWORD" "0" "Common ClientTelemetry for HKCU" "OPTIMIZE"
if defined TBOK_OFFICE16 call :AuditRegistryTarget "VALUE" "HKCU\SOFTWARE\Microsoft\Office\16.0\Common\ClientTelemetry" "VerboseLogging" "REG_DWORD" "0" "Office 16 VerboseLogging for HKCU" "OPTIMIZE"
::call :AuditRegistryTarget "VALUE" "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" "HwSchMode" "REG_DWORD" "2" "Hardware Accelerated GPU Scheduling mode" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\Device Metadata" "PreventDeviceMetadataFromNetwork" "REG_DWORD" "1" "PreventDeviceMetadataFromNetwork" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "DisablePrivacyExperience" "REG_DWORD" "1" "OOBE policy DisablePrivacyExperience" "OPTIMIZE"
::call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "BypassNRO" "REG_DWORD" "1" "BypassNRO policy" "OPTIMIZE"
::call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "SkipMachineOOBE" "REG_DWORD" "1" "SkipMachineOOBE" "OPTIMIZE"
::call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "DisableVoice" "REG_DWORD" "1" "DisableVoice" "OPTIMIZE"
::call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "PrivacyConsentStatus" "REG_DWORD" "1" "PrivacyConsentStatus" "OPTIMIZE"
::call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "Protectyourpc" "REG_DWORD" "3" "ProtectYourPC" "OPTIMIZE"
::call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE" "HideEULAPage" "REG_DWORD" "1" "HideEULAPage" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\Personalization" "NoLockScreen" "REG_DWORD" "0" "NoLockScreen" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Scan" "ScanAvgCPULoadFactor" "REG_DWORD" "25" "Defender ScanAvgCPULoadFactor" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "AllowStorageSenseGlobal" "REG_DWORD" "1" "AllowStorageSenseGlobal" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "AllowStorageSenseTemporaryFilesCleanup" "REG_DWORD" "1" "AllowStorageSenseTemporaryFilesCleanup" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "ConfigStorageSenseGlobalCadence" "REG_DWORD" "0" "Storage Sense cadence" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\StorageSense" "ConfigStorageSenseRecycleBinCleanupThreshold" "REG_DWORD" "30" "Recycle Bin cleanup threshold" "OPTIMIZE"
if not defined TBOK_DOMAIN_JOINED call :DetectEnterpriseSKU
if "!TBOK_DOMAIN_JOINED!"=="1" (
    call :AuditRecordPass "Domain or Microsoft Entra ID joined PC: diagnostic-data policy is left to the organization."
) else if /I "!TBOK_WINDOWS_INSIDER_STATE!"=="NotActive" (
    REM call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "AllowDesktopAnalyticsProcessing" "REG_DWORD" "0" "AllowDesktopAnalyticsProcessing" "OPTIMIZE"
    call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" "REG_DWORD" "0" "DataCollection policy AllowTelemetry" "OPTIMIZE"
    call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Wow6432Node\Policies\Microsoft\Windows\DataCollection" "AllowTelemetry" "REG_DWORD" "0" "Wow6432Node DataCollection policy AllowTelemetry" "OPTIMIZE"
    call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" "AllowTelemetry" "REG_DWORD" "0" "CurrentVersion DataCollection AllowTelemetry" "OPTIMIZE"
    call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "DoNotShowFeedbackNotifications" "REG_DWORD" "1" "DoNotShowFeedbackNotifications" "OPTIMIZE"
    call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "DiagTrack" "REG_DWORD" "0" "DiagTrack" "OPTIMIZE"
    call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Windows\DataCollection" "LimitEnhancedDiagnosticDataWindowsAnalytics" "REG_DWORD" "1" "LimitEnhancedDiagnosticDataWindowsAnalytics" "OPTIMIZE"
) else (
    call :AuditRecordPass "Windows Insider prerequisites are protected; diagnostic-data policy targets are intentionally excluded."
)
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo" "DisabledByGroupPolicy" "REG_DWORD" "1" "DisabledByGroupPolicy" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting" "Disabled" "REG_DWORD" "1" "Disable Error Reporting" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config" "DODownloadMode" "REG_DWORD" "0" "Current Version Delivery Optimization Config DODownloadMode" "OPTIMIZE"
if not "!TBOK_DOMAIN_JOINED!"=="1" call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization" "DODownloadMode" "REG_DWORD" "0" "Delivery Optimization policy DODownloadMode" "REVIEW"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds" "EnableFeeds" "REG_DWORD" "0" "Machine policy EnableFeeds" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Edge" "StartupBoostEnabled" "REG_DWORD" "0" "StartupBoostEnabled" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Edge" "EfficiencyModeEnabled" "REG_DWORD" "1" "Edge Efficiency Mode Enabled" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Edge" "SleepingTabsEnabled" "REG_DWORD" "1" "Edge Sleeping Tabs" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Edge" "SleepingTabsTimeout" "REG_DWORD" "900" "Edge Sleeping Tabs Timeout" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Edge" "BackgroundModeEnabled" "REG_DWORD" "0" "BackgroundModeEnabled" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Edge" "HideFirstRunExperience" "REG_DWORD" "1" "HideFirstRunExperience" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Edge" "UserFeedbackAllowed" "REG_DWORD" "0" "UserFeedbackAllowed" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Edge" "EdgeShoppingAssistantEnabled" "REG_DWORD" "0" "EdgeShoppingAssistantEnabled" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Edge" "GamerModeEnabled" "REG_DWORD" "1" "GamerModeEnabled" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\Software\Policies\Microsoft\Edge" "DiagnosticData" "REG_DWORD" "0" "DiagnosticData" "OPTIMIZE"
if %TBOK_OS_BUILD% GEQ 22000 if not "!TBOK_DOMAIN_JOINED!"=="1" call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Dsh" "AllowNewsAndInterests" "REG_DWORD" "0" "Widgets policy AllowNewsAndInterests" "OPTIMIZE"
set "TBOK_HAS_NPU=0"
if %TBOK_OS_BUILD% GEQ 26100 call :DetectNpu
if %TBOK_OS_BUILD% GEQ 26100 if "!TBOK_HAS_NPU!"=="1" if not "!TBOK_DOMAIN_JOINED!"=="1" call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableClickToDo" "REG_DWORD" "1" "DisableClickToDo" "OPTIMIZE"
if %TBOK_OS_BUILD% GEQ 26100 if "!TBOK_HAS_NPU!"=="1" if not "!TBOK_DOMAIN_JOINED!"=="1" call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableSettingsAgent" "REG_DWORD" "1" "DisableSettingsAgent" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "AllowRecallEnablement" "REG_DWORD" "0" "AllowRecallEnablement" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "SystemResponsiveness" "REG_DWORD" "10" "SystemResponsiveness - SystemProfile root" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" "NetworkThrottlingIndex" "REG_DWORD" "0xffffffff" "NetworkThrottlingIndex" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "VerboseStatus" "REG_DWORD" "1" "VerboseStatus" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI" "DisableAIDataAnalysis" "REG_DWORD" "1" "DisableAIDataAnalysis" "OPTIMIZE"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot" "TurnOffWindowsCopilot" "REG_DWORD" "1" "TurnOffWindowsCopilot" "OPTIMIZE"
if %TBOK_OS_BUILD% LSS 26100 call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows\Shell\Copilot" "IsCopilotAvailable" "REG_DWORD" "0" "IsCopilotAvailable" "OPTIMIZE"
if %TBOK_OS_BUILD% LSS 26100 call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows\Shell\Copilot" "CopilotDisabledReason" "REG_SZ" "IsEnabledForGeographicRegionFailed" "CopilotDisabledReason" "OPTIMIZE"
if %TBOK_OS_BUILD% LSS 26100 call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked" "{CB3B0003-8088-4EDE-8769-8B354AB2FF8C}" "REG_SZ" "1" "{CB3B0003-8088-4EDE-8769-8B354AB2FF8C}" "OPTIMIZE"
if %TBOK_OS_BUILD% LSS 26100 call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows\Shell\Copilot\BingChat" "IsUserEligible" "REG_DWORD" "0" "IsUserEligible" "OPTIMIZE"
set "TBOK_DX_TOKENS="
if %TBOK_OS_BUILD% GEQ 18362 set "TBOK_DX_TOKENS=VRROptimizeEnable"
if %TBOK_OS_BUILD% GEQ 22621 set "TBOK_DX_TOKENS=VRROptimizeEnable SwapEffectUpgradeEnable"
if defined TBOK_DX_TOKENS call :AuditDxUserGlobalSettings
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "SystemResponsiveness" "REG_DWORD" "0x0000000a" "SystemResponsiveness" "GAMING"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Priority" "REG_DWORD" "6" "Priority" "GAMING"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Scheduling Category" "REG_SZ" "Medium" "Scheduling Category" "GAMING"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" "Latency Sensitive" "REG_SZ" "True" "Latency Sensitive" "GAMING"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio" "Priority" "REG_DWORD" "6" "Priority" "GAMING"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio" "Scheduling Category" "REG_SZ" "Medium" "Scheduling Category" "GAMING"
call :AuditRegistryTarget "VALUE" "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Audio" "Latency Sensitive" "REG_SZ" "True" "Latency Sensitive" "GAMING"
call :AuditControlSetTarget "Control" "WaitToKillServiceTimeout" "REG_SZ" "5000" "WaitToKillServiceTimeout" "OPTIMIZE"
call :AuditControlSetTarget "Control\FileSystem" "LongPathsEnabled" "REG_DWORD" "1" "LongPathsEnabled" "OPTIMIZE"
call :AuditControlSetTarget "Services\LanmanServer\Parameters" "IRPStackSize" "REG_DWORD" "30" "IRPStackSize" "OPTIMIZE"
call :AuditControlSetTarget "Control\FeatureManagement\Overrides\8\1694661260" "EnabledState" "REG_DWORD" "1" "Search WebView override EnabledState" "OPTIMIZE"
call :AuditControlSetTarget "Control\FeatureManagement\Overrides\8\1694661260" "EnabledStateOptions" "REG_DWORD" "0" "Search WebView override EnabledStateOptions" "OPTIMIZE"
call :AuditControlSetTarget "Control\FeatureManagement\Overrides\8\1694661260" "Variant" "REG_DWORD" "0" "Search WebView override Variant" "OPTIMIZE"
call :AuditControlSetTarget "Control\FeatureManagement\Overrides\8\1694661260" "VariantPayload" "REG_DWORD" "0" "Search WebView override VariantPayload" "OPTIMIZE"
call :AuditControlSetTarget "Control\FeatureManagement\Overrides\8\1694661260" "VariantPayloadKind" "REG_DWORD" "0" "Search WebView override VariantPayloadKind" "OPTIMIZE"
call :AuditControlSetTarget "Control\Session Manager" "DisableWpbtExecution" "REG_DWORD" "1" "DisableWpbtExecution" "OPTIMIZE"
call :AuditControlSetTarget "Services\Ndu" "Start" "REG_DWORD" "2" "Ndu service startup mode" "OPTIMIZE"
if /I "!TBOK_WINDOWS_INSIDER_STATE!"=="NotActive" call :AuditControlSetTarget "Control\WMI\AutoLogger\Diagtrack-Listener" "Start" "REG_DWORD" "0" "Diagtrack-Listener AutoLogger startup mode" "OPTIMIZE"
if /I "!TBOK_WINDOWS_INSIDER_STATE!"=="NotActive" if not "!TBOK_DOMAIN_JOINED!"=="1" call :AuditControlSetTarget "Services\DiagTrack" "Start" "REG_DWORD" "4" "DiagTrack service startup mode" "OPTIMIZE"
call :ResolveBuild26300OptimizationGate
if /I not "!TBOK_POWERPLAN_POLICY!"=="Ultimate Performance" (
    call :AuditRecordPass "PowerThrottlingOff is intentionally excluded for the !TBOK_POWERPLAN_POLICY! chassis policy."
    call :AuditRecordPass "NoLazyMode is intentionally excluded for the !TBOK_POWERPLAN_POLICY! chassis policy."
    call :AuditRecordPass "AlwaysOn is intentionally excluded for the !TBOK_POWERPLAN_POLICY! chassis policy."
    call :AuditRecordPass "Ultimate Performance is intentionally excluded for this chassis profile."
) else if "!TBOK_BUILD_26300_9818_OR_NEWER!"=="1" (
    call :AuditRecordPass "Build !TBOK_BUILD_MAJOR!.!TBOK_BUILD_UBR!: PowerThrottlingOff is intentionally excluded."
    call :AuditRecordPass "Build !TBOK_BUILD_MAJOR!.!TBOK_BUILD_UBR!: NoLazyMode is intentionally excluded."
    call :AuditRecordPass "Build !TBOK_BUILD_MAJOR!.!TBOK_BUILD_UBR!: AlwaysOn is intentionally excluded."
    call :AuditRecordPass "Build !TBOK_BUILD_MAJOR!.!TBOK_BUILD_UBR!: Ultimate Performance creation and activation are intentionally excluded."
) else (
    call :AuditControlSetTarget "Control\Power\PowerThrottling" "PowerThrottlingOff" "REG_DWORD" "1" "PowerThrottlingOff" "GAMING"
    call :AuditControlSetTarget "Control\Power\PowerThrottling" "NoLazyMode" "REG_DWORD" "1" "Power throttling NoLazyMode" "GAMING"
    call :AuditControlSetTarget "Control\Power\PowerThrottling" "AlwaysOn" "REG_DWORD" "0" "Power throttling AlwaysOn" "GAMING"
)
:: Calculate the SvcHost target with the same uint64 arithmetic and DWORD clamp used by /OPTIMIZE.
set "SvcHostThresholdKB="
set "TBOK_SVCHOST_MEMORY_KB=!TBOK_MEMORY_KB!"
for /f "usebackq delims=" %%A in (`powershell.exe -NoLogo -NoProfile -NonInteractive -Command "$n=[uint64]$env:TBOK_SVCHOST_MEMORY_KB+262144;if($n -gt 4294967295){$n=4294967295};[uint64]$n" 2^>nul`) do set "SvcHostThresholdKB=%%A"
set "TBOK_SVCHOST_MEMORY_KB="
if defined SvcHostThresholdKB (
    call :AuditControlSetTarget "Control" "SvcHostSplitThresholdInKB" "REG_DWORD" "!SvcHostThresholdKB!" "SvcHost split threshold" "OPTIMIZE"
) else (
    call :AuditRecordUnknown "SvcHost split threshold" "The RAM-derived target could not be calculated."
)
call :ShowAnalysisProgress 88 "Registry comparison plan ready"
set "TBOK_REG_AUDIT_BATCH="
call :ShowAnalysisProgress 89 "Reading registry targets in one batch"
call :LOG Batched registry comparison started.
call :ExecuteBatchedRegistryAudit
set "RegistryAuditBatchRC=!ERRORLEVEL!"
call :LOG Batched registry comparison finished with exit code !RegistryAuditBatchRC!.
call :ShowAnalysisProgress 90 "Processing typed registry comparison results"
if exist "!TBOK_REG_AUDIT_PLAN!" del /q "!TBOK_REG_AUDIT_PLAN!" >nul 2>&1
if exist "!TBOK_REG_AUDIT_RESULTS!" del /q "!TBOK_REG_AUDIT_RESULTS!" >nul 2>&1
set "TBOK_REG_AUDIT_PLAN="
set "TBOK_REG_AUDIT_RESULTS="
if not "!RegistryAuditBatchRC!"=="0" (
    call :AuditRecordUnknown "Registry target comparison" "The batched registry-audit session failed."
    exit /b 1
)
call :LOG Registry targets checked: !TBOK_AUDIT_REGISTRY_CHECKS!.
call :LOG Registry changes recommended: !TBOK_AUDIT_REGISTRY_CHANGES!.
exit /b 0

:AuditResolvedPolicy
call :AuditSectionHeader "TBOK RESOLVED TARGET POLICY"

if not defined TBOK_SYSTEM_PROFILE_READY (
    call :GetSystemProfile
    if errorlevel 1 (
        call :LOG WARNING: TBOK hardware profile could not be generated.
        exit /b 1
    )
)
if not defined TBOK_POLICY_ALREADY_RESOLVED (
    set "TBOK_LOG_CONSOLE_SUPPRESS=1"
    call :ResolveSystemPolicy
    set "AuditPolicyRC=!ERRORLEVEL!"
    set "TBOK_LOG_CONSOLE_SUPPRESS="

    if not "!AuditPolicyRC!"=="0" (
        call :LOG WARNING: TBOK target policy could not be resolved.
        exit /b 1
    )
)
call :LOG Hardware profile:
call :LOG   Installed RAM: !TBOK_MEMORY_MB! MB
call :LOG   System drive: !TBOK_DRIVETYPE!
call :LOG   Chassis: !CHASSISTYPE!
call :LOG   Insider Build: !TBOK_WINDOWS_INSIDER!
call :LOG Resolved targets:
call :LOG   SysMain startup: !TBOK_SYSMAIN_MODE!
call :LOG   SysMain runtime: Running
call :LOG   Memory Compression: Enabled
call :LOG   Page Combining: Enabled
call :LOG   OperationAPI: Enable when supported; otherwise preserve
call :LOG   EnablePrefetcher: !TBOK_PREFETCH_POLICY!
call :LOG   EnableSuperfetch: !TBOK_PRELAUNCH_POLICY!
call :LOG   Page file: !TBOK_PAGEFILE_POLICY!
call :LOG   Hibernation: !TBOK_HIBERNATION_POLICY!
call :LOG   Gaming power plan: !TBOK_POWERPLAN_POLICY!

exit /b 0

:AuditServiceStates
call :AuditSectionHeader "SERVICE STATE"

set "AuditServiceFailure=0"

for %%S in (
    SysMain
    WSearch
    BITS
    wuauserv
    DoSvc
    CryptSvc
    AppIDSvc
    Spooler
) do (
    call :AuditOneService "%%S"
    if errorlevel 1 set "AuditServiceFailure=1"
)
if "!AuditServiceFailure!"=="1" (
    call :LOG WARNING: One or more service states could not be queried.
    exit /b 1
)
exit /b 0


:AuditStartupItems
call :AuditSectionHeader "ENABLED STARTUP APPLICATIONS"

set "TBOK_AUDIT_STARTUP_FILE=%TEMP%\TBOK-AuditStartup-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
set "AuditStartupEnabledCount="
set "AuditStartupTotalCount="
set "AuditStartupDisabledCount="
set "TBOK_AUDIT_STARTUP_TOP_COUNT=0"
for /L %%N in (1,1,8) do (
    set "TBOK_AUDIT_STARTUP_TOP_NAME_%%N="
    set "TBOK_AUDIT_STARTUP_TOP_MB_%%N="
)

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "$ErrorActionPreference='Stop';" ^
    "try {" ^
    "    $disabled=New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase);" ^
    "    $approvedPaths=@(" ^
    "        'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32'," ^
    "        'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run64'," ^
    "        'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'" ^
    "    );" ^
    "    $userSids=@(Get-ChildItem -LiteralPath 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^S-1-(5-21|12-1)-' } | Select-Object -ExpandProperty PSChildName);" ^
    "    foreach($sid in $userSids){" ^
    "        $base='Registry::HKEY_USERS\'+$sid+'\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved';" ^
    "        $approvedPaths+=($base+'\Run');" ^
    "        $approvedPaths+=($base+'\StartupFolder');" ^
    "    };" ^
    "    foreach($path in $approvedPaths){" ^
    "        if(-not(Test-Path -LiteralPath $path)){continue};" ^
    "        try {" ^
    "            $key=Get-Item -LiteralPath $path -ErrorAction Stop;" ^
    "            foreach($name in $key.GetValueNames()){ $data=$key.GetValue($name); if($data -is [byte[]] -and $data.Length -gt 0 -and $data[0] -ne 2){[void]$disabled.Add($name)} };" ^
    "        } catch { Write-Output ('NOTICE=StartupApproved key could not be read: '+$path+': '+$_.Exception.Message) };" ^
    "    };" ^
    "    $startup=@(Get-CimInstance -ClassName Win32_StartupCommand -ErrorAction Stop);" ^
    "    $enabled=@($startup | Where-Object { -not $disabled.Contains([string]$_.Name) });" ^
    "    Write-Output ('TOTAL_COUNT='+$startup.Count);" ^
    "    Write-Output ('ENABLED_COUNT='+$enabled.Count);" ^
    "    Write-Output ('DISABLED_COUNT='+[Math]::Max(0,($startup.Count-$enabled.Count)));" ^
    "    foreach($item in ($enabled | Sort-Object Location,Name)){" ^
    "        $name=([string]$item.Name).Replace('|','/'); $user=([string]$item.User).Replace('|','/'); $location=([string]$item.Location).Replace('|','/'); $command=([string]$item.Command).Replace('|','/');" ^
    "        Write-Output ('ITEM='+$name+'|'+$user+'|'+$location+'|'+$command);" ^
    "    };" ^
    "    $ranked=@();" ^
    "    foreach($item in $enabled){" ^
    "        $command=[string]$item.Command; $processName='';" ^
    "        $trimmedCommand=$command.TrimStart(); $quote=[char]34;" ^
    "        if($trimmedCommand.StartsWith($quote)){" ^
    "            $closingQuote=$trimmedCommand.IndexOf($quote,1);" ^
    "            if($closingQuote -gt 1){$candidate=$trimmedCommand.Substring(1,$closingQuote-1);if($candidate.EndsWith('.exe',[StringComparison]::OrdinalIgnoreCase)){$processName=[IO.Path]::GetFileNameWithoutExtension($candidate)}};" ^
    "        } elseif($trimmedCommand -match '^([^\s]+?\.exe)(?:\s|$)'){$processName=[IO.Path]::GetFileNameWithoutExtension($matches[1])};" ^
    "        $workingSet=0; if($processName){$sum=(Get-Process -Name $processName -ErrorAction SilentlyContinue | Measure-Object WorkingSet64 -Sum).Sum; if($null -ne $sum){$workingSet=[double]$sum}};" ^
    "        $ranked+=[PSCustomObject]@{Name=([string]$item.Name).Replace('|','/');WorkingSetBytes=$workingSet};" ^
    "    };" ^
    "    foreach($entry in ($ranked | Sort-Object -Property @{Expression='WorkingSetBytes';Descending=$true},@{Expression='Name';Descending=$false} | Select-Object -First 8)){Write-Output ('TOP_ITEM='+$entry.Name+'|'+[math]::Round($entry.WorkingSetBytes/1MB))};" ^
    "    exit 0;" ^
    "} catch { Write-Output ('ERROR='+$_.Exception.Message); exit 1 }" >"!TBOK_AUDIT_STARTUP_FILE!" 2>&1
set "AuditStartupRC=!ERRORLEVEL!"

if exist "!TBOK_AUDIT_STARTUP_FILE!" (
    for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_AUDIT_STARTUP_FILE!") do (
        if /I "%%A"=="TOTAL_COUNT" set "AuditStartupTotalCount=%%B"
        if /I "%%A"=="ENABLED_COUNT" set "AuditStartupEnabledCount=%%B"
        if /I "%%A"=="DISABLED_COUNT" set "AuditStartupDisabledCount=%%B"
        if /I "%%A"=="ITEM" >>"!LOGFILE!" echo([!DATE! !TIME!] Enabled startup: %%B
        if /I "%%A"=="NOTICE" >>"!LOGFILE!" echo([!DATE! !TIME!] NOTICE: %%B
        if /I "%%A"=="ERROR" >>"!LOGFILE!" echo([!DATE! !TIME!] ERROR: Startup-item audit failed: %%B
        if /I "%%A"=="TOP_ITEM" (
            set /a "TBOK_AUDIT_STARTUP_TOP_COUNT+=1"
            if !TBOK_AUDIT_STARTUP_TOP_COUNT! LEQ 8 (
                set "StartupTopRecord=%%B"
                for /f "tokens=1,* delims=|" %%M in ("!StartupTopRecord!") do (
                    set "TBOK_AUDIT_STARTUP_TOP_NAME_!TBOK_AUDIT_STARTUP_TOP_COUNT!=%%M"
                    set "TBOK_AUDIT_STARTUP_TOP_MB_!TBOK_AUDIT_STARTUP_TOP_COUNT!=%%N"
                    >>"!LOGFILE!" echo([!DATE! !TIME!] Startup memory rank !TBOK_AUDIT_STARTUP_TOP_COUNT!: %%M - %%N MB
                )
            )
        )
    )
    if not "!AuditStartupRC!"=="0" type "!TBOK_AUDIT_STARTUP_FILE!" >>"!LOGFILE!"
    del /q "!TBOK_AUDIT_STARTUP_FILE!" >nul 2>&1
)
set "TBOK_AUDIT_STARTUP_FILE="
if not "!AuditStartupRC!"=="0" (
    set "TBOK_AUDIT_CURRENT_STARTUP_COUNT=UNKNOWN"
    call :LOG WARNING: Enabled startup applications could not be audited.
    exit /b 1
)
if not defined AuditStartupEnabledCount (
    set "TBOK_AUDIT_CURRENT_STARTUP_COUNT=UNKNOWN"
    call :LOG WARNING: Enabled startup count was not returned.
    exit /b 1
)
set "TBOK_AUDIT_CURRENT_STARTUP_COUNT=!AuditStartupEnabledCount!"
call :LOG Startup registrations discovered: !AuditStartupTotalCount!
call :LOG Enabled startup items: !TBOK_AUDIT_CURRENT_STARTUP_COUNT!
call :LOG Disabled or StartupApproved-filtered registrations: !AuditStartupDisabledCount!
exit /b 0

:AuditStorageState
call :AuditSectionHeader "STORAGE"

set "TBOK_AUDIT_STORAGE_FILE=%TEMP%\TBOK-AuditStorage-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"

set "AuditFreePercent="
set "AuditFreePercentInt="
set "AuditTrimNTFS="

call :LOG System-drive classification: !TBOK_DRIVETYPE!

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
    "try {" ^
    "    $drive = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ('DeviceID=''' + $env:SystemDrive + '''') -ErrorAction Stop;" ^
    "    if ($null -eq $drive) { throw 'The system drive was not returned.' };" ^
    "    $freePercent = if ([double]$drive.Size -gt 0) { 100 * [double]$drive.FreeSpace / [double]$drive.Size } else { 0 };" ^
    "    Write-Output ('DRIVE=' + $drive.DeviceID);" ^
    "    Write-Output ('FILESYSTEM=' + $drive.FileSystem);" ^
    "    Write-Output ('SIZE_GB={0:F2}' -f ([double]$drive.Size / 1GB));" ^
    "    Write-Output ('FREE_GB={0:F2}' -f ([double]$drive.FreeSpace / 1GB));" ^
    "    Write-Output ('FREE_PERCENT={0:F1}' -f $freePercent);" ^
    "    Write-Output ('FREE_PERCENT_INT=' + [math]::Floor($freePercent));" ^
    "    exit 0;" ^
    "} catch {" ^
    "    Write-Output ('ERROR=' + $_.Exception.Message);" ^
    "    exit 1;" ^
    "}" >"!TBOK_AUDIT_STORAGE_FILE!" 2>&1

set "AuditStorageRC=!ERRORLEVEL!"

if exist "!TBOK_AUDIT_STORAGE_FILE!" (
    for /f "usebackq tokens=1,* delims==" %%A in ("!TBOK_AUDIT_STORAGE_FILE!") do (
        if /I "%%A"=="FREE_PERCENT" set "AuditFreePercent=%%B"
        if /I "%%A"=="FREE_PERCENT_INT" set "AuditFreePercentInt=%%B"

        if /I "%%A"=="DRIVE" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] Drive=%%B
        )

        if /I "%%A"=="FILESYSTEM" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] FileSystem=%%B
        )

        if /I "%%A"=="SIZE_GB" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] SizeGB=%%B
        )

        if /I "%%A"=="FREE_GB" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] FreeGB=%%B
        )

        if /I "%%A"=="FREE_PERCENT" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] FreePercent=%%B
        )

        if /I "%%A"=="ERROR" (
            >>"!LOGFILE!" echo([!DATE! !TIME!] ERROR: Storage capacity audit failed: %%B
        )
    )

    del /q "!TBOK_AUDIT_STORAGE_FILE!" >nul 2>&1
)

set "TBOK_AUDIT_STORAGE_FILE="

if not "!AuditStorageRC!"=="0" (
    set "TBOK_AUDIT_CURRENT_FREE_PERCENT=UNKNOWN"
    set "TBOK_AUDIT_CURRENT_FREE_PERCENT_INT="

    call :LOG WARNING: System-drive capacity could not be audited.
) else (
    if not defined AuditFreePercent set "AuditFreePercent=UNKNOWN"

    set "TBOK_AUDIT_CURRENT_FREE_PERCENT=!AuditFreePercent!"
    set "TBOK_AUDIT_CURRENT_FREE_PERCENT_INT=!AuditFreePercentInt!"

    call :LOG System-drive free space: !TBOK_AUDIT_CURRENT_FREE_PERCENT! percent.
)

:: Query NTFS delete notification / TRIM once and export the result.
set "AuditTrimLine="

for /f "delims=" %%T in ('fsutil.exe behavior query DisableDeleteNotify 2^>nul ^| findstr /I /C:"NTFS DisableDeleteNotify"') do (
    set "AuditTrimLine=%%T"
)

set "AuditTrimRC=0"

if not defined AuditTrimLine (
    set "AuditTrimRC=1"
    set "AuditTrimNTFS=UNKNOWN"
) else (
    for /f "tokens=2 delims==" %%T in ("!AuditTrimLine!") do (
        set "AuditTrimNTFS=%%T"
    )

    if defined AuditTrimNTFS (
        for /f "tokens=1" %%T in ("!AuditTrimNTFS!") do (
            set "AuditTrimNTFS=%%T"
        )
    )
)

if not defined AuditTrimNTFS set "AuditTrimNTFS=UNKNOWN"

set "TBOK_AUDIT_CURRENT_TRIM=!AuditTrimNTFS!"

>>"!LOGFILE!" echo([!DATE! !TIME!] NTFS DisableDeleteNotify=!TBOK_AUDIT_CURRENT_TRIM!

if not "!AuditTrimRC!"=="0" (
    call :LOG WARNING: TRIM and delete-notification state could not be audited.
)

if not "!AuditStorageRC!"=="0" exit /b 1
if not "!AuditTrimRC!"=="0" exit /b 1

exit /b 0


:RunAuditSection
:: Runs one read-only audit helper and updates aggregate section counters.
call :%~1
set "AuditSectionRC=!ERRORLEVEL!"
set /a "TBOK_AUDIT_SECTIONS+=1"
if not "!AuditSectionRC!"=="0" set /a "TBOK_AUDIT_INCOMPLETE+=1"
exit /b 0

:RunAudit
:: Read-only workstation health and TBOK policy-compliance audit.
::
:: Return codes:
::   0 = Audit completed successfully.
::   1 = Audit completed with incomplete queries or recommended changes.
::   2 = Core hardware/profile detection failed.
::
:: Result classifications:
::   PASS    = Current state matches target or health threshold.
::   CHANGE  = Current state differs from TBOK's resolved target.
::   REVIEW  = Condition deserves operator review.
::   UNKNOWN = Current state could not be reliably determined.

setlocal EnableExtensions EnableDelayedExpansion

set "TBOK_AUDIT_RC=0"
set /a "TBOK_AUDIT_SECTIONS=0"
set /a "TBOK_AUDIT_INCOMPLETE=0"
set /a "TBOK_AUDIT_PASS=0"
set /a "TBOK_AUDIT_CHANGE=0"
set "TBOK_AUDIT_OPTIMIZE_RECOMMENDED=0"
set "TBOK_AUDIT_GAMING_RECOMMENDED=0"
set "TBOK_AUDIT_BEARDSWEEPER_RECOMMENDED=0"
set "TBOK_AUDIT_BEARDSWEEPER_REASON="
set /a "TBOK_AUDIT_REVIEW=0"
set /a "TBOK_AUDIT_UNKNOWN=0"
set "TBOK_AUDIT_CHANGE_LIST="
set "TBOK_AUDIT_REVIEW_LIST="
set "TBOK_AUDIT_UNKNOWN_LIST="
:: Current-state values exported by individual Audit collectors.
set "TBOK_AUDIT_CURRENT_MEMORY_COMPRESSION="
set "TBOK_AUDIT_CURRENT_PAGE_COMBINING="
set "TBOK_AUDIT_CURRENT_OPERATION_API="
set "TBOK_AUDIT_CURRENT_APP_LAUNCH_PREFETCH="
set "TBOK_AUDIT_CURRENT_APP_PRELAUNCH="
set "TBOK_AUDIT_CURRENT_PREFETCHER="
set "TBOK_AUDIT_CURRENT_SUPERFETCH="
set "TBOK_AUDIT_CURRENT_SYSMAIN_START="
set "TBOK_AUDIT_CURRENT_SYSMAIN_STATE="
set "TBOK_AUDIT_CURRENT_AUTO_PAGEFILE="
set "TBOK_AUDIT_CURRENT_PAGEFILE_NAME="
set "TBOK_AUDIT_CURRENT_PAGEFILE_INITIAL="
set "TBOK_AUDIT_CURRENT_PAGEFILE_MAXIMUM="
set "TBOK_AUDIT_CURRENT_FREE_PERCENT="
set "TBOK_AUDIT_CURRENT_FREE_PERCENT_INT="
set "TBOK_AUDIT_CURRENT_TRIM="
set "TBOK_AUDIT_CURRENT_CORE_PARKING_AC="
set "TBOK_AUDIT_CURRENT_CORE_PARKING_DC="
set "TBOK_AUDIT_CURRENT_POWER_PLAN="
set "TBOK_AUDIT_CURRENT_PHYSICAL_USED_PERCENT="
set "TBOK_AUDIT_CURRENT_COMMIT_USED_PERCENT="
set "TBOK_AUDIT_CURRENT_HIBERNATION="
set "TBOK_AUDIT_CURRENT_AUTOTUNING="
set "TBOK_AUDIT_CURRENT_RSS_SUPPORTED="
set "TBOK_AUDIT_CURRENT_RSS_DISABLED="
set "TBOK_AUDIT_CURRENT_STARTUP_COUNT="
set "TBOK_AUDIT_REGISTRY_CHECKS=0"
set "TBOK_AUDIT_REGISTRY_CHANGES=0"
for %%C in (Registry Services Power Memory Network Storage Tasks Applications Configuration Graphics Other) do set "TBOK_AUDIT_CATEGORY_%%C=0"



echo ================================================================
echo TBOK READ-ONLY WORKSTATION AUDIT
echo ================================================================
echo Evaluating current system health and TBOK configuration...
echo Detailed evidence will be written to the logfile.
echo.
call :LOG TIMING: Audit operation started. Compare progress timestamps to identify device-specific bottlenecks.
call :LOG Audit mode does not modify system configuration.
call :LOG -PASS means the current state matches the resolved policy.
call :LOG -CHANGE means TBOK would change the current state.
call :LOG -REVIEW means operator attention may be useful.
call :LOG -UNKNOWN means a reliable current value was unavailable.
call :LOG Audit started: %DATE% %TIME%

set "TBOK_AUDIT_DETAIL_MODE=1"

:: Build or reuse the hardware profile.
if not defined TBOK_SYSTEM_PROFILE_READY (
    set "TBOK_ANALYSIS_PROGRESS_SUPPRESS=1"
    call :GetSystemProfile
    set "TBOK_ANALYSIS_PROGRESS_SUPPRESS="
    set "AuditSectionRC=!ERRORLEVEL!"

    if not "!AuditSectionRC!"=="0" (
        call :LOG ERROR: The core hardware profile could not be completed.
        call :LOG ERROR: The workstation audit cannot continue.
        endlocal
        exit /b 2
    )
)

:: Resolve the target policy before collecting comparison results.
if not defined TBOK_POLICY_ALREADY_RESOLVED (
    set "TBOK_LOG_CONSOLE_SUPPRESS=1"
    call :ResolveSystemPolicy
    set "AuditSectionRC=!ERRORLEVEL!"
    set "TBOK_LOG_CONSOLE_SUPPRESS="

    if not "!AuditSectionRC!"=="0" (
        call :LOG ERROR: TBOK's hardware-dependent target policy could not be resolved.
        endlocal
        exit /b 2
    )
)

call :DetectWindowsInsiderState
set "AuditInsiderDetectionRC=!ERRORLEVEL!"
call :LOG Audit Insider Build: !TBOK_WINDOWS_INSIDER!
if not "!AuditInsiderDetectionRC!"=="1" (
    call :LOG NOTICE: Insider-sensitive targets will be excluded from audit recommendations.
    call :LOG NOTICE: Audit results will differ from a full non-Insider build because protected prerequisites are intentionally omitted.
)

call :ShowAnalysisProgress 3 "Starting operating-system inventory"
call :ShowAnalysisProgress 5 "Auditing Windows and hardware"

call :RunAuditSection "AuditOperatingSystem"

call :RunAuditSection "AuditHardwareProfile"


call :ShowAnalysisProgress 12 "Hardware checks complete"
call :ShowAnalysisProgress 20 "Auditing memory configuration"

call :RunAuditSection "AuditMemoryState"

call :RunAuditSection "AuditMemoryFeatures"


call :ShowAnalysisProgress 28 "Memory checks complete"
call :ShowAnalysisProgress 35 "Auditing services and Prefetch policy"

call :RunAuditSection "AuditServiceStates"

call :RunAuditSection "AuditPrefetchState"


call :ShowAnalysisProgress 43 "Service and Prefetch checks complete"
call :ShowAnalysisProgress 50 "Auditing storage and virtual memory"

call :RunAuditSection "AuditPageFileState"

call :RunAuditSection "AuditStorageState"


call :ShowAnalysisProgress 58 "Storage and virtual-memory checks complete"
call :ShowAnalysisProgress 65 "Auditing graphics and power configuration"

call :RunAuditSection "AuditGraphicsState"

call :RunAuditSection "AuditPowerState"


call :ShowAnalysisProgress 70 "Graphics and power checks complete"
call :ShowAnalysisProgress 75 "Auditing network configuration"

call :RunAuditSection "AuditNetworkState"


call :ShowAnalysisProgress 80 "Network checks complete"
call :ShowAnalysisProgress 85 "Auditing startup and system health"

set "TBOK_LOG_CONSOLE_SUPPRESS=1"
call :AuditStartupItems
set "AuditSectionRC=!ERRORLEVEL!"
set "TBOK_LOG_CONSOLE_SUPPRESS="
set /a "TBOK_AUDIT_SECTIONS+=1"
if not "!AuditSectionRC!"=="0" (
    set /a "TBOK_AUDIT_INCOMPLETE+=1"
)

call :RunAuditSection "AuditComponentStore"


call :ShowAnalysisProgress 86 "Comparing all non-optional registry and control-set targets"
call :AuditRegistryOptimizationState
set "AuditSectionRC=!ERRORLEVEL!"
set /a "TBOK_AUDIT_SECTIONS+=1"
if not "!AuditSectionRC!"=="0" set /a "TBOK_AUDIT_INCOMPLETE+=1"
call :ShowAnalysisProgress 90 "Resolving TBOK target configuration"

call :RunAuditSection "AuditResolvedPolicy"


call :ShowAnalysisProgress 95 "Comparing current state with TBOK targets"

call :RunAuditSection "AuditConfigurationComparison"

set "TBOK_AUDIT_DETAIL_MODE="

call :ShowAnalysisProgress 100 "Audit complete"

call :LOG ================================================================
call :LOG TBOK AUDIT SUMMARY
call :LOG ================================================================
call :LOG Passed checks: !TBOK_AUDIT_PASS!
call :LOG Recommended changes: !TBOK_AUDIT_CHANGE!
call :LOG Review items: !TBOK_AUDIT_REVIEW!
call :LOG Unknown or failed queries: !TBOK_AUDIT_UNKNOWN!
call :LOG Incomplete audit sections: !TBOK_AUDIT_INCOMPLETE!
call :LOG Sections processed: !TBOK_AUDIT_SECTIONS!
call :LOG Insider Build: !TBOK_WINDOWS_INSIDER!
if /I not "!TBOK_WINDOWS_INSIDER!"=="FALSE" (
    call :LOG NOTICE: Audit targets differ from a full non-Insider build because Insider-required diagnostic and telemetry prerequisites were omitted.
)
if !TBOK_AUDIT_CHANGE! GTR 0 (
    call :LOG AUDIT RECOMMENDATION: One or more current values differ from the resolved TBOK targets.
) else if !TBOK_AUDIT_REVIEW! GTR 0 (
    call :LOG AUDIT RECOMMENDATION: No required policy changes were detected, but one or more review items should be examined.
) else if !TBOK_AUDIT_UNKNOWN! GTR 0 (
    call :LOG AUDIT RECOMMENDATION: No known policy changes were detected, but one or more checks could not be completed.
) else (
    call :LOG AUDIT RECOMMENDATION: The audited workstation matches the evaluated TBOK targets.
)

if !TBOK_AUDIT_INCOMPLETE! GTR 0 (
    set "TBOK_AUDIT_RC=1"
)
if !TBOK_AUDIT_UNKNOWN! GTR 0 (
    set "TBOK_AUDIT_RC=1"
)
if !TBOK_AUDIT_CHANGE! GTR 0 (
    set "TBOK_AUDIT_RC=1"
)

if !TBOK_AUDIT_INCOMPLETE! GTR 0 (
    call :LOG AUDIT RESULT: INCOMPLETE
) else if !TBOK_AUDIT_CHANGE! GTR 0 (
    call :LOG AUDIT RESULT: CHANGES RECOMMENDED
) else if !TBOK_AUDIT_REVIEW! GTR 0 (
    call :LOG AUDIT RESULT: PASS WITH REVIEW ITEMS
) else if !TBOK_AUDIT_UNKNOWN! GTR 0 (
    call :LOG AUDIT RESULT: INCOMPLETE
) else (
    call :LOG AUDIT RESULT: PASS
)

call :LOG Detailed audit report: !LOGFILE!
call :LOG ================================================================

if not defined TBOK_NONINTERACTIVE cls
<nul set /p "=!CLR_TITLE!"
echo ==================================================================================================
echo                                      TBOK SYSTEM AUDIT RESULT
echo ==================================================================================================
<nul set /p "=!CLR_MENU!"
set "AuditLeft=Computer             : %COMPUTERNAME%                                                "
echo !AuditLeft:~0,55!Registry changes : !TBOK_AUDIT_CATEGORY_Registry!
set "AuditLeft=Hardware profile     : !TBOK_MEMORY_GB! GB / !TBOK_DRIVETYPE! / !CHASSISTYPE!                                                "
echo !AuditLeft:~0,55!Service changes  : !TBOK_AUDIT_CATEGORY_Services!
set "AuditLeft=Insider Build        : !TBOK_WINDOWS_INSIDER!                                                "
echo !AuditLeft:~0,55!Power changes    : !TBOK_AUDIT_CATEGORY_Power!
set "AuditLeft=Configuration checks : !TBOK_AUDIT_PASS! passed                                                "
echo !AuditLeft:~0,55!Memory changes   : !TBOK_AUDIT_CATEGORY_Memory!
set "AuditLeft=Changes found        : !TBOK_AUDIT_CHANGE!                                                "
echo !AuditLeft:~0,55!Configuration    : !TBOK_AUDIT_CATEGORY_Configuration!
set "AuditLeft=Manual review items  : !TBOK_AUDIT_REVIEW!                                                "
echo !AuditLeft:~0,55!Network changes  : !TBOK_AUDIT_CATEGORY_Network!
set "AuditLeft=Unknown checks       : !TBOK_AUDIT_UNKNOWN!                                                "
set /a "TBOK_AUDIT_CATEGORY_Other=TBOK_AUDIT_CATEGORY_Tasks+TBOK_AUDIT_CATEGORY_Applications+TBOK_AUDIT_CATEGORY_Graphics" >nul 2>&1
echo !AuditLeft:~0,55!Other changes    : !TBOK_AUDIT_CATEGORY_Other!
set "AuditLeft="
<nul set /p "=!CLR_TITLE!"
echo ==================================================================================================
if "!TBOK_AUDIT_OPTIMIZE_RECOMMENDED!"=="1" (echo !CLR_RED![YES]!CLR_RESET! OPTIMIZE RECOMMENDED) else (echo !CLR_INFO![ NO]!CLR_RESET! OPTIMIZE RECOMMENDED)
if "!TBOK_AUDIT_GAMING_RECOMMENDED!"=="1" (echo !CLR_RED![YES]!CLR_RESET! GAMING RECOMMENDED) else (echo !CLR_INFO![ NO]!CLR_RESET! GAMING RECOMMENDED)
if "!TBOK_AUDIT_BEARDSWEEPER_RECOMMENDED!"=="1" (echo !CLR_RED![YES]!CLR_RESET! BEARDSWEEPER RECOMMENDED) else (echo !CLR_INFO![ NO]!CLR_RESET! BEARDSWEEPER RECOMMENDED)
echo      !TBOK_AUDIT_BEARDSWEEPER_REASON!
echo.
set "AuditLeft=Top 8 startup items by memory use                                                "
echo !CLR_YELLOW!!AuditLeft:~0,55!Items to be changed!CLR_RESET!
for /L %%N in (1,1,8) do (
    set "StartupItem="
    set "RightItem="
    if %%N LEQ !TBOK_AUDIT_STARTUP_TOP_COUNT! (
        call set "StartupName=%%TBOK_AUDIT_STARTUP_TOP_NAME_%%N%%"
        call set "StartupMB=%%TBOK_AUDIT_STARTUP_TOP_MB_%%N%%"
        set "StartupItem=%%N. !StartupName! (!StartupMB! MB)"
    ) else if %%N==1 (
        set "StartupItem=No enabled startup items were identified."
    )
    if %%N LEQ !TBOK_AUDIT_CHANGE! call set "RightItem=%%TBOK_AUDIT_CHANGE_NAME_%%N%%"
    set "StartupItem=!StartupItem!                                                       "
    echo !StartupItem:~0,55!!RightItem!
)
if !TBOK_AUDIT_CHANGE! GTR 8 (
    set /a "TBOK_AUDIT_ADDITIONAL=TBOK_AUDIT_CHANGE-8"
    set "AuditLeft=                                                       "
    echo !AuditLeft:~0,55!... !TBOK_AUDIT_ADDITIONAL! additional items are listed in the log.
)
set "AuditLeft="
set "StartupItem="
set "StartupName="
set "StartupMB="
set "RightItem="
echo.
echo !CLR_CYAN!Detailed current values, targets, and evidence are logfile-only:!CLR_RESET!
echo !LOGFILE!
<nul set /p "=!CLR_RESET!"
echo.
for %%R in (!TBOK_AUDIT_RC!) do (
    endlocal
    exit /b %%R
)


:MENU
call :RefreshMenuProfile
cls
TITLE TBOK Windows Performance Optimizer Version %version% %verdate%
::MAKE SOUND rundll32.exe cmdext.dll,MessageBeepStub
echo %CLR_WARN%                   Script now supports cmd line options for non-interactive sessions
echo %CLR_WARN%    or automation - /audit /optimize /gaming /cleanup /winget /undo /restart /newlog /remote /remotelist
echo %CLR_TITLE% ****************************************************************************************************
echo %CLR_MENU% *                THE BEARD OF KNOWLEDGE                *                 SYSTEM PROFILE
echo %CLR_TITLE% *                                                      *
echo %CLR_MENU% *      ::::::::::: :::::::::   ::::::::  :::    :::    *        Computer: %COMPUTERNAME%
echo %CLR_MENU% *         :+:     :+:    :+: :+:    :+: :+:   :+:      *        RAM:      !TBOK_MEMORY_GB! GB
echo %CLR_MENU% *        +:+     +:+    +:+ +:+    +:+ +:+  +:+        *        Storage:  !TBOK_DRIVETYPE!
echo %CLR_MENU% *       +#+     +#++:++#+  +#+    +:+ +#++:++          *        Chassis:  !CHASSISTYPE!
echo %CLR_MENU% *      +#+     +#+    +#+ +#+    +#+ +#+  +#+          *        Insider Build: !TBOK_WINDOWS_INSIDER!
echo %CLR_MENU% *     #+#     #+#    #+# #+#    #+# #+#   #+#          *
echo %CLR_MENU% *    ###     #########   ########  ###    ###          *
echo %CLR_TITLE% *                                                      *
echo %CLR_TITLE% *             Windows Performance Optimizer            *
echo %CLR_TITLE% *          Script Version %version% %verdate%
echo %CLR_TITLE% ****************************************************************************************************
echo %CLR_TITLE% *     Please type the number for option:               *                 Target Config:
echo %CLR_OPTION% *                                                      *
call :MenuRow "1" "Audit - Read-only audit" "Low Ram Policy: !TBOK_LOW_MEMORY_POLICY!"
call :MenuRow "2" "Optimize system" "Sysmain target: !TBOK_SYSMAIN_MODE!"
call :MenuRow "3" "Cleanup - BeardSweeper" "MMAgent target mode: !TBOK_MMAGENT_POLICY!"
call :MenuRow "4" "Gaming Optimizations" "VM config target mode: !TBOK_PAGEFILE_POLICY!"
call :MenuRow "5" "Tools" "Hibernation target mode: !TBOK_HIBERNATION_POLICY!"
call :MenuRow "6" "Undo / Restore" "Gaming plan: !TBOK_POWERPLAN_POLICY!"
call :MenuRow "7" "EXIT" "Prefetcher plan: !TBOK_PREFETCH_DISPLAY!"
echo %CLR_OPTION% *                                                      *
echo %CLR_TITLE% *                                                      *
echo %CLR_warn% *      IF THIS HELPED YOU OUT -Buy me a coffee         *
echo %CLR_warn% *      "https://buymeacoffee.com/thebeardofl"          *                !TBOK_LOG_MODE_DISPLAY!
echo %CLR_TITLE% ****************************************************************************************************
echo %CLR_RESET%
:MenuAwaitInput
"%SystemRoot%\System32\choice.exe" /C 1234567 /N /M "Enter 1-7: "
set "MenuChoiceRC=!ERRORLEVEL!"
<nul set /p "=!CLR_RESET!"
color f0
<nul set /p "=!CLR_RESET!"
if "%MenuChoiceRC%"=="255" goto :MenuAwaitInput
if "%MenuChoiceRC%"=="7" goto :EXIT
if "%MenuChoiceRC%"=="6" (
    call :UndoRestoreMenu
    goto :MENU
)
if "%MenuChoiceRC%"=="5" (
    call :ToolsMenu
    goto :MENU
)
if "%MenuChoiceRC%"=="4" (
    call :GamingTweaks
    set "TBOK_OPERATION_RC=!ERRORLEVEL!"
    if not "!TBOK_OPERATION_RC!"=="0" set "TBOK_FINAL_RC=1"
    goto :Finished
)
if "%MenuChoiceRC%"=="3" (
    call :BeardSweeper
    set "TBOK_CLEANUP_RC=!ERRORLEVEL!"
call :BuildCleanupProfileInventory
if errorlevel 1 (
    call :LOG WARNING: Cleanup profile inventory query failed; creating one directory-only fallback inventory.
    set "TBOK_CLEANUP_PROFILE_INVENTORY=%TEMP%\TBOK-CleanupProfilesFallback-%COMPUTERNAME%-%RANDOM%-%RANDOM%.txt"
    for /d %%U in ("%SystemDrive%\Users\*") do echo %%~fU>>"!TBOK_CLEANUP_PROFILE_INVENTORY!"
    if not exist "!TBOK_CLEANUP_PROFILE_INVENTORY!" (
        call :LOG ERROR: Cleanup profile inventory fallback was not created.
        set "TBOK_FINAL_RC=1"
    )
)
    if not "!TBOK_CLEANUP_RC!"=="0" (
        set "TBOK_FINAL_RC=1"
    )
    set "TBOK_CLEANUP_RC="
    goto :Finished
	
)
if "%MenuChoiceRC%"=="2" (
    call :SYSTEMTWEAKS
    set "TBOK_OPERATION_RC=!ERRORLEVEL!"
    if not "!TBOK_OPERATION_RC!"=="0" set "TBOK_FINAL_RC=1"
    goto :Finished
)
if "%MenuChoiceRC%"=="1" (
    call :RunAudit
    set "AuditRC=!ERRORLEVEL!"
    call :LOG Interactive Audit returned exit code !AuditRC!.
    echo Press any key to return to the main menu...
    pause >nul
    goto :MENU
)
call :LOG ERROR: Unexpected menu return code: %MenuChoiceRC%.
goto :EXIT

:RESTART
call :LOG Restarting PC.
call :CleanupTemporaryPlans
set "TBOK_EXIT_RC=0"
if defined TBOK_FINAL_RC set "TBOK_EXIT_RC=!TBOK_FINAL_RC!"
endlocal
shutdown.exe /r /t 1
exit /b %TBOK_EXIT_RC%

:EXIT
call :LOG Script exiting.
call :CleanupTemporaryPlans
call :Delay 10
set "TBOK_EXIT_RC=0"
if defined TBOK_FINAL_RC set "TBOK_EXIT_RC=!TBOK_FINAL_RC!"
endlocal & exit /b %TBOK_EXIT_RC%

:CheckForUpdates
setlocal DisableDelayedExpansion
if not exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" (
    endlocal
    exit /b 0
)

set "TBOK_UPDATE_HELPER=%TEMP%\TBOK-Update-%RANDOM%-%RANDOM%.ps1"
set "TBOK_UPDATE_RAW=%TEMP%\TBOK-Update-%RANDOM%-%RANDOM%.raw"
findstr /B /L /C:"::TBOK-UPDATE-PS::" "%~f0" >"%TBOK_UPDATE_RAW%"
if errorlevel 1 goto :CheckForUpdatesCleanup

set "TBOK_UPDATE_RAW_ENV=%TBOK_UPDATE_RAW%"
set "TBOK_UPDATE_HELPER_ENV=%TBOK_UPDATE_HELPER%"
powershell.exe -NoLogo -NoProfile -NonInteractive -Command "$prefix='::TBOK-UPDATE-PS::';$lines=Get-Content -LiteralPath $env:TBOK_UPDATE_RAW_ENV -ErrorAction Stop;$output=foreach($line in $lines){if($line.StartsWith($prefix)){$line.Substring($prefix.Length)}};if(-not $output){exit 1};Set-Content -LiteralPath $env:TBOK_UPDATE_HELPER_ENV -Value $output -Encoding UTF8 -ErrorAction Stop;exit 0"
set "TBOK_UPDATE_EXTRACT_RC=%ERRORLEVEL%"
set "TBOK_UPDATE_RAW_ENV="
set "TBOK_UPDATE_HELPER_ENV="
if not "%TBOK_UPDATE_EXTRACT_RC%"=="0" goto :CheckForUpdatesCleanup

set "TBOK_UPDATE_SCRIPT=%~f0"
set "TBOK_UPDATE_ARGUMENTS=%*"
set "TBOK_UPDATE_WORKDIR=%CD%"
powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%TBOK_UPDATE_HELPER%"
set "TBOK_UPDATE_RC=%ERRORLEVEL%"
set "TBOK_UPDATE_SCRIPT="
set "TBOK_UPDATE_ARGUMENTS="
set "TBOK_UPDATE_WORKDIR="
if "%TBOK_UPDATE_RC%"=="10" goto :CheckForUpdatesUpdated

:CheckForUpdatesCleanup
if defined TBOK_UPDATE_HELPER if exist "%TBOK_UPDATE_HELPER%" del /q "%TBOK_UPDATE_HELPER%" >nul 2>&1
if defined TBOK_UPDATE_RAW if exist "%TBOK_UPDATE_RAW%" del /q "%TBOK_UPDATE_RAW%" >nul 2>&1
endlocal
exit /b 0

:CheckForUpdatesUpdated
if defined TBOK_UPDATE_HELPER if exist "%TBOK_UPDATE_HELPER%" del /q "%TBOK_UPDATE_HELPER%" >nul 2>&1
if defined TBOK_UPDATE_RAW if exist "%TBOK_UPDATE_RAW%" del /q "%TBOK_UPDATE_RAW%" >nul 2>&1
endlocal
exit /b 10

::TBOK-UPDATE-PS::$ErrorActionPreference = 'Stop'
::TBOK-UPDATE-PS::$scriptDirectory = Split-Path -Parent $env:TBOK_UPDATE_SCRIPT
::TBOK-UPDATE-PS::$payloadPath = Join-Path $scriptDirectory 'TBOKwinOptimizer-OfficialRelease.bat'
::TBOK-UPDATE-PS::$stagedPath = $payloadPath + '.update'
::TBOK-UPDATE-PS::$backupPath = $payloadPath + '.previous'
::TBOK-UPDATE-PS::$downloadPath = Join-Path $env:TEMP ('TBOK-Update-' + [Guid]::NewGuid().ToString('N') + '.bat')
::TBOK-UPDATE-PS::function Get-FileSha256 {
::TBOK-UPDATE-PS::    param([string]$Path)
::TBOK-UPDATE-PS::    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
::TBOK-UPDATE-PS::}
::TBOK-UPDATE-PS::function Start-TBOKScript {
::TBOK-UPDATE-PS::    param([string]$Path)
::TBOK-UPDATE-PS::    $quote = [char]34
::TBOK-UPDATE-PS::    $batchCommand = $quote + $Path + $quote
::TBOK-UPDATE-PS::    if ($env:TBOK_UPDATE_ARGUMENTS) { $batchCommand += ' ' + $env:TBOK_UPDATE_ARGUMENTS }
::TBOK-UPDATE-PS::    $commandArguments = '/d /c ' + $quote + $batchCommand + $quote
::TBOK-UPDATE-PS::    $process = Start-Process -FilePath $env:ComSpec -ArgumentList $commandArguments -WorkingDirectory $env:TBOK_UPDATE_WORKDIR -NoNewWindow -Wait -PassThru
::TBOK-UPDATE-PS::    return [int]$process.ExitCode
::TBOK-UPDATE-PS::}
::TBOK-UPDATE-PS::try {
::TBOK-UPDATE-PS::    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
::TBOK-UPDATE-PS::    $release = Invoke-RestMethod `
::TBOK-UPDATE-PS::        -Uri 'https://api.github.com/repos/TheBeardofKnowledge/TBOK-Win11Optimizer/releases/latest' `
::TBOK-UPDATE-PS::        -Headers @{ 'User-Agent' = 'TBOK-Win11Optimizer'; 'Accept' = 'application/vnd.github+json'; 'X-GitHub-Api-Version' = '2022-11-28' } `
::TBOK-UPDATE-PS::        -TimeoutSec 10
::TBOK-UPDATE-PS::    if ($release.draft -or $release.prerelease -or $release.tag_name -notmatch '^v(\d+\.\d+\.\d+)$') { throw 'GitHub did not return a stable semantic release' }
::TBOK-UPDATE-PS::    $asset = @($release.assets | Where-Object { $_.name -eq 'TBOKwinOptimizer.bat' })
::TBOK-UPDATE-PS::    if ($asset.Count -ne 1) { throw 'The stable release must contain exactly one TBOKwinOptimizer.bat asset' }
::TBOK-UPDATE-PS::    $assetUri = [Uri]$asset[0].browser_download_url
::TBOK-UPDATE-PS::    $expectedPath = '/TheBeardofKnowledge/TBOK-Win11Optimizer/releases/download/' + $release.tag_name + '/TBOKwinOptimizer.bat'
::TBOK-UPDATE-PS::    if ($assetUri.Host -ne 'github.com' -or $assetUri.AbsolutePath -ne $expectedPath) { throw 'The release asset URL did not match the expected upstream asset' }
::TBOK-UPDATE-PS::    if ($asset[0].digest -notmatch '^sha256:([0-9a-fA-F]{64})$') { throw 'The release asset did not publish a SHA-256 digest' }
::TBOK-UPDATE-PS::    $expectedHash = $Matches[1].ToLowerInvariant()
::TBOK-UPDATE-PS::    Write-Host ('Latest official release: ' + $release.tag_name + '.')
::TBOK-UPDATE-PS::    $installedHash = Get-FileSha256 -Path $env:TBOK_UPDATE_SCRIPT
::TBOK-UPDATE-PS::    if ($installedHash -eq $expectedHash) {
::TBOK-UPDATE-PS::        Write-Host ('Installed file matches the official release asset SHA-256: ' + $expectedHash)
::TBOK-UPDATE-PS::        exit 0
::TBOK-UPDATE-PS::    }
::TBOK-UPDATE-PS::    Write-Host ('Installed file differs from the official release asset. Installed SHA-256: ' + $installedHash + '; release SHA-256: ' + $expectedHash)
::TBOK-UPDATE-PS::    $payloadReady = $false
::TBOK-UPDATE-PS::    if (Test-Path -LiteralPath $payloadPath) {
::TBOK-UPDATE-PS::        $payloadHash = Get-FileSha256 -Path $payloadPath
::TBOK-UPDATE-PS::        $payloadReady = $payloadHash -eq $expectedHash
::TBOK-UPDATE-PS::    }
::TBOK-UPDATE-PS::    if (-not $payloadReady) {
::TBOK-UPDATE-PS::        Invoke-WebRequest -Uri $asset[0].browser_download_url -OutFile $downloadPath -UseBasicParsing -TimeoutSec 30
::TBOK-UPDATE-PS::        if ((Get-Item -LiteralPath $downloadPath).Length -ne [long]$asset[0].size) { throw 'The downloaded file size did not match the release metadata' }
::TBOK-UPDATE-PS::        $downloadHash = Get-FileSha256 -Path $downloadPath
::TBOK-UPDATE-PS::        if ($downloadHash -ne $expectedHash) { throw 'The downloaded file SHA-256 did not match the official release asset digest' }
::TBOK-UPDATE-PS::        Copy-Item -LiteralPath $downloadPath -Destination $stagedPath -Force
::TBOK-UPDATE-PS::        if (Test-Path -LiteralPath $payloadPath) {
::TBOK-UPDATE-PS::            if (Test-Path -LiteralPath $backupPath) { Remove-Item -LiteralPath $backupPath -Force }
::TBOK-UPDATE-PS::            [IO.File]::Replace($stagedPath, $payloadPath, $backupPath)
::TBOK-UPDATE-PS::        }
::TBOK-UPDATE-PS::        else { [IO.File]::Move($stagedPath, $payloadPath) }
::TBOK-UPDATE-PS::        $payloadReady = $true
::TBOK-UPDATE-PS::    }
::TBOK-UPDATE-PS::    Write-Host ('Running the BAT verified against official release ' + $release.tag_name + '.')
::TBOK-UPDATE-PS::    $env:TBOK_SKIP_AUTO_UPDATE = '1'
::TBOK-UPDATE-PS::    $processExitCode = Start-TBOKScript -Path $payloadPath
::TBOK-UPDATE-PS::    [IO.File]::WriteAllText($env:TBOK_UPDATE_RESULT, [string]$processExitCode, [Text.Encoding]::ASCII)
::TBOK-UPDATE-PS::    exit 10
::TBOK-UPDATE-PS::}
::TBOK-UPDATE-PS::catch {
::TBOK-UPDATE-PS::    Write-Host ('Could not verify or run the official GitHub Release; continuing with the installed file. ' + $_.Exception.Message)
::TBOK-UPDATE-PS::    exit 0
::TBOK-UPDATE-PS::}
::TBOK-UPDATE-PS::finally {
::TBOK-UPDATE-PS::    Remove-Item -LiteralPath $downloadPath -Force -ErrorAction SilentlyContinue
::TBOK-UPDATE-PS::    Remove-Item -LiteralPath $stagedPath -Force -ErrorAction SilentlyContinue
::TBOK-UPDATE-PS::}
:: Fixed-width menu helper. 54-character left field, no silent truncation.
