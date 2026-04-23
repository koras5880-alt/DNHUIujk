@echo off
echo Building BytecodeObfuscator...

REM Проверяем наличие cl.exe (MSVC)
where cl.exe >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo [!] cl.exe not found. Run this from Visual Studio Developer Command Prompt.
    echo [!] Or use: "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat"
    pause
    exit /b 1
)

REM Компилируем
cl.exe /O2 /MT /EHsc /std:c++17 main.cpp /link psapi.lib /out:BytecodeObfuscator.exe

if %ERRORLEVEL% EQU 0 (
    echo [+] Build successful: BytecodeObfuscator.exe
    del *.obj 2>nul
) else (
    echo [-] Build failed
)

pause
