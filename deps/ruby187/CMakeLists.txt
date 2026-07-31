cmake_minimum_required(VERSION 3.15)
project(ruby193 C)

# ============================================================
# Ruby 交叉编译配置
# ============================================================

set(OHOS_NDK "$ENV{OHOS_NDK}")
set(MSYS2ROOT "C:/D/MSYS2")

# 架构配置（默认 arm64-v8a）
if(NOT DEFINED OHOS_ARCH)
    set(OHOS_ARCH "arm64-v8a")
endif()

# 构建脚本路径
set(RUBY_BUILD_SCRIPT "${CMAKE_CURRENT_SOURCE_DIR}/cmake_build_ruby_ohos.sh")
set(RUBY_INSTALL_DIR "${CMAKE_CURRENT_SOURCE_DIR}/build/${OHOS_ARCH}/install_ohos")
set(RUBY_SHARED_LIB "${RUBY_INSTALL_DIR}/lib/libruby.so")

if(EXISTS "${RUBY_SHARED_LIB}")
    message(STATUS "✅ Ruby already built: ${RUBY_SHARED_LIB}")
    message(STATUS "   Skip building, use existing library")
else()
    # 创建构建目标
    add_custom_target(ruby_build ALL
        COMMAND ${CMAKE_COMMAND} -E echo "========================================"
        COMMAND ${CMAKE_COMMAND} -E echo "Building Ruby for ${OHOS_ARCH}..."
        COMMAND ${CMAKE_COMMAND} -E echo "  OHOS_NDK: ${OHOS_NDK}"
        COMMAND ${CMAKE_COMMAND} -E echo "  Build dir: ${CMAKE_CURRENT_BINARY_DIR}"
        COMMAND ${CMAKE_COMMAND} -E echo "========================================"

        # 执行构建脚本
        COMMAND ${MSYS2ROOT}/usr/bin/bash.exe -c "export PATH=/usr/bin:/bin:\$PATH && export OHOS_ARCH=${OHOS_ARCH} && export OHOS_NDK=${OHOS_NDK} && cd ${CMAKE_CURRENT_SOURCE_DIR} && ./cmake_build_ruby_ohos.sh"

        COMMAND ${CMAKE_COMMAND} -E echo "========================================"
        COMMAND ${CMAKE_COMMAND} -E echo "✅ Ruby build completed!"
        COMMAND ${CMAKE_COMMAND} -E echo "  Install: ${RUBY_INSTALL_DIR}"
        COMMAND ${CMAKE_COMMAND} -E echo "========================================"
        WORKING_DIRECTORY ${CMAKE_CURRENT_SOURCE_DIR}
        COMMENT "Building Ruby for OpenHarmony"
        VERBATIM
    )
endif()

# 导入静态库
add_library(ruby STATIC IMPORTED)
set_target_properties(ruby PROPERTIES
    IMPORTED_LOCATION "${RUBY_INSTALL_DIR}/lib/libruby.so"
    INTERFACE_INCLUDE_DIRECTORIES "${RUBY_INSTALL_DIR}/include/ruby-1.9.3"
)
add_dependencies(ruby ruby_build)
