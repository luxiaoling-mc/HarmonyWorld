cmake_minimum_required(VERSION 3.14)
project(mruby)
# 使用rake进行构建(官方指定)

# ============================================================
# 鸿蒙工具链配置
# ============================================================

# 设置鸿蒙 NDK 路径 (用户需设置)
if(NOT DEFINED OHOS_NDK)
    set(OHOS_NDK $ENV{OHOS_NDK} CACHE PATH "Path to OpenHarmony NDK")
    if(NOT OHOS_NDK)
        message(FATAL_ERROR "Please set OHOS_NDK environment variable or CMake cache variable")
    endif()
endif()

# 设置目标架构 (默认 arm64)
if(NOT DEFINED OHOS_ARCH)
    set(OHOS_ARCH "arm64-v8a" CACHE STRING "Target architecture")
endif()

# 根据架构确定三元组
if(OHOS_ARCH STREQUAL "arm64-v8a")
    set(OHOS_TRIPLE "aarch64-linux-ohos")
elseif(OHOS_ARCH STREQUAL "armeabi-v7a")
    set(OHOS_TRIPLE "armv7a-linux-ohos")
elseif(OHOS_ARCH STREQUAL "x86_64")
    set(OHOS_TRIPLE "x86_64-linux-ohos")
else()
    message(FATAL_ERROR "Unsupported architecture: ${OHOS_ARCH}")
endif()

message(STATUS "OHOS_NDK: ${OHOS_NDK}")
message(STATUS "OHOS_TRIPLE: ${OHOS_TRIPLE}")
message(STATUS "OHOS_ARCH: ${OHOS_ARCH}")

# ============================================================
# 检查 Rake
# ============================================================

find_program(RAKE_EXECUTABLE rake)
if(NOT RAKE_EXECUTABLE)
    message(FATAL_ERROR "rake not found! Please install: gem install rake")
endif()
message(STATUS "Rake found: ${RAKE_EXECUTABLE}")

# ============================================================
# 配置 mruby 源码
# ============================================================

set(MRUBY_SOURCE_DIR ${CMAKE_CURRENT_SOURCE_DIR})
set(MRUBY_BUILD_DIR ${CMAKE_CURRENT_SOURCE_DIR}/build)

# ============================================================
# 执行 Rake 构建
# ============================================================

set(MRUBY_STATIC_LIB ${MRUBY_BUILD_DIR}/lib/libmruby.a)

if(EXISTS "${MRUBY_STATIC_LIB}")
    message(STATUS "✅ mruby already built: ${MRUBY_STATIC_LIB}")
    message(STATUS "   Skip building, use existing library")
else()
    # 添加自定义目标，在构建时编译 mruby
    add_custom_command(
        OUTPUT ${MRUBY_STATIC_LIB}

        # 开始构建
        COMMAND ${CMAKE_COMMAND} -E echo "========================================"
        COMMAND ${CMAKE_COMMAND} -E echo "Building mruby for ${OHOS_TRIPLE}..."
        COMMAND ${CMAKE_COMMAND} -E echo "  NDK: ${OHOS_NDK}"
        COMMAND ${CMAKE_COMMAND} -E echo "  Build dir: ${MRUBY_BUILD_DIR}"
        COMMAND ${CMAKE_COMMAND} -E echo "========================================"

        # 创建构建目录
        COMMAND ${CMAKE_COMMAND} -E make_directory ${MRUBY_BUILD_DIR}

        # 执行 Rake 构建（注意：失败时会自动终止）
        COMMAND ${RAKE_EXECUTABLE} all
            --trace
            --directory=${MRUBY_SOURCE_DIR}
            MRUBY_BUILD_DIR=${MRUBY_BUILD_DIR}
            MRUBY_CONFIG=cross-ohos
        COMMAND ${CMAKE_COMMAND} -E echo "========================================"
        COMMAND ${CMAKE_COMMAND} -E echo "✅ mruby build completed successfully!"
        COMMAND ${CMAKE_COMMAND} -E echo "  Output: ${MRUBY_STATIC_LIB}"
        COMMAND ${CMAKE_COMMAND} -E echo "========================================"

        DEPENDS ${BUILD_CONFIG_FILE}
        WORKING_DIRECTORY ${MRUBY_SOURCE_DIR}
        COMMENT "Building mruby for OpenHarmony"
        VERBATIM
    )
endif()

# 创建自定义目标
add_custom_target(mruby_build ALL
    DEPENDS ${MRUBY_STATIC_LIB}
)
