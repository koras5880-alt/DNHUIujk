@echo off
echo === Building BytecodeObfuscator ===

REM Попробуем найти любой доступный компилятор
echo [*] Searching for compilers...

REM Проверяем cl.exe (MSVC)
where cl.exe >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    echo [+] Found MSVC cl.exe
    echo [*] Building with MSVC...
    cl.exe /O2 /MT /EHsc /std:c++17 simple_build.cpp /link psapi.lib /out:BytecodeObfuscator.exe
    if %ERRORLEVEL% EQU 0 (
        echo [+] Build successful: BytecodeObfuscator.exe
        del *.obj 2>nul
        goto :success
    )
)

REM Проверяем g++ (MinGW)
where g++.exe >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    echo [+] Found MinGW g++.exe
    echo [*] Building with MinGW...
    g++.exe -O2 -std=c++17 -static -static-libgcc -static-libstdc++ simple_build.cpp -lpsapi -o BytecodeObfuscator.exe
    if %ERRORLEVEL% EQU 0 (
        echo [+] Build successful: BytecodeObfuscator.exe
        goto :success
    )
)

REM Проверяем clang++
where clang++.exe >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    echo [+] Found Clang clang++.exe
    echo [*] Building with Clang...
    clang++.exe -O2 -std=c++17 -static simple_build.cpp -lpsapi -o BytecodeObfuscator.exe
    if %ERRORLEVEL% EQU 0 (
        echo [+] Build successful: BytecodeObfuscator.exe
        goto :success
    )
)

echo [-] No C++ compiler found!
echo [-] Please install one of:
echo     - Visual Studio (cl.exe)
echo     - MinGW-w64 (g++.exe)
echo     - Clang (clang++.exe)
echo.
echo [*] You can download MinGW from:
echo     https://github.com/skeeto/w64devkit/releases
echo     https://github.com/niXman/mingw-builds-binaries/releases
goto :end

:success
echo.
echo [+] BytecodeObfuscator.exe ready to use!
echo [!] Run as Administrator for memory patching

:end
pause