@echo off
setlocal enabledelayedexpansion

:: ============================================================
:: Hot Update Packaging Script
:: Usage:
::   Package.bat base <version> [platform]
::   Package.bat patch <version> <base_version> [platform]
::
:: Examples:
::   Package.bat base 1.0.0
::   Package.bat patch 1.0.1 1.0.0
::   Package.bat base 1.0.0 Android
:: ============================================================

:: Configuration paths
set "UE_ROOT=D:\Unreal\UE_5.9"
set "UE_EDITOR=%UE_ROOT%\Engine\Binaries\Win64\UnrealEditor-Cmd.exe"
set "UE_BUILD=%UE_ROOT%\Engine\Build\BatchFiles\Build.bat"
set "UAT=%UE_ROOT%\Engine\Build\BatchFiles\RunUAT.bat"
set "PROJECT=%~dp0GameUpdate.uproject"

:: Check parameters
if "%~1"=="" goto :show_help
if "%~2"=="" goto :show_help

set "MODE=%~1"
set "VERSION=%~2"
set "BASE_VERSION=%~3"
set "PLATFORM=%~4"
if /i "%MODE%"=="base" set "PLATFORM=%~3"

:: Default platform is Windows
if "%PLATFORM%"=="" set "PLATFORM=Windows"

:: Check mode
if /i "%MODE%"=="base" goto :check_base
if /i "%MODE%"=="patch" goto :check_patch
echo [ERROR] Unknown mode '%MODE%', supported: base or patch
exit /b 1

:check_base
if not exist "%UE_EDITOR%" (
    echo [ERROR] UnrealEditor-Cmd.exe not found
    echo Path: %UE_EDITOR%
    exit /b 1
)
if not exist "%UAT%" (
    echo [ERROR] RunUAT.bat not found
    echo Path: %UAT%
    exit /b 1
)
if not exist "%PROJECT%" (
    echo [ERROR] Project file not found
    echo Path: %PROJECT%
    exit /b 1
)
goto :start_base

:check_patch
if "%BASE_VERSION%"=="" (
    echo [ERROR] Patch requires base version
    echo Usage: Package.bat patch ^<version^> ^<base_version^> [platform]
    exit /b 1
)
if not exist "%UE_EDITOR%" (
    echo [ERROR] UnrealEditor-Cmd.exe not found
    exit /b 1
)
goto :start_patch

:: ============================================================
:: Base Package Build
:: ============================================================
:start_base
echo.
echo ============================================================
echo   Base Package Build
echo ============================================================
echo Version:  %VERSION%
echo Platform: %PLATFORM%
echo.

set "BASE_BUILD_ARGS="
if /i "%PLATFORM%"=="Windows" (
    if not exist "%UE_BUILD%" (
        echo [ERROR] Build.bat not found
        echo Path: %UE_BUILD%
        exit /b 1
    )

    rem Compile the packaged Game target separately from the editor dependency used for cooking.
    echo Building GameUpdate Win64 Development...
    call "%UE_BUILD%" GameUpdate Win64 Development -Project="%PROJECT%" -WaitMutex
    if errorlevel 1 (
        echo [ERROR] GameUpdate Win64 Development build failed
        exit /b 1
    )
    set "BASE_BUILD_ARGS=-skipbuild"
)

echo Packaging the base version...
echo ------------------------------------------------------------
"%UE_EDITOR%" "%PROJECT%" -run=HotUpdate -mode=base -version=%VERSION% -platform=%PLATFORM% %BASE_BUILD_ARGS%
if errorlevel 1 (
    echo.
    echo [ERROR] Base package build failed
    exit /b 1
)

echo.
echo ============================================================
echo   Base Package Build Successful!
echo ============================================================
echo Version:  %VERSION%
echo Platform: %PLATFORM%
echo Output:   %~dp0Saved\HotUpdateBuild\Base\%VERSION%\
echo.
goto :end

:: ============================================================
:: Patch Package Build
:: ============================================================
:start_patch
echo.
echo ============================================================
echo   Patch Package Build
echo ============================================================
echo Patch Version: %VERSION%
echo Base Version:  %BASE_VERSION%
echo Platform:      %PLATFORM%
echo.

:: Check if base version exists (fallback to legacy HotUpdateVersions before migration)
if not exist "Saved\HotUpdateBuild\Versions\%BASE_VERSION%\%PLATFORM%\filemanifest.json" (
    if not exist "Saved\HotUpdateVersions\%BASE_VERSION%\%PLATFORM%\filemanifest.json" (
        echo [ERROR] Base version %BASE_VERSION% manifest not found
        echo Run first: Package.bat base %BASE_VERSION% %PLATFORM%
        exit /b 1
    )
)

:: Build patch package
echo Building patch package (incremental Cook)...
echo ------------------------------------------------------------
"%UE_EDITOR%" "%PROJECT%" -run=HotUpdate -mode=patch -version=%VERSION% -baseversion=%BASE_VERSION% -platform=%PLATFORM% -incrementalcook -skipbuild
if errorlevel 1 (
    echo.
    echo [ERROR] Patch package build failed
    exit /b 1
)

echo.
echo ============================================================
echo   Patch Package Build Successful!
echo ============================================================
echo Patch Version: %VERSION%
echo Base Version:  %BASE_VERSION%
echo Platform:      %PLATFORM%
echo Output:        Saved\HotUpdateBuild\Versions\%VERSION%\%PLATFORM%\
echo.
goto :end

:: ============================================================
:: Help
:: ============================================================
:show_help
echo.
echo ============================================================
echo   Hot Update Packaging Script
echo ============================================================
echo.
echo Usage:
echo   Package.bat base ^<version^> [platform]
echo   Package.bat patch ^<version^> ^<base_version^> [platform]
echo.
echo Parameters:
echo   mode          Package mode: base or patch
echo   version       Version number (e.g. 1.0.0)
echo   base_version  Base version (patch mode only)
echo   platform      Target platform (default: Windows)
echo                 Support: Windows, Android, IOS
echo.
echo Examples:
echo   Package.bat base 1.0.0
echo   Package.bat base 1.0.0 Android
echo   Package.bat patch 1.0.1 1.0.0
echo   Package.bat patch 1.0.1 1.0.0 Android
echo.
echo Notes:
echo   - Windows base packages compile the GameUpdate Win64 target before staging
echo   - Patch package uses incremental Cook, only processes changed assets
echo   - Base output: Saved\HotUpdateBuild\Base\^<version^>\
echo   - Patch output: Saved\HotUpdateBuild\Versions\^<version^>\^<platform^>\
echo.
goto :end

:end
endlocal
