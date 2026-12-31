@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Display Driver Restore Utility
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
:: net session also fails when the Server service is disabled, even for
:: a real administrator. Fall back to checking the elevated
:: Administrators role through PowerShell before requesting UAC, so an
:: already-elevated admin is not sent to a dead end. An unelevated
:: admin (split token) does not pass this check and still gets UAC.
powershell -NoProfile -Command "try { $id=[System.Security.Principal.WindowsIdentity]::GetCurrent(); $p=New-Object System.Security.Principal.WindowsPrincipal($id); if($p.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)){ exit 0 }; exit 1 } catch { exit 1 }" >nul 2>&1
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
echo [ERROR] Nothing was changed. Run this script as administrator manually; if it still fails, PowerShell may be blocked.
pause
exit /b 1

:ELEVATION_CANCELLED
echo [WARN] Administrator elevation was cancelled or failed. Nothing was changed.
pause
exit /b 1

:ADMIN_OK
set "RESULT=1"
:: The backup path must be a real folder. A FILE with that name is a
:: clear error up front, not a vague DISM/PnPUtil failure later. If it
:: is a junction/symlink, resolve and show the real target before the
:: confirmation, so export/install never silently goes elsewhere.
:: This runs before delayed expansion, so "!" in a target path stays
:: literal when it is stored.
if exist "%BACKUP_DIR%" if not exist "%BACKUP_DIR%\" (
    echo [ERROR] The backup path exists but is a file, not a folder:
    echo %BACKUP_DIR%
    echo [ERROR] Rename or delete that file yourself first, then retry.
    goto :END
)
set "BACKUP_REAL="
for /f "delims=" %%R in ('powershell -NoProfile -Command "try { $i=Get-Item -LiteralPath $env:BACKUP_DIR -Force -ErrorAction Stop; if(($i.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0){ if($i.Target){ $i.Target } else { 'LINK' } } } catch { }" 2^>nul') do set "BACKUP_REAL=%%R"
setlocal EnableExtensions EnableDelayedExpansion


cls
echo ===================================================
echo           DISPLAY DRIVER RESTORE UTILITY
echo ===================================================
echo.
echo [STATUS] Source Directory: %BACKUP_DIR%
if defined BACKUP_REAL echo [WARN] That path is a junction/symlink; real target: !BACKUP_REAL!

:: --- Validate Backup Directory ---
if not exist "%BACKUP_DIR%\" (
    echo [ERROR] Display backup directory not found.
    echo [ERROR] Expected path:
    echo %BACKUP_DIR%
    goto :END
)

dir /s /b "%BACKUP_DIR%\*.inf" >nul 2>&1
if !errorlevel! NEQ 0 (
    echo [WARN] No INF files found in backup directory. Nothing to install.
    set "RESULT=3"
    goto :END
)

:: --- Confirmation ---
set /a INF_COUNT=0
for /r "%BACKUP_DIR%" %%F in (*.inf) do set /a INF_COUNT+=1
echo [WARN] %INF_COUNT% INF file^(s^) found in this folder. Every driver
echo [WARN] package under it will be installed, including any older
echo [WARN] versions accumulated from earlier backups.
echo [WARN] Only continue if you trust every package in the folder.
choice /C YN /N /M "Install these Display drivers now? [Y/N] "
if !errorlevel! NEQ 1 (
    echo [INFO] Restore cancelled. Nothing was changed.
    set "RESULT=2"
    goto :END
)

:: --- Execute Restore ---
echo [INFO] Restoring Display drivers from backup.
echo Please wait...
echo ---------------------------------------------------

pnputil /add-driver "%BACKUP_DIR%\*.inf" /subdirs /install
set "PNP_EXIT=!errorlevel!"
echo ---------------------------------------------------
if "%PNP_EXIT%"=="0" (
    echo [SUCCESS] Display drivers restored successfully.
    echo [INFO] A system restart is recommended to apply changes.
    set "RESULT=0"
) else if "%PNP_EXIT%"=="3010" (
    echo [SUCCESS] Display drivers restored successfully.
    echo [INFO] Windows reports a restart is required ^(exit code 3010^).
    echo [INFO] Restart the computer to finish applying the drivers.
    set "RESULT=0"
) else (
    echo [ERROR] Display driver restoration failed with exit code %PNP_EXIT%.
    echo [ERROR] Some packages may still have installed; see the pnputil
    echo [ERROR] output above for which ones succeeded or were rejected.
    set "RESULT=1"
)

:END
echo.
timeout /t 5 2>nul
exit /b %RESULT%
