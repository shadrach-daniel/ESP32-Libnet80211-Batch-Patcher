@echo off
setlocal enabledelayedexpansion
title ESP32 Libnet Patch Verifier
color 0E

echo ====================================================
echo   ESP32 Libnet Symbol Verifier - Target: STRONG T
echo ====================================================
echo.

set "ARDUINO_PATH=%LOCALAPPDATA%\Arduino15\packages\esp32"
set "SYM=ieee80211_raw_frame_sanity_check"

echo [1/3] Locating libnet80211.a...
set "LIBNET="
for /f "delims=" %%i in ('dir /b /s "%ARDUINO_PATH%\tools\esp32-arduino-libs\esp32\lib\libnet80211.a" 2^>nul') do set "LIBNET=%%i"
if not defined LIBNET (
    echo [ERROR] libnet80211.a not found.
    goto :error
)
echo       - Found: %LIBNET%
echo.

echo [2/3] Locating nm.exe...
set "NM_EXE="
for /f "delims=" %%i in ('dir /b /s "%ARDUINO_PATH%\tools\xtensa-esp32-elf-nm.exe" 2^>nul') do set "NM_EXE=%%i"
if not defined NM_EXE (
    echo [ERROR] nm.exe not found.
    goto :error
)
echo       - Found: %NM_EXE%
echo.

echo [3/3] Checking symbol binding for '%SYM%'...
echo.

set "TMP_NM=%TEMP%\verify_nm_%RANDOM%.txt"
"%NM_EXE%" "%LIBNET%" 2>nul | findstr /r /c:" [TW] %SYM%$" > "%TMP_NM%"

set "BINDING="
findstr /c:" T %SYM%" "%TMP_NM%" >nul && set "BINDING=T"
if not defined BINDING findstr /c:" W %SYM%" "%TMP_NM%" >nul && set "BINDING=W"
del "%TMP_NM%" 2>nul

echo ----------------------------------------------------
if /i "!BINDING!"=="T" (
    echo [SUCCESS] Library is STRONG T. Target achieved.
) else if /i "!BINDING!"=="W" (
    echo [FAILED] Library is WEAK W. Run libnet.bat to make it T.
) else (
    echo [ERROR] Could not find T or W definition.
)
echo ----------------------------------------------------
echo.
pause
exit /b 0

:error
echo Failed to verify. Check Arduino15 paths.
pause
exit /b 1