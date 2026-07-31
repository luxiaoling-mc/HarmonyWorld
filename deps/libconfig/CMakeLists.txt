# CMakeLists.txt for Android build

cmake_minimum_required(VERSION 3.14)
project(libconfig C)
add_library(libconfig
    ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib/grammar.c
    ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib/libconfig.c
    ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib/scanctx.c
    ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib/scanner.c
    ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib/strbuf.c
    ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib/strvec.c
    ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib/util.c
    ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib/wincompat.c
    )
target_include_directories(libconfig PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/libconfig/lib)