cmake_minimum_required(VERSION 3.15)
project(BytecodeObfuscator)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

add_executable(BytecodeObfuscator main.cpp)

# Линкуем необходимые библиотеки Windows
target_link_libraries(BytecodeObfuscator psapi)

# Настройки для Release сборки
if(MSVC)
    set(CMAKE_CXX_FLAGS_RELEASE "${CMAKE_CXX_FLAGS_RELEASE} /O2 /MT")
    set(CMAKE_EXE_LINKER_FLAGS_RELEASE "${CMAKE_EXE_LINKER_FLAGS_RELEASE} /SUBSYSTEM:CONSOLE")
endif()
