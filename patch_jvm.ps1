# Patch JVM.dll - готовый скрипт
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public class WinAPI {
    [DllImport("kernel32.dll")]
    public static extern IntPtr OpenProcess(uint dwDesiredAccess, bool bInheritHandle, uint dwProcessId);
    
    [DllImport("kernel32.dll")]
    public static extern bool ReadProcessMemory(IntPtr hProcess, IntPtr lpBaseAddress, byte[] lpBuffer, int dwSize, out int lpNumberOfBytesRead);
    
    [DllImport("kernel32.dll")]
    public static extern bool WriteProcessMemory(IntPtr hProcess, IntPtr lpBaseAddress, byte[] lpBuffer, int nSize, out int lpNumberOfBytesWritten);
    
    [DllImport("kernel32.dll")]
    public static extern bool VirtualProtectEx(IntPtr hProcess, IntPtr lpAddress, int dwSize, uint flNewProtect, out uint lpflOldProtect);
    
    [DllImport("kernel32.dll")]
    public static extern bool CloseHandle(IntPtr hObject);
    
    [DllImport("psapi.dll")]
    public static extern bool EnumProcessModules(IntPtr hProcess, IntPtr[] lphModule, int cb, out int lpcbNeeded);
    
    [DllImport("psapi.dll")]
    public static extern int GetModuleFileNameEx(IntPtr hProcess, IntPtr hModule, System.Text.StringBuilder lpBaseName, int nSize);
    
    public const uint PROCESS_ALL = 0x1F0FFF;
    public const uint PAGE_EXECUTE_READWRITE = 0x40;
}
"@

$PATTERN_1 = 524294      # 0x80006
$PATTERN_2 = 4242546329  # 0xFCE01E99

Write-Host "=== JVM.dll Patcher ===" -ForegroundColor Cyan
Write-Host "Patterns: 0x80006, 0xFCE01E99" -ForegroundColor White
Write-Host ""

# Пути к jvm.dll
$jvmPaths = @(
    "C:\Program Files\Java\jre1.8.0_481\bin\server\jvm.dll",
    "C:\Program Files\Java\jdk-26\bin\server\jvm.dll"
)

foreach ($jvmPath in $jvmPaths) {
    Write-Host "[*] Checking: $jvmPath" -ForegroundColor Yellow
    
    if (Test-Path $jvmPath) {
        Write-Host "[+] File found! Patching..." -ForegroundColor Green
        
        try {
            # Читаем файл
            $bytes = [System.IO.File]::ReadAllBytes($jvmPath)
            $patchCount = 0
            
            # Ищем паттерны
            for ($i = 0; $i -le $bytes.Length - 4; $i += 4) {
                $dwordValue = [BitConverter]::ToUInt32($bytes, $i)
                
                if ($dwordValue -eq $PATTERN_1 -or $dwordValue -eq $PATTERN_2) {
                    $oldValue = $dwordValue
                    $newValue = Get-Random -Min 0x10000000 -Max 0x7FFFFFFF
                    
                    # Заменяем значение
                    $newBytes = [BitConverter]::GetBytes($newValue)
                    [Array]::Copy($newBytes, 0, $bytes, $i, 4)
                    
                    Write-Host "[+] Patch 0x$($i.ToString('X')): 0x$($oldValue.ToString('X')) -> 0x$($newValue.ToString('X'))" -ForegroundColor Green
                    $patchCount++
                }
            }
            
            if ($patchCount -gt 0) {
                # Создаем бэкап
                $backupPath = "$jvmPath.backup"
                if (-not (Test-Path $backupPath)) {
                    Copy-Item $jvmPath $backupPath
                    Write-Host "[+] Backup created: $backupPath" -ForegroundColor Green
                }
                
                # Записываем изменения
                [System.IO.File]::WriteAllBytes($jvmPath, $bytes)
                Write-Host "[+] SUCCESS! Patched $patchCount patterns in file" -ForegroundColor Green
            } else {
                Write-Host "[-] No patterns found in this file" -ForegroundColor Yellow
            }
        }
        catch {
            Write-Host "[-] Error: $($_.Exception.Message)" -ForegroundColor Red
        }
        
        Write-Host ""
    } else {
        Write-Host "[-] File not found" -ForegroundColor Red
        Write-Host ""
    }
}

Write-Host "[*] Done! Press Enter to exit..." -ForegroundColor Yellow
Read-Host