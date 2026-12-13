# Windows CMake configuration for Flutter desktop app
# This is used when building the Flutter Windows app

cmake_minimum_required(VERSION 3.14)
project(remote_control_windows LANGUAGES C CXX)

# Flutter desktop configuration
set(FLUTTER_DESKTOP_PROJECT_NAME "remote_control")
set(FLUTTER_DESKTOP_PRODUCT_NAME "Remote Control")
set(FLUTTER_DESKTOP_VERSION "1.0.0")
set(FLUTTER_DESKTOP_COPYRIGHT "Copyright © 2024")

# Enable C++17
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Windows version
set(WINDOWS_VERSION 0x0A00)  # Windows 10
add_compile_definitions(_WIN32_WINNT=${WINDOWS_VERSION} NTDDI_VERSION=0x0A000000)

# Include Flutter's CMake
include(flutter/generated_plugins.cmake)

# Additional Windows libraries for input simulation
target_link_libraries(${FLUTTER_DESKTOP_PROJECT_NAME} PRIVATE
    user32.lib
    kernel32.lib
    shell32.lib
    ole32.lib
    oleaut32.lib
    uuid.lib
    advapi32.lib
)

# Set executable properties
set_target_properties(${FLUTTER_DESKTOP_PROJECT_NAME} PROPERTIES
    VS_DEBUGGER_WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}/../"
    WIN32_EXECUTABLE TRUE
)

# Installation
install(TARGETS ${FLUTTER_DESKTOP_PROJECT_NAME}
    RUNTIME DESTINATION "."
    BUNDLE DESTINATION "."
)