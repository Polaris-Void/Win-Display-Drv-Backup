@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Display Driver Backup Utility
:: Set while delayed expansion is still off, so "!" in %SystemDrive% stays literal.
set "BACKUP_DIR=%SystemDrive%\Backup_Display_Driver"

:: --- Privilege Check ---
:: The script path is handed to PowerShell through an environment
:: variable, never interpolated into the command text, so a path
:: containing an apostrophe (or any other special character) cannot
:: break or alter the elevation command. Delayed expansion is still
:: off here, so "!" in the path is literal too. The "elevated"
:: argument marks the relaunched copy: if it still has no admin
:: rights, it reports that instead of requesting UAC forever.
net session >nul 2>&1
if not errorlevel 1 goto :ADMIN_OK
if "%~1"=="elevated" goto :ELEVATION_FAILED
echo [INFO] Requesting Administrator privileges...
set "POLARIS_SELF=%~f0"
:: Wait for the elevated copy and propagate its exit code, so a
:: caller checking this process sees the real result (0/1/2/3),
:: not an unconditional 0. Exit 1223 is a private sentinel for
:: "UAC was cancelled/failed" (mapped back to 1 below), so it is
:: not confused with the elevated copy itself exiting 1.
powershell -NoProfile -Command "try { $p=Start-Process -FilePath $env:POLARIS_SELF -ArgumentList 'elevated' -Verb RunAs -Wait -PassThru -ErrorAction Stop; $p.WaitForExit(); if ($null -eq $p.ExitCode) { exit 1 }; exit $p.ExitCode } catch { exit 1223 }"
set "ELEV_EXIT=%ERRORLEVEL%"
if "%ELEV_EXIT%"=="1223" goto :ELEVATION_CANCELLED
exit /b %ELEV_EXIT%

:ELEVATION_FAILED
echo [ERROR] Still not running as administrator after elevation.
echo [ERROR] Nothing was changed. Run this script as administrator manually.
pause
exit /b 1

:ELEVATION_CANCELLED
echo [WARN] Administrator elevation was cancelled or failed. Nothing was changed.
pause
exit /b 1

:ADMIN_OK
setlocal EnableExtensions EnableDelayedExpansion
set "RESULT=1"


cls
echo ===================================================
echo           DISPLAY DRIVER BACKUP UTILITY
echo ===================================================
echo.
echo [STATUS] Target Directory: %BACKUP_DIR%

:: --- Warn about accumulated older packages ---
set "EXISTING=0"
dir /s /b "%BACKUP_DIR%\*.inf" >nul 2>&1
if !errorlevel! EQU 0 (
    set "EXISTING=1"
    echo [WARN] The backup folder already contains driver packages.
    echo [WARN] Older versions are kept, not replaced, and Restore installs
    echo [WARN] every package in the folder. For a clean backup, cancel now,
    echo [WARN] rename or delete the old folder first, then run Backup again.
)

:: --- Confirmation (before anything is created or written) ---
if "%EXISTING%"=="1" (
    choice /C YN /N /M "Continue and add to the existing packages? [Y/N] "
) else (
    choice /C YN /N /M "Export Display drivers to this folder now? [Y/N] "
)
if !errorlevel! NEQ 1 (
    echo [INFO] Backup cancelled. Nothing was changed.
    set "RESULT=2"
    goto :END
)

:: --- Create Directory ---
if not exist "%BACKUP_DIR%" (
    echo [INFO] Creating backup directory...
    mkdir "%BACKUP_DIR%" >nul 2>&1
    if !errorlevel! NEQ 0 (
        echo [ERROR] Failed to create directory. Check permissions.
        goto :END
    )
)

:: --- Execute Backup ---
echo [INFO] Exporting Display class drivers only.
echo Please wait...
echo ---------------------------------------------------

powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $dest=$env:BACKUP_DIR; $guid='{4d36e968-e325-11ce-bfc1-08002be10318}'; try { $drivers = @(Get-WindowsDriver -Online | Where-Object { (($_.ClassGuid -eq $guid) -or ($_.ClassName -eq 'Display')) -and ($_.Driver -like 'oem*.inf') }) } catch { Write-Host '[ERROR] Get-WindowsDriver failed. Run elevated and ensure Windows image is healthy.'; exit 1 }; if ($drivers.Count -eq 0) { Write-Host '[WARN] No third-party Display class drivers found.'; exit 2 }; $failed=0; $exported=0; foreach ($d in $drivers) { Write-Host ('[DRIVER] ' + $d.Driver + ' | ' + $d.ProviderName); pnputil.exe /export-driver $d.Driver $dest | Out-Null; if ($LASTEXITCODE -ne 0) { Write-Host ('[ERROR] Export failed: ' + $d.Driver); $failed++ } else { Write-Host ('[SUCCESS] Exported: ' + $d.Driver); $exported++ } }; Write-Host ('[INFO] Exported ' + $exported + ' of ' + $drivers.Count + ' Display driver package(s); ' + $failed + ' failed.'); if ($failed -gt 0) { exit 1 } else { exit 0 }"

set "PS_EXIT=%ERRORLEVEL%"
echo ---------------------------------------------------
if "%PS_EXIT%"=="0" (
    echo [SUCCESS] Display drivers backed up successfully.
    set "RESULT=0"
) else if "%PS_EXIT%"=="2" (
    echo [WARN] No Display drivers were exported.
    set "RESULT=3"
) else (
    echo [ERROR] Display driver export failed with exit code %PS_EXIT%.
    set "RESULT=1"
)

:END
echo.
timeout /t 5
exit /b %RESULT%
