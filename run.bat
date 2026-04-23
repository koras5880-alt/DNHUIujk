@echo off
title Bytecode Obfuscator
echo === Bytecode Obfuscator ===
echo.
echo This tool obfuscates patterns 0x80006 and 0xFCE01E99 in jvm.dll
echo to bypass injection detectors like InjGen.
echo.
echo Choose mode:
echo 1. Patch file (jvm.dll)
echo 2. Patch memory (javaw.exe process)
echo 3. Both
echo.
set /p choice="Your choice: "

powershell.exe -ExecutionPolicy Bypass -File "%~dp0run.ps1" -Mode "%choice%"
pause