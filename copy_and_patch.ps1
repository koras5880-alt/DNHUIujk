# Копируем jvm.dll и патчим копию
$originalPath = "C:\Program Files\Java\jre1.8.0_481\bin\server\jvm.dll"
$copyPath = "C:\Users\aigul\Desktop\cmd\BytecodeObfuscator\jvm_patched.dll"

$PATTERN_1 = 524294      # 0x80006
$PATTERN_2 = 4242546329  # 0xFCE01E99

Write-Host "=== Copy and Patch JVM.dll ===" -ForegroundColor Cyan
Write-Host ""

# Копируем файл
Write-Host "[*] Copying jvm.dll to desktop..." -ForegroundColor Yellow
Copy-Item $originalPath $copyPath -Force
Write-Host "[+] Copied to: $copyPath" -ForegroundColor Green

# Читаем копию
Write-Host "[*] Loading copy..." -ForegroundColor Yellow
$bytes = [System.IO.File]::ReadAllBytes($copyPath)
Write-Host "[+] Loaded $($bytes.Length) bytes" -ForegroundColor Green

$patchCount = 0
$offsets = @()

# Ищем паттерны
Write-Host "[*] Searching for patterns..." -ForegroundColor Yellow

for ($i = 0; $i -le $bytes.Length - 4; $i++) {
    $dword = [BitConverter]::ToUInt32($bytes, $i)
    
    if ($dword -eq $PATTERN_1 -or $dword -eq $PATTERN_2) {
        $offsets += $i
        Write-Host "[+] Found pattern at offset 0x$($i.ToString('X')): 0x$($dword.ToString('X'))" -ForegroundColor Green
    }
}

if ($offsets.Count -eq 0) {
    Write-Host "[-] No patterns found!" -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit
}

Write-Host ""
Write-Host "[*] Patching $($offsets.Count) patterns..." -ForegroundColor Yellow

# Патчим найденные паттерны
foreach ($offset in $offsets) {
    $oldValue = [BitConverter]::ToUInt32($bytes, $offset)
    $newValue = Get-Random -Min 0x10000000 -Max 0x7FFFFFFF
    
    # Заменяем значение
    $newBytes = [BitConverter]::GetBytes([uint32]$newValue)
    [Array]::Copy($newBytes, 0, $bytes, $offset, 4)
    
    Write-Host "[+] Patch 0x$($offset.ToString('X')): 0x$($oldValue.ToString('X')) -> 0x$($newValue.ToString('X'))" -ForegroundColor Green
    $patchCount++
}

# Записываем патченую копию
Write-Host "[*] Writing patched copy..." -ForegroundColor Yellow
[System.IO.File]::WriteAllBytes($copyPath, $bytes)

Write-Host ""
Write-Host "=== SUCCESS! ===" -ForegroundColor Green
Write-Host "Patched copy saved as: $copyPath" -ForegroundColor Green
Write-Host ""
Write-Host "Now you need to:" -ForegroundColor Cyan
Write-Host "1. Stop all Java processes" -ForegroundColor White
Write-Host "2. Replace original jvm.dll with patched copy" -ForegroundColor White
Write-Host "3. Or use the patched copy directly" -ForegroundColor White

Write-Host ""
Write-Host "Press Enter to exit..."
Read-Host