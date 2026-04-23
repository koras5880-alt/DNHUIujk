#include <Windows.h>
#include <iostream>
#include <vector>
#include <string>
#include <TlHelp32.h>
#include <Psapi.h>
#include <random>

#pragma comment(lib, "psapi.lib")

// Паттерны для обфускации
constexpr DWORD PATTERN_1 = 524294;      // 0x80006
constexpr DWORD PATTERN_2 = 4242546329;  // 0xFCE01E99

// Генератор случайных DWORD (чтобы не крашило)
inline DWORD GenerateRandomDword() {
    static std::random_device rd;
    static std::mt19937 gen(rd());
    static std::uniform_int_distribution<DWORD> dis(0x10000000, 0xEFFFFFFF);
    return dis(gen);
}

// Поиск процесса по имени
DWORD FindProcessByName(const std::wstring& processName) {
    HANDLE hSnapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if (hSnapshot == INVALID_HANDLE_VALUE) return 0;

    PROCESSENTRY32W pe32;
    pe32.dwSize = sizeof(PROCESSENTRY32W);

    if (Process32FirstW(hSnapshot, &pe32)) {
        do {
            if (_wcsicmp(pe32.szExeFile, processName.c_str()) == 0) {
                CloseHandle(hSnapshot);
                return pe32.th32ProcessID;
            }
        } while (Process32NextW(hSnapshot, &pe32));
    }

    CloseHandle(hSnapshot);
    return 0;
}

// Получить базовый адрес модуля в процессе
DWORD_PTR GetModuleBaseAddress(DWORD pid, const std::wstring& moduleName) {
    HANDLE hProcess = OpenProcess(PROCESS_QUERY_INFORMATION | PROCESS_VM_READ, FALSE, pid);
    if (!hProcess) return 0;

    HMODULE hModules[1024];
    DWORD cbNeeded;

    if (EnumProcessModules(hProcess, hModules, sizeof(hModules), &cbNeeded)) {
        for (unsigned int i = 0; i < (cbNeeded / sizeof(HMODULE)); i++) {
            wchar_t szModName[MAX_PATH];
            if (GetModuleFileNameExW(hProcess, hModules[i], szModName, sizeof(szModName) / sizeof(wchar_t))) {
                std::wstring modName = szModName;
                if (modName.find(moduleName) != std::wstring::npos) {
                    CloseHandle(hProcess);
                    return (DWORD_PTR)hModules[i];
                }
            }
        }
    }

    CloseHandle(hProcess);
    return 0;
}

// Получить размер модуля
SIZE_T GetModuleSize(HANDLE hProcess, DWORD_PTR baseAddress) {
    IMAGE_DOS_HEADER dosHeader;
    SIZE_T bytesRead;

    if (!ReadProcessMemory(hProcess, (LPCVOID)baseAddress, &dosHeader, sizeof(dosHeader), &bytesRead))
        return 0;

    if (dosHeader.e_magic != IMAGE_DOS_SIGNATURE)
        return 0;

    IMAGE_NT_HEADERS ntHeaders;
    if (!ReadProcessMemory(hProcess, (LPCVOID)(baseAddress + dosHeader.e_lfanew), &ntHeaders, sizeof(ntHeaders), &bytesRead))
        return 0;

    return ntHeaders.OptionalHeader.SizeOfImage;
}

// Обфускация паттернов в памяти процесса
bool ObfuscateInMemory(DWORD pid, const std::wstring& moduleName) {
    std::wcout << L"[*] Открываем процесс PID: " << pid << std::endl;

    HANDLE hProcess = OpenProcess(PROCESS_VM_READ | PROCESS_VM_WRITE | PROCESS_VM_OPERATION | PROCESS_QUERY_INFORMATION, FALSE, pid);
    if (!hProcess) {
        std::wcerr << L"[-] Не удалось открыть процесс. Ошибка: " << GetLastError() << std::endl;
        return false;
    }

    DWORD_PTR baseAddress = GetModuleBaseAddress(pid, moduleName);
    if (!baseAddress) {
        std::wcerr << L"[-] Модуль " << moduleName << L" не найден в процессе." << std::endl;
        CloseHandle(hProcess);
        return false;
    }

    SIZE_T moduleSize = GetModuleSize(hProcess, baseAddress);
    if (!moduleSize) {
        std::wcerr << L"[-] Не удалось получить размер модуля." << std::endl;
        CloseHandle(hProcess);
        return false;
    }

    std::wcout << L"[+] Модуль найден: 0x" << std::hex << baseAddress << L" (размер: 0x" << moduleSize << L")" << std::dec << std::endl;

    // Читаем память модуля
    std::vector<BYTE> buffer(moduleSize);
    SIZE_T bytesRead;
    if (!ReadProcessMemory(hProcess, (LPCVOID)baseAddress, buffer.data(), moduleSize, &bytesRead)) {
        std::wcerr << L"[-] Не удалось прочитать память модуля." << std::endl;
        CloseHandle(hProcess);
        return false;
    }

    int patchCount = 0;

    // Ищем и патчим паттерны
    for (size_t i = 0; i <= buffer.size() - sizeof(DWORD); i++) {
        DWORD* pValue = reinterpret_cast<DWORD*>(&buffer[i]);

        if (*pValue == PATTERN_1 || *pValue == PATTERN_2) {
            DWORD oldValue = *pValue;
            DWORD newValue = GenerateRandomDword();

            // Меняем права доступа
            DWORD oldProtect;
            if (!VirtualProtectEx(hProcess, (LPVOID)(baseAddress + i), sizeof(DWORD), PAGE_EXECUTE_READWRITE, &oldProtect)) {
                continue;
            }

            // Пишем новое значение
            SIZE_T written;
            if (WriteProcessMemory(hProcess, (LPVOID)(baseAddress + i), &newValue, sizeof(DWORD), &written)) {
                std::wcout << L"[+] Патч по адресу 0x" << std::hex << (baseAddress + i) 
                          << L": 0x" << oldValue << L" -> 0x" << newValue << std::dec << std::endl;
                patchCount++;
            }

            // Восстанавливаем права
            VirtualProtectEx(hProcess, (LPVOID)(baseAddress + i), sizeof(DWORD), oldProtect, &oldProtect);
        }
    }

    CloseHandle(hProcess);

    if (patchCount > 0) {
        std::wcout << L"[+] Обфусцировано паттернов в памяти: " << patchCount << std::endl;
        return true;
    } else {
        std::wcout << L"[-] Паттерны не найдены в памяти." << std::endl;
        return false;
    }
}

// Обфускация паттернов в файле
bool ObfuscateInFile(const std::wstring& filePath) {
    std::wcout << L"[*] Открываем файл: " << filePath << std::endl;

    HANDLE hFile = CreateFileW(filePath.c_str(), GENERIC_READ | GENERIC_WRITE, 0, NULL, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, NULL);
    if (hFile == INVALID_HANDLE_VALUE) {
        std::wcerr << L"[-] Не удалось открыть файл. Ошибка: " << GetLastError() << std::endl;
        return false;
    }

    DWORD fileSize = GetFileSize(hFile, NULL);
    if (fileSize == INVALID_FILE_SIZE) {
        std::wcerr << L"[-] Не удалось получить размер файла." << std::endl;
        CloseHandle(hFile);
        return false;
    }

    std::vector<BYTE> buffer(fileSize);
    DWORD bytesRead;
    if (!ReadFile(hFile, buffer.data(), fileSize, &bytesRead, NULL)) {
        std::wcerr << L"[-] Не удалось прочитать файл." << std::endl;
        CloseHandle(hFile);
        return false;
    }

    int patchCount = 0;

    // Ищем и патчим паттерны
    for (size_t i = 0; i <= buffer.size() - sizeof(DWORD); i++) {
        DWORD* pValue = reinterpret_cast<DWORD*>(&buffer[i]);

        if (*pValue == PATTERN_1 || *pValue == PATTERN_2) {
            DWORD oldValue = *pValue;
            *pValue = GenerateRandomDword();
            std::wcout << L"[+] Патч по смещению 0x" << std::hex << i 
                      << L": 0x" << oldValue << L" -> 0x" << *pValue << std::dec << std::endl;
            patchCount++;
        }
    }

    if (patchCount > 0) {
        // Записываем обратно
        SetFilePointer(hFile, 0, NULL, FILE_BEGIN);
        DWORD bytesWritten;
        if (WriteFile(hFile, buffer.data(), fileSize, &bytesWritten, NULL)) {
            std::wcout << L"[+] Обфусцировано паттернов в файле: " << patchCount << std::endl;
            CloseHandle(hFile);
            return true;
        } else {
            std::wcerr << L"[-] Не удалось записать изменения в файл." << std::endl;
        }
    } else {
        std::wcout << L"[-] Паттерны не найдены в файле." << std::endl;
    }

    CloseHandle(hFile);
    return false;
}

int main() {
    SetConsoleOutputCP(CP_UTF8);
    std::wcout << L"=== Bytecode Obfuscator ===" << std::endl;
    std::wcout << L"Паттерны для обфускации:" << std::endl;
    std::wcout << L"  - 0x" << std::hex << PATTERN_1 << std::dec << L" (" << PATTERN_1 << L")" << std::endl;
    std::wcout << L"  - 0x" << std::hex << PATTERN_2 << std::dec << L" (" << PATTERN_2 << L")" << std::endl;
    std::wcout << std::endl;

    std::wcout << L"Выберите режим:" << std::endl;
    std::wcout << L"1. Обфусцировать файл (jvm.dll)" << std::endl;
    std::wcout << L"2. Обфусцировать память процесса (javaw.exe)" << std::endl;
    std::wcout << L"3. Оба варианта" << std::endl;
    std::wcout << L"Ваш выбор: ";

    int choice;
    std::wcin >> choice;

    if (choice == 1 || choice == 3) {
        std::wcout << L"\nВведите путь к jvm.dll: ";
        std::wstring filePath;
        std::wcin.ignore();
        std::getline(std::wcin, filePath);

        // Убираем кавычки если есть
        if (!filePath.empty() && filePath.front() == L'"' && filePath.back() == L'"') {
            filePath = filePath.substr(1, filePath.length() - 2);
        }

        ObfuscateInFile(filePath);
    }

    if (choice == 2 || choice == 3) {
        std::wcout << L"\n[*] Ищем процесс javaw.exe..." << std::endl;
        DWORD pid = FindProcessByName(L"javaw.exe");

        if (pid == 0) {
            std::wcerr << L"[-] Процесс javaw.exe не найден. Запустите Java приложение." << std::endl;
        } else {
            std::wcout << L"[+] Процесс найден, PID: " << pid << std::endl;
            ObfuscateInMemory(pid, L"jvm.dll");
        }
    }

    std::wcout << L"\n[*] Готово. Нажмите Enter для выхода..." << std::endl;
    std::wcin.ignore();
    std::wcin.get();

    return 0;
}
