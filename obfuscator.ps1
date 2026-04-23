# BytecodeObfuscator PowerShell версия
# Обфусцирует паттерны 0x80006 и 0xFCE01E99 в jvm.dll

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Diagnostics;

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
    
    public const uint PROCESS_QUERY_INFORMATION = 0x0400;
    public const uint PROCESS_VM_READ = 0x0010;
    public const uint PROCESS_VM_WRITE = 0x0020;
    public const uint PROCESS_VM_OPERATION = 0x0008;
    public const uint PAGE_EXECUTE_READWRITE = 0x40;
}
"@

# Паттерны для обфускации
$PATTERN_1 = 524294      # 0x80006
$PATTERN_2 = 4242546329  # 0xFCE01E99

function Generate-RandomDword {
    return Get-Random -Minimum 0x10000000 -Maximum 0xEFFFFFFF
}

function Find-ProcessByName {
    param([string]$ProcessName)
    
    $processes = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue
    if ($processes) {
        return $processes[0].Id
    }
    return 0
}

function Get-ModuleInfo {
    param([int]$ProcessId, [string]$ModuleName)
    
    $hProcess = [WinAPI]::OpenProcess(
        [WinAPI]::PROCESS_QUERY_INFORMATION -bor [WinAPI]::PROCESS_VM_READ,
        $false, $ProcessId
    )
    
    if ($hProcess -eq [IntPtr]::Zero) {
        return $null, $null
    }
    
    try {
        $modules = New-Object IntPtr[] 1024
        $cbNeeded = 0
        
        if ([WinAPI]::EnumProcessModules($hProcess, $modules, $modules.Length * [IntPtr]::Size, [ref]$cbNeeded)) {
            $moduleCount = $cbNeeded / [IntPtr]::Size
            
            for ($i = 0; $i -lt $moduleCount; $i++) {
                $sb = New-Object System.Text.StringBuilder 260
                if ([WinAPI]::GetModuleFileNameEx($hProcess, $modules[$i], $sb, $sb.Capacity)) {
                    if ($sb.ToString().ToLower().Contains($ModuleName.ToLower())) {
                        # Получаем размер модуля (упрощенно - используем фиксированный размер)
                        return $modules[$i].ToInt64(), 0x2000000  # ~32MB максимум
                    }
                }
            }
        }
    }
    finally {
        [WinAPI]::CloseHandle($hProcess)
    }
    
    return $null, $null
}

function Obfuscate-Memory {
    param([int]$ProcessId)
    
    Write-Host "[*] Открываем процесс PID: $ProcessId" -ForegroundColor Yellow
    
    $baseAddr, $moduleSize = Get-ModuleInfo $ProcessId "jvm.dll"
    if (-not $baseAddr) {
        Write-Host "[-] jvm.dll не найден в процессе." -ForegroundColor Red
        return $false
    }
    
    Write-Host "[+] jvm.dll найден: 0x$($baseAddr.ToString('X')) (размер: 0x$($moduleSize.ToString('X')))" -ForegroundColor Green
    
    $hProcess = [WinAPI]::OpenProcess(
        [WinAPI]::PROCESS_VM_READ -bor [WinAPI]::PROCESS_VM_WRITE -bor [WinAPI]::PROCESS_VM_OPERATION -bor [WinAPI]::PROCESS_QUERY_INFORMATION,
        $false, $ProcessId
    )
    
    if ($hProcess -eq [IntPtr]::Zero) {
        Write-Host "[-] Не удалось открыть процесс для записи." -ForegroundColor Red
        return $false
    }
    
    try {
        # Читаем память блоками по 64KB
        $blockSize = 65536
        $patchCount = 0
        
        for ($offset = 0; $offset -lt $moduleSize; $offset += $blockSize) {
            $currentSize = [Math]::Min($blockSize, $moduleSize - $offset)
            $buffer = New-Object byte[] $currentSize
            $bytesRead = 0
            
            $readAddr = [IntPtr]::new($baseAddr + $offset)
            if ([WinAPI]::ReadProcessMemory($hProcess, $readAddr, $buffer, $currentSize, [ref]$bytesRead)) {
                
                # Ищем паттерны в блоке
                for ($i = 0; $i -le $buffer.Length - 4; $i += 4) {
                    $dwordValue = [BitConverter]::ToUInt32($buffer, $i)
                    
                    if ($dwordValue -eq $PATTERN_1 -or $dwordValue -eq $PATTERN_2) {
                        $oldValue = $dwordValue
                        $newValue = Generate-RandomDword
                        
                        # Меняем права доступа
                        $oldProtect = 0
                        $patchAddr = [IntPtr]::new($baseAddr + $offset + $i)
                        
                        if ([WinAPI]::VirtualProtectEx($hProcess, $patchAddr, 4, [WinAPI]::PAGE_EXECUTE_READWRITE, [ref]$oldProtect)) {
                            # Записываем новое значение
                            $newBytes = [BitConverter]::GetBytes($newValue)
                            $bytesWritten = 0
                            
                            if ([WinAPI]::WriteProcessMemory($hProcess, $patchAddr, $newBytes, 4, [ref]$bytesWritten)) {
                                Write-Host "[+] Патч 0x$($patchAddr.ToString('X')): 0x$($oldValue.ToString('X')) -> 0x$($newValue.ToString('X'))" -ForegroundColor Green
                                $patchCount++
                            }
                            
                            # Восстанавливаем права
                            [WinAPI]::VirtualProtectEx($hProcess, $patchAddr, 4, $oldProtect, [ref]$oldProtect)
                        }
                    }
                }
            }
        }
        
        if ($patchCount -gt 0) {
            Write-Host "[+] Обфусцировано паттернов в памяти: $patchCount" -ForegroundColor Green
            return $true
        } else {
            Write-Host "[-] Паттерны не найдены в памяти." -ForegroundColor Red
            return $false
        }
    }
    finally {
        [WinAPI]::CloseHandle($hProcess)
    }
}

function Obfuscate-File {
    param([string]$FilePath)
    
    Write-Host "[*] Открываем файл: $FilePath" -ForegroundColor Yellow
    
    if (-not (Test-Path $FilePath)) {
        Write-Host "[-] Файл не найден." -ForegroundColor Red
        return $false
    }
    
    try {
        # Читаем файл
        $bytes = [System.IO.File]::ReadAllBytes($FilePath)
        $patchCount = 0
        
        # Ищем паттерны
        for ($i = 0; $i -le $bytes.Length - 4; $i += 4) {
            $dwordValue = [BitConverter]::ToUInt32($bytes, $i)
            
            if ($dwordValue -eq $PATTERN_1 -or $dwordValue -eq $PATTERN_2) {
                $oldValue = $dwordValue
                $newValue = Generate-RandomDword
                
                # Заменяем значение
                $newBytes = [BitConverter]::GetBytes($newValue)
                [Array]::Copy($newBytes, 0, $bytes, $i, 4)
                
                Write-Host "[+] Патч 0x$($i.ToString('X')): 0x$($oldValue.ToString('X')) -> 0x$($newValue.ToString('X'))" -ForegroundColor Green
                $patchCount++
            }
        }
        
        if ($patchCount -gt 0) {
            # Создаем бэкап
            $backupPath = "$FilePath.backup"
            if (-not (Test-Path $backupPath)) {
                Copy-Item $FilePath $backupPath
                Write-Host "[+] Создан бэкап: $backupPath" -ForegroundColor Green
            }
            
            # Записываем изменения
            [System.IO.File]::WriteAllBytes($FilePath, $bytes)
            Write-Host "[+] Обфусцировано паттернов в файле: $patchCount" -ForegroundColor Green
            return $true
        } else {
            Write-Host "[-] Паттерны не найдены в файле." -ForegroundColor Red
            return $false
        }
    }
    catch {
        Write-Host "[-] Ошибка при работе с файлом: $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# Главная функция
function Main {
    Write-Host "=== Bytecode Obfuscator (PowerShell) ===" -ForegroundColor Cyan
    Write-Host "Паттерны для обфускации:" -ForegroundColor White
    Write-Host "  - 0x$($PATTERN_1.ToString('X')) ($PATTERN_1)" -ForegroundColor White
    Write-Host "  - 0x$($PATTERN_2.ToString('X')) ($PATTERN_2)" -ForegroundColor White
    Write-Host ""
    
    Write-Host "Выберите режим:" -ForegroundColor White
    Write-Host "1. Обфусцировать файл (jvm.dll)" -ForegroundColor White
    Write-Host "2. Обфусцировать память процесса (javaw.exe)" -ForegroundColor White
    Write-Host "3. Оба варианта" -ForegroundColor White
    
    $choice = Read-Host "Ваш выбор"
    
    if ($choice -eq "1" -or $choice -eq "3") {
        $filePath = Read-Host "`nВведите путь к jvm.dll"
        $filePath = $filePath.Trim('"')
        
        if ($filePath) {
            Obfuscate-File $filePath
        }
    }
    
    if ($choice -eq "2" -or $choice -eq "3") {
        Write-Host "`n[*] Ищем процесс javaw..." -ForegroundColor Yellow
        $pid = Find-ProcessByName "javaw"
        
        if ($pid -eq 0) {
            Write-Host "[-] Процесс javaw.exe не найден. Запустите Java приложение." -ForegroundColor Red
        } else {
            Write-Host "[+] Процесс найден, PID: $pid" -ForegroundColor Green
            Obfuscate-Memory $pid
        }
    }
    
    Write-Host "`n[*] Готово. Нажмите Enter для выхода..." -ForegroundColor Yellow
    Read-Host
}

# Проверяем права администратора
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")

if (-not $isAdmin) {
    Write-Host "[!] Для работы с памятью процесса нужны права администратора." -ForegroundColor Red
    Write-Host "[!] Перезапустите PowerShell от имени администратора для полного функционала." -ForegroundColor Red
    Write-Host ""
}

# Запускаем главную функцию
Main