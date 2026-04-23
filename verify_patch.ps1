# Проверяем патченую копию
$patchedPath = "C:\Users\aigul\Desktop\cmd\BytecodeObfuscator\jvm_patched.dll"

$PATTERN_1 = 524294      # 0x80006
$PATTERN_2 = 4242546329  # 0xFCE01E99

Write-Host "=== Verify Patched JVM.dll ===" -ForegroundColor Cyan
Write-Host "Checking: $patchedPath" -ForegroundColor Yellow
Write-Host ""

if (!(Test-Path $patchedPath)) {
    Write-Host "[-] Patched file not found!" -ForegroundColor Red
    Read-Host "Press Enter to exit"
    exit
}

$bytes = [System.IO.File]::ReadAllBytes($patchedPath)
Write-Host "[+] Loaded $($bytes.Length) bytes" -ForegroundColor Green

$found1 = 0
$found2 = 0

Write-Host "[*] Searching for original patterns..." -ForegroundColor Yellow

for ($i = 0; $i -le $bytes.Length - 4; $i++) {
    $dword = [BitConverter]::ToUInt32($bytes, $i)
    
    if ($dword -eq $PATTERN_1) {
        Write-Host "[!] FOUND Pattern 1 at offset 0x$($i.ToString('X')): 0x$($dword.ToString('X'))" -ForegroundColor Red
        $found1++
    }
    
    if ($dword -eq $PATTERN_2) {
        Write-Host "[!] FOUND Pattern 2 at offset 0x$($i.ToString('X')): 0x$($dword.ToString('X'))" -ForegroundColor Red
        $found2++
    }
}

Write-Host ""
Write-Host "=== RESULTS ===" -ForegroundColor Cyan
if ($found1 -eq 0 -and $found2 -eq 0) {
    Write-Host "[+] SUCCESS! No original patterns found in patched file!" -ForegroundColor Green
    Write-Host "[+] The patched jvm.dll should bypass InjGen detection!" -ForegroundColor Green
} else {
    Write-Host "[-] FAILED! Original patterns still found:" -ForegroundColor Red
    Write-Host "    Pattern 1 (0x80006): $found1 times" -ForegroundColor Red
    Write-Host "    Pattern 2 (0xFCE01E99): $found2 times" -ForegroundColor Red
}

Write-Host ""
Write-Host "Press Enter to exit..."
Read-Host