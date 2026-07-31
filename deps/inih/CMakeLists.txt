# CMakeLists.txt for Android build

cmake_minimum_required(VERSION 3.14)
project(inih C)
add_library(inih ini.c)
target_include_directories(inih PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})