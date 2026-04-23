# Отладочный поиск паттернов в jvm.dll
$PATTERN_1 = 524294      # 0x80006
$PATTERN_2 = 4242546329  # 0xFCE01E99

$jvmPath = "C:\Program Files\Java\jre1.8.0_481\bin\server\jvm.dll"

Write-Host "=== Debug Pattern Search ===" -ForegroundColor Cyan
Write-Host "Target: $jvmPath" -ForegroundColor Yellow
Write-Host "Pattern 1: 0x$($PATTERN_1.ToString('X')) ($PATTERN_1)" -ForegroundColor White
Write-Host "Pattern 2: 0x$($PATTERN_2.ToString('X')) ($PATTERN_2)" -ForegroundColor White
Write-Host ""

if (Test-Path $jvmPath) {
    Write-Host "[+] File found! Size: $((Get-Item $jvmPath).Length / 1MB) MB" -ForegroundColor Green
    
    $bytes = [System.IO.File]::ReadAllBytes($jvmPath)
    Write-Host "[+] Loaded $($bytes.Length) bytes" -ForegroundColor Green
    
    # Поиск по всем байтам (не только по 4)
    $found1 = 0
    $found2 = 0
    
    Write-Host "[*] Searching for patterns..." -ForegroundColor Yellow
    
    # Поиск паттерна 1 (0x80006) - разные варианты
    $pattern1_bytes = [BitConverter]::GetBytes([uint32]$PATTERN_1)
    $pattern2_bytes = [BitConverter]::GetBytes([uint32]$PATTERN_2)
    
    Write-Host "Pattern 1 bytes: $($pattern1_bytes -join ' ')" -ForegroundColor Cyan
    Write-Host "Pattern 2 bytes: $($pattern2_bytes -join ' ')" -ForegroundColor Cyan
    
    for ($i = 0; $i -le $bytes.Length - 4; $i++) {
        # Проверяем little-endian DWORD
        if ($i % 100000 -eq 0) {
            Write-Progress -Activity "Searching" -Status "Position $i / $($bytes.Length)" -PercentComplete (($i / $bytes.Length) * 100)
        }
        
        $dword = [BitConverter]::ToUInt32($bytes, $i)
        
        if ($dword -eq $PATTERN_1) {
            Write-Host "[+] FOUND Pattern 1 at offset 0x$($i.ToString('X')): 0x$($dword.ToString('X'))" -ForegroundColor Green
            $found1++
        }
        
        if ($dword -eq $PATTERN_2) {
            Write-Host "[+] FOUND Pattern 2 at offset 0x$($i.ToString('X')): 0x$($dword.ToString('X'))" -ForegroundColor Green
            $found2++
        }
    }
    
    Write-Progress -Completed -Activity "Searching"
    
    Write-Host ""
    Write-Host "=== RESULTS ===" -ForegroundColor Cyan
    Write-Host "Pattern 1 (0x80006) found: $found1 times" -ForegroundColor $(if($found1 -gt 0){"Green"}else{"Red"})
    Write-Host "Pattern 2 (0xFCE01E99) found: $found2 times" -ForegroundColor $(if($found2 -gt 0){"Green"}else{"Red"})
    
    if ($found1 -eq 0 -and $found2 -eq 0) {
        Write-Host ""
        Write-Host "[*] No patterns found. Let's try hex search..." -ForegroundColor Yellow
        
        # Поиск в hex представлении
        $hexString = [BitConverter]::ToString($bytes).Replace("-", "")
        
        # Паттерны в hex (little-endian)
        $hex1 = "060800"  # 0x80006 в little-endian
        $hex2 = "991EE0FC"  # 0xFCE01E99 в little-endian
        
        $pos1 = $hexString.IndexOf($hex1)
        $pos2 = $hexString.IndexOf($hex2)
        
        if ($pos1 -ge 0) {
            Write-Host "[+] Found hex pattern 1 at position $pos1" -ForegroundColor Green
        }
        if ($pos2 -ge 0) {
            Write-Host "[+] Found hex pattern 2 at position $pos2" -ForegroundColor Green
        }
    }
    
} else {
    Write-Host "[-] File not found!" -ForegroundColor Red
}

Write-Host ""
Write-Host "Press Enter to exit..."
Read-Host