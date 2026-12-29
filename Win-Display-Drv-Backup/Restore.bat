@echo off
setlocal EnableExtensions EnableDelayedExpansion
title Display Driver Restore Utility

:: --- Privilege Check ---
net session >nul 2>&1
if %errorLevel% NEQ 0 (
    echo [INFO] Requesting Administrator privileges...
    powershell -NoProfile -Command "try { Start-Process -FilePath '%~f0' -Verb RunAs -ErrorAction Stop } catch { exit 1 }"
    if !errorlevel! NEQ 0 (
        echo [WARN] Administrator elevation was cancelled or failed. Nothing was changed.
        pause
    )
    exit /b
)

:: --- Configuration ---
set "BACKUP_DIR=%SystemDrive%\Backup_Display_Driver"

cls
echo ===================================================
echo           DISPLAY DRIVER RESTORE UTILITY
echo ===================================================
echo.
echo [STATUS] Source Directory: %BACKUP_DIR%

:: --- Validate Backup Directory ---
if not exist "%BACKUP_DIR%" (
    echo [ERROR] Display backup directory not found.
    echo [ERROR] Expected path:
    echo %BACKUP_DIR%
    goto :END
)

dir /s /b "%BACKUP_DIR%\*.inf" >nul 2>&1
if !errorlevel! NEQ 0 (
    echo [WARN] No INF files found in backup directory.
    goto :END
)

:: --- Confirmation ---
set /a INF_COUNT=0
for /r "%BACKUP_DIR%" %%F in (*.inf) do set /a INF_COUNT+=1
echo [WARN] %INF_COUNT% driver package^(s^) in this folder will be installed,
echo [WARN] including any older versions accumulated from earlier backups.
echo [WARN] Only continue if you trust every package in the folder.
choice /C YN /N /M "Install these Display drivers now? [Y/N] "
if !errorlevel! NEQ 1 (
    echo [INFO] Restore cancelled. Nothing was changed.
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
) else if "%PNP_EXIT%"=="3010" (
    echo [SUCCESS] Display drivers restored successfully.
    echo [INFO] Windows reports a restart is required ^(exit code 3010^).
    echo [INFO] Restart the computer to finish applying the drivers.
) else (
    echo [ERROR] Display driver restoration failed with exit code %PNP_EXIT%.
)

:END
echo.
timeout /t 5
exit /b