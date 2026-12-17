@echo off
setlocal enabledelayedexpansion
title ESP32 libnet80211 - Force Strong T [All Boards]
color 0A

set "TOOLS=%LOCALAPPDATA%\Arduino15\packages\esp32\tools"
set "SYM=ieee80211_raw_frame_sanity_check"
set "WORK_DIR=%TEMP%\libnet_strong_work"
set "TMP_NM=%TEMP%\libnet_nm.txt"

echo ====================================================
echo   ESP32 ALL-BOARDS - FORCE STRONG SYMBOL T
echo ====================================================
echo.

if not exist "%TOOLS%" (
    echo [ERROR] Arduino ESP32 tools folder not found:
    echo         %TOOLS%
    pause
    exit /b 1
)

set "COUNT=0"
set "OK=0"
set "SKIP=0"

for /d %%C in ("%TOOLS%\esp32-arduino-libs\*") do (
    set "CHIP=%%~nxC"
    set "LIBNET=%%C\lib\libnet80211.a"
    if exist "!LIBNET!" (
        echo ----------------------------------------------------
        echo Target chip: !CHIP!
        echo Library    : !LIBNET!
        set "NM="
        set "OBJCOPY="
        set "AR="
        set "GCC="
        call :FindTools "!CHIP!"
        if defined NM (
            call :ProcessChip
        ) else (
            echo [SKIP] No matching toolchain found for !CHIP!
            set /a SKIP+=1
        )
    )
)

echo.
echo ====================================================
echo   SUMMARY  Processed: !COUNT!  OK: !OK!  Skipped: !SKIP!
echo ====================================================
pause
exit /b 0

:FindTools
set "CHIPNAME=%~1"
set "CANDIDATES="

if /i "%CHIPNAME%"=="esp32"   set "CANDIDATES=esp-x32"
if /i "%CHIPNAME%"=="esp32s2" set "CANDIDATES=esp-xs2"
if /i "%CHIPNAME%"=="esp32s3" set "CANDIDATES=esp-xs3"
if /i "%CHIPNAME%"=="esp32c3" set "CANDIDATES=esp-xc3"
if /i "%CHIPNAME%"=="esp32c6" set "CANDIDATES=esp-xc6"
if /i "%CHIPNAME%"=="esp32h2" set "CANDIDATES=esp-xh2"
if /i "%CHIPNAME%"=="esp32p4" set "CANDIDATES=esp-xp4"

if not defined CANDIDATES (
    for /d %%T in ("%TOOLS%\esp-x*") do set "CANDIDATES=!CANDIDATES! %%~nxT"
)

for %%T in (%CANDIDATES%) do (
    if not defined NM (
        for /d %%V in ("%TOOLS%\%%T\*") do (
            if not defined NM (
                for %%P in (xtensa-esp32-elf xtensa-esp-elf riscv32-esp-elf) do (
                    if not defined NM (
                        if exist "%%V\bin\%%P-nm.exe" (
                            set "NM=%%V\bin\%%P-nm.exe"
                            set "OBJCOPY=%%V\bin\%%P-objcopy.exe"
                            set "AR=%%V\bin\%%P-ar.exe"
                            set "GCC=%%V\bin\%%P-gcc.exe"
                        )
                    )
                )
            )
        )
    )
)
exit /b 0

:ProcessChip
set /a COUNT+=1

set "BINDING="
"%NM%" "%LIBNET%" 2>nul | findstr /r /c:" [TW] %SYM%$" > "%TMP_NM%"
findstr /c:" T %SYM%" "%TMP_NM%" >nul && set "BINDING=T"
if not defined BINDING findstr /c:" W %SYM%" "%TMP_NM%" >nul && set "BINDING=W"
del "%TMP_NM%" 2>nul

echo Current binding: !BINDING!

if /i "!BINDING!"=="T" (
    echo [OK] Already STRONG T.
    set /a OK+=1
    exit /b 0
)

if /i "!BINDING!" neq "W" (
    echo [SKIP] Symbol not found as T or W in this library.
    set /a SKIP+=1
    exit /b 0
)

if not exist "%LIBNET%.stock" copy /y "%LIBNET%" "%LIBNET%.stock" >nul

if exist "%WORK_DIR%" rmdir /s /q "%WORK_DIR%"
mkdir "%WORK_DIR%"
pushd "%WORK_DIR%"

"%AR%" x "%LIBNET%" >nul 2>&1
if errorlevel 1 goto :chipfail

set "TARGET_OBJ="
for %%f in (*.o) do (
    "%NM%" "%%f" 2>nul | findstr /r /c:" [WT] %SYM%$" >nul
    if not errorlevel 1 set "TARGET_OBJ=%%f"
)
if not defined TARGET_OBJ goto :chipfail

"%OBJCOPY%" --redefine-sym %SYM%=%SYM%_orig "!TARGET_OBJ!" >nul 2>&1
if errorlevel 1 goto :chipfail

(
echo #include ^<stdint.h^>
echo extern int %SYM%_orig^(int32_t, int32_t, int32_t^);
echo int %SYM%^(int32_t a, int32_t b, int32_t c^) {
echo     return 0;
echo }
) > strong_wrapper.c

"%GCC%" -c strong_wrapper.c -o strong_wrapper.o >nul 2>&1
if errorlevel 1 goto :chipfail

if exist filelist.txt del filelist.txt
for %%f in (*.o) do echo "%%f">> filelist.txt

del /f /q "%LIBNET%"
"%AR%" rcs "%LIBNET%" @filelist.txt >nul 2>&1
if errorlevel 1 (
    copy /y "%LIBNET%.stock" "%LIBNET%" >nul
    goto :chipfail
)

popd >nul
rmdir /s /q "%WORK_DIR%" 2>nul

set "NEWBIND="
"%NM%" "%LIBNET%" 2>nul | findstr /r /c:" [TW] %SYM%$" > "%TMP_NM%"
findstr /c:" T %SYM%" "%TMP_NM%" >nul && set "NEWBIND=T"
del "%TMP_NM%" 2>nul

echo New binding: !NEWBIND!
if /i "!NEWBIND!"=="T" (
    echo [SUCCESS] Converted to STRONG T.
    set /a OK+=1
) else (
    echo [WARN] Expected T, got !NEWBIND!.
)
exit /b 0

:chipfail
popd >nul 2>nul
rmdir /s /q "%WORK_DIR%" 2>nul
echo [FAILED] Patch failed. Backup at %LIBNET%.stock
set /a SKIP+=1
exit /b 1