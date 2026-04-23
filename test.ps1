# Тест обфускации jvm.dll
$jvmPath = "C:\Program Files\Java\jre1.8.0_481\bin\server\jvm.dll"

Write-Host "=== Testing Bytecode Obfuscator ===" -ForegroundColor Cyan
Write-Host "Target: $jvmPath" -ForegroundColor Yellow

if (Test-Path $jvmPath) {
    Write-Host "[+] File found!" -ForegroundColor Green
    
    # Загружаем основной скрипт
    . .\run.ps1
    
    # Вызываем функцию патча напрямую
    PatchFile $jvmPath
} else {
    Write-Host "[-] File not found!" -ForegroundColor Red
}

Write-Host "`nPress Enter to exit..."
Read-Host