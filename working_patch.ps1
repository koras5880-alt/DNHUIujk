# Рабочий патчер JVM.dll
$PATTERN_1 = 524294      # 0x80006
$PATTERN_2 = 4242546329  # 0xFCE01E99

$jvmPath = "C:\Program Files\Java\jre1.8.0_481\bin\server\jvm.dll"

Write-Host "=== JVM.dll Patcher (Working Version) ===" -ForegroundColor Cyan
Write-Host "Target: $jvmPath" -ForegroundColor Yellow
Write-Host ""

if (!(Test-Path $jvmPath)) {
    Write-Host "[-] File not found!" -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit
}

try {
    # Создаем бэкап
    $backupPath = "$jvmPath.backup"
    if (!(Test-Path $backupPath)) {
        Write-Host "[*] Creating backup..." -ForegroundColor Yellow
        Copy-Item $jvmPath $backupPath
        Write-Host "[+] Backup created: $backupPath" -ForegroundColor Green
    } else {
        Write-Host "[+] Backup already exists" -ForegroundColor Green
    }
    
    # Читаем файл
    Write-Host "[*] Loading file..." -ForegroundColor Yellow
    $bytes = [System.IO.File]::ReadAllBytes($jvmPath)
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
    
    # Записываем изменения
    Write-Host "[*] Writing patched file..." -ForegroundColor Yellow
    [System.IO.File]::WriteAllBytes($jvmPath, $bytes)
    
    Write-Host ""
    Write-Host "=== SUCCESS! ===" -ForegroundColor Green
    Write-Host "Patched $patchCount patterns in jvm.dll" -ForegroundColor Green
    Write-Host "Backup saved as: $backupPath" -ForegroundColor Green
    Write-Host ""
    Write-Host "InjGen should no longer detect patterns!" -ForegroundColor Cyan
    
} catch {
    Write-Host "[-] Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "[-] Make sure you run as Administrator!" -ForegroundColor Red
}

Write-Host ""
Write-Host "Press Enter to exit..."
Read-Host