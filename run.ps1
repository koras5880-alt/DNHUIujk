# BytecodeObfuscator - простая версия
param([string]$Mode = "")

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

$PATTERN_1 = 524294
$PATTERN_2 = 4242546329

function PatchFile($filePath) {
    Write-Host "[*] Patching file: $filePath"
    
    if (!(Test-Path $filePath)) {
        Write-Host "[-] File not found"
        return
    }
    
    $bytes = [System.IO.File]::ReadAllBytes($filePath)
    $count = 0
    
    for ($i = 0; $i -le $bytes.Length - 4; $i += 4) {
        $val = [BitConverter]::ToUInt32($bytes, $i)
        
        if ($val -eq $PATTERN_1 -or $val -eq $PATTERN_2) {
            $newVal = Get-Random -Min 0x10000000 -Max 0x7FFFFFFF
            $newBytes = [BitConverter]::GetBytes($newVal)
            [Array]::Copy($newBytes, 0, $bytes, $i, 4)
            Write-Host "[+] Patch 0x$($i.ToString('X')): 0x$($val.ToString('X')) -> 0x$($newVal.ToString('X'))"
            $count++
        }
    }
    
    if ($count -gt 0) {
        Copy-Item $filePath "$filePath.backup" -ErrorAction SilentlyContinue
        [System.IO.File]::WriteAllBytes($filePath, $bytes)
        Write-Host "[+] Patched $count patterns in file"
    } else {
        Write-Host "[-] No patterns found in file"
    }
}

function PatchMemory($processName) {
    Write-Host "[*] Looking for process: $processName"
    
    $proc = Get-Process -Name $processName -ErrorAction SilentlyContinue
    if (!$proc) {
        Write-Host "[-] Process not found"
        return
    }
    
    $processId = $proc[0].Id
    Write-Host "[+] Found PID: $processId"
    
    $hProc = [WinAPI]::OpenProcess([WinAPI]::PROCESS_ALL, $false, $processId)
    if ($hProc -eq [IntPtr]::Zero) {
        Write-Host "[-] Cannot open process"
        return
    }
    
    try {
        $modules = New-Object IntPtr[] 1024
        $needed = 0
        
        if ([WinAPI]::EnumProcessModules($hProc, $modules, $modules.Length * [IntPtr]::Size, [ref]$needed)) {
            $count = $needed / [IntPtr]::Size
            
            for ($i = 0; $i -lt $count; $i++) {
                $sb = New-Object System.Text.StringBuilder 260
                if ([WinAPI]::GetModuleFileNameEx($hProc, $modules[$i], $sb, $sb.Capacity)) {
                    if ($sb.ToString().ToLower().Contains("jvm.dll")) {
                        Write-Host "[+] Found jvm.dll at 0x$($modules[$i].ToString('X'))"
                        
                        # Patch memory (simplified - patch first 16MB)
                        $baseAddr = $modules[$i].ToInt64()
                        $size = 0x1000000  # 16MB
                        $patchCount = 0
                        
                        for ($offset = 0; $offset -lt $size; $offset += 0x10000) {
                            $buffer = New-Object byte[] 0x10000
                            $bytesRead = 0
                            $addr = [IntPtr]::new($baseAddr + $offset)
                            
                            if ([WinAPI]::ReadProcessMemory($hProc, $addr, $buffer, $buffer.Length, [ref]$bytesRead)) {
                                for ($j = 0; $j -le $buffer.Length - 4; $j += 4) {
                                    $val = [BitConverter]::ToUInt32($buffer, $j)
                                    
                                    if ($val -eq $PATTERN_1 -or $val -eq $PATTERN_2) {
                                        $newVal = Get-Random -Min 0x10000000 -Max 0x7FFFFFFF
                                        $newBytes = [BitConverter]::GetBytes($newVal)
                                        $patchAddr = [IntPtr]::new($baseAddr + $offset + $j)
                                        
                                        $oldProtect = 0
                                        if ([WinAPI]::VirtualProtectEx($hProc, $patchAddr, 4, [WinAPI]::PAGE_EXECUTE_READWRITE, [ref]$oldProtect)) {
                                            $written = 0
                                            if ([WinAPI]::WriteProcessMemory($hProc, $patchAddr, $newBytes, 4, [ref]$written)) {
                                                Write-Host "[+] Memory patch 0x$($patchAddr.ToString('X')): 0x$($val.ToString('X')) -> 0x$($newVal.ToString('X'))"
                                                $patchCount++
                                            }
                                            [WinAPI]::VirtualProtectEx($hProc, $patchAddr, 4, $oldProtect, [ref]$oldProtect)
                                        }
                                    }
                                }
                            }
                        }
                        
                        if ($patchCount -gt 0) {
                            Write-Host "[+] Patched $patchCount patterns in memory"
                        } else {
                            Write-Host "[-] No patterns found in memory"
                        }
                        break
                    }
                }
            }
        }
    }
    finally {
        [WinAPI]::CloseHandle($hProc)
    }
}

Write-Host "=== Bytecode Obfuscator ==="
Write-Host "Patterns: 0x80006, 0xFCE01E99"
Write-Host ""

if ($Mode -eq "") {
    Write-Host "1. Patch file (jvm.dll)"
    Write-Host "2. Patch memory (javaw.exe)"
    Write-Host "3. Both"
    $Mode = Read-Host "Choice"
}

if ($Mode -eq "1" -or $Mode -eq "3") {
    $file = Read-Host "Enter path to jvm.dll"
    $file = $file.Trim('"')
    if ($file) { PatchFile $file }
}

if ($Mode -eq "2" -or $Mode -eq "3") {
    PatchMemory "javaw"
}

Write-Host ""
Write-Host "Done. Press Enter to exit..."
Read-Host