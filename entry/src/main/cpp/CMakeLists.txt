 # Copyright (c) 2023 Huawei Device Co., Ltd.
 # Licensed under the Apache License, Version 2.0 (the "License");
 # you may not use this file except in compliance with the License.
 # You may obtain a copy of the License at
 #
 #     http://www.apache.org/licenses/LICENSE-2.0
 #
 # Unless required by applicable law or agreed to in writing, software
 # distributed under the License is distributed on an "AS IS" BASIS,
 # WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 # See the License for the specific language governing permissions and
 # limitations under the License.

cmake_minimum_required(VERSION 3.16)
project(entry)

set(CMAKE_DEBUG_POSTFIX "")

#
# usr thirdpart
#

set(env ${CMAKE_CURRENT_SOURCE_DIR})
set(THIRD_PARTY_LIB_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/usr)

set(ZLIB_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/zlib/${OHOS_ARCH}/include")
set(ZLIB_LIBRARY_DIR "${THIRD_PARTY_LIB_PATH}/zlib/${OHOS_ARCH}/lib/libz.so.1")
set(BROTLI_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/brotli/${OHOS_ARCH}/include")
set(BROTLI_LIBRARY_DIR "${THIRD_PARTY_LIB_PATH}/brotli/${OHOS_ARCH}/lib/libbrotlidec.a")
set(BZIP2_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/bzip2/${OHOS_ARCH}/include")
set(BZIP2_LIBRARIES "${THIRD_PARTY_LIB_PATH}/bzip2/${OHOS_ARCH}/lib/libbz2.a")
set(FREETYPE_INCLUDE_DIRS "${THIRD_PARTY_LIB_PATH}/freetype2/${OHOS_ARCH}/include/freetype2")
set(FREETYPE_LIBRARY "${THIRD_PARTY_LIB_PATH}/freetype2/${OHOS_ARCH}/lib/libfreetype.a")
set(JPEG_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/jpeg/${OHOS_ARCH}/include")
set(JPEG_LIBRARY "${THIRD_PARTY_LIB_PATH}/jpeg/${OHOS_ARCH}/lib/libjpeg.a")
set(PNG_PNG_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/libpng/${OHOS_ARCH}/include/libpng16")
set(PNG_LIBRARY "${THIRD_PARTY_LIB_PATH}/libpng/${OHOS_ARCH}/lib/libpng16.so.16")
set(LUA_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/lua/${OHOS_ARCH}/include")
set(LUA_LIBRARY "${THIRD_PARTY_LIB_PATH}/lua/${OHOS_ARCH}/lib/liblua.a")
set(FFMPEG_INCLUDE_DIRS "${THIRD_PARTY_LIB_PATH}/ffmpeg/${OHOS_ARCH}/include")
set(FFMPEG_LIBRARIES
    "${THIRD_PARTY_LIB_PATH}/ffmpeg/${OHOS_ARCH}/lib/libavcodec.a"
    "${THIRD_PARTY_LIB_PATH}/ffmpeg/${OHOS_ARCH}/lib/libavdevice.a"
    "${THIRD_PARTY_LIB_PATH}/ffmpeg/${OHOS_ARCH}/lib/libavfilter.a"
    "${THIRD_PARTY_LIB_PATH}/ffmpeg/${OHOS_ARCH}/lib/libavformat.a"
    "${THIRD_PARTY_LIB_PATH}/ffmpeg/${OHOS_ARCH}/lib/libavutil.a"
    "${THIRD_PARTY_LIB_PATH}/ffmpeg/${OHOS_ARCH}/lib/libswscale.a"
    "${THIRD_PARTY_LIB_PATH}/ffmpeg/${OHOS_ARCH}/lib/libswresample.a")
set(SndFile_DIR "${THIRD_PARTY_LIB_PATH}/libsndfile/${OHOS_ARCH}/lib/cmake/SndFile")
set(libjpeg-turbo_DIR "${THIRD_PARTY_LIB_PATH}/libjpeg-turbo/${OHOS_ARCH}/lib/cmake/libjpeg-turbo")
set(WebP_DIR "${THIRD_PARTY_LIB_PATH}/libwebp/${OHOS_ARCH}/share/WebP/cmake")
set(FFI_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/libffi/${OHOS_ARCH}/include")
set(FFI_LIBRARY "${THIRD_PARTY_LIB_PATH}/libffi/${OHOS_ARCH}/lib/libffi.a")
set(OGG_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/libogg/${OHOS_ARCH}/include")
set(OGG_LIBRARY "${THIRD_PARTY_LIB_PATH}/libogg/${OHOS_ARCH}/lib/libogg.a")
set(VORBIS_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/libvorbis/${OHOS_ARCH}/include")
set(VORBIS_LIBRARY "${THIRD_PARTY_LIB_PATH}/libvorbis/${OHOS_ARCH}/lib/libvorbis.a" "${THIRD_PARTY_LIB_PATH}/libvorbis/${OHOS_ARCH}/lib/libvorbisfile.a")
set(THEORA_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/libtheora/${OHOS_ARCH}/include")
set(THEORA_LIBRARY "${THIRD_PARTY_LIB_PATH}/libtheora/${OHOS_ARCH}/lib/libtheora.a")
set(PHYSFS_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/physfs/${OHOS_ARCH}/include")
set(PHYSFS_LIBRARY "${THIRD_PARTY_LIB_PATH}/physfs/${OHOS_ARCH}/lib/libphysfs.a")
set(OPENAL_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/openal-soft/${OHOS_ARCH}/include/AL")
set(OPENAL_LIBRARY "${THIRD_PARTY_LIB_PATH}/openal-soft/${OHOS_ARCH}/lib/libopenal.so.1")
set(PIXMAN_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/pixman/${OHOS_ARCH}/include/pixman-1")
set(PIXMAN_LIBRARY "${THIRD_PARTY_LIB_PATH}/pixman/${OHOS_ARCH}/lib/libpixman-1.a")
set(UCHARDET_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/uchardet/${OHOS_ARCH}/include/uchardet")
set(UCHARDET_LIBRARY "${THIRD_PARTY_LIB_PATH}/uchardet/${OHOS_ARCH}/lib/libuchardet.a")
set(fmt_DIR "${THIRD_PARTY_LIB_PATH}/fmt/${OHOS_ARCH}/lib/cmake/fmt")
set(FONTCONFIG_INCLUDE_DIR "${THIRD_PARTY_LIB_PATH}/fontconfig/${OHOS_ARCH}/include")
set(FONTCONFIG_LIBRARY "${THIRD_PARTY_LIB_PATH}/fontconfig/${OHOS_ARCH}/lib/libfontconfig.so")

#
# SDLCore
#

set(SDL_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/sdl2)
set(SDL2IMAGE_SAMPLES OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL_IMAGE_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/sdl2_image)
set(SDL2MIXER_CMD OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL2MIXER_OPUS OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL2MIXER_FLAC_LIBFLAC OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL2MIXER_MOD OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL2MIXER_MOD_MODPLUG OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL2MIXER_MOD_XMP OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL2MIXER_MIDI_FLUIDSYNTH OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL2MIXER_SAMPLES OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL_MIXER_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/sdl2_mixer)
set(SDL_TTF_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/sdl2_ttf)
set(SDL_KITCHENSINK_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/sdl2_kitchensink)
set(SDLSOUND_BUILD_TEST OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDLSOUND_BUILD_STATIC OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(SDL_SOUND_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/sdl2_sound)

set(NATIVE_INCLUDE_PATH
    ${SDL_HOME_PATH}/include
    ${SDL_IMAGE_HOME_PATH}
    ${SDL_MIXER_HOME_PATH}/include
    ${SDL_TTF_HOME_PATH}
    ${LUA_INCLUDE_DIR}
    ${SDL_KITCHENSINK_HOME_PATH}/include
    ${SDL_SOUND_HOME_PATH}/src
    ${SDL_HOME_PATH}/src/video/khronos/GLES2)
add_subdirectory(${SDL_HOME_PATH} sdl2)
add_subdirectory(${SDL_IMAGE_HOME_PATH} sdl2_image)
add_subdirectory(${SDL_MIXER_HOME_PATH} sdl2_mixer)
add_subdirectory(${SDL_TTF_HOME_PATH} sdl2_ttf)
add_subdirectory(${SDL_KITCHENSINK_HOME_PATH} sdl2_kitchensink)
add_subdirectory(${SDL_SOUND_HOME_PATH} sdl2_sound)
include_directories(${NATIVE_INCLUDE_PATH})

#
# engine
#

add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/cglm cglm)
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/inih inih)
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/libconfig libconfig)
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/mruby310 mruby)
set(MRUBY310_INCLUDE_DIRS "${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/mruby310/include")
set(MRUBY310_LIBRARY "${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/mruby310/build/lib/libmruby.a")
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby317 ruby)
set(RUBY317_INCLUDE_DIRS "${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby317/build/${OHOS_ARCH}/install_ohos/include/ruby-3.1.0")
set(RUBY317_LIBRARY "${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby317/build/${OHOS_ARCH}/install_ohos/lib/libruby.so.3.1")
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby193 ruby193)
set(RUBY193_INCLUDE_DIRS "${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby193/build/${OHOS_ARCH}/install_ohos/include")
set(RUBY193_LIBRARY "${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby193/build/${OHOS_ARCH}/install_ohos/lib/libruby.so.1.9")
add_subdirectory(${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby187 ruby187)
set(RUBY187_INCLUDE_DIRS "${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby187/build/${OHOS_ARCH}/install_ohos/include")
set(RUBY187_LIBRARY "${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/ruby187/build/${OHOS_ARCH}/install_ohos/lib/libruby.so.1.8")

set(ONSCRIPTER_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/onscripter)
add_subdirectory(${ONSCRIPTER_HOME_PATH} onscripter)
set(XSYSTEM4_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/xsystem4)
add_subdirectory(${XSYSTEM4_HOME_PATH} xsystem4)
set(MKXP_Z_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/mkxp-z)
add_subdirectory(${MKXP_Z_HOME_PATH} mkxp-z)
set(PLAYER_BUILD_LIBLCF ON CACHE BOOL "Disable command support for OHOS" FORCE)
set(LIBLCF_WITH_INI ON CACHE BOOL "Disable command support for OHOS" FORCE)
set(LIBLCF_WITH_ICU OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(LIBLCF_WITH_XML OFF CACHE BOOL "Disable command support for OHOS" FORCE)
set(EASYRPG_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/easyrpg)
add_subdirectory(${EASYRPG_HOME_PATH} easyrpg)
set(TAPIR_HOME_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../../../../deps/tapir)
add_subdirectory(${TAPIR_HOME_PATH} tapir)


#
# entry
#

set(NATIVE_ENTRY_PATH ${CMAKE_CURRENT_SOURCE_DIR}/application)
link_directories(${CMAKE_LIBRARY_OUTPUT_DIRECTORY})
file(GLOB my_files
    "${NATIVE_ENTRY_PATH}/*.c"
    "${NATIVE_ENTRY_PATH}/*.cpp")
message(${my_files})
add_library(entry SHARED ${my_files})

add_dependencies(entry
    SDL2 SDL2_image SDL2_mixer SDL2_ttf
    xsystem4)

find_library(
    # Sets the name of the path variable.
    libnapi-lib
    # Specifies the name of the NDK library that
    # you want CMake to locate.
    ace_napi.z
)

find_library(
    # Sets the name of the path variable.
    hilog-lib
    # Specifies the name of the NDK library that
    # you want CMake to locate.
    hilog_ndk.z
)


find_package(BZip2 REQUIRED)
find_package(Freetype REQUIRED)
target_include_directories(entry PRIVATE ${NATIVE_ENTRY_PATH})
target_link_libraries(entry PRIVATE ${BZIP2_LIBRARIES} ${FFMPEG_LIBRARIES} ${LUA_LIBRARY} ${ZLIB_LIBRARY_DIR})
target_link_libraries(entry PUBLIC
    libohaudio.so
    libace_ndk.z.so
    libace_napi.z.so
    libhilog_ndk.z.so
    libGLESv2.so
    libnative_window.so
    libnative_drm.so
    libavplayer.so
    libohfileuri.so
    libnative_media_core.so
    libnative_media_codecbase.so
    libnative_media_venc.so
    libnative_media_vdec.so
)
target_link_libraries(entry PUBLIC SDL2 SDL2_image SDL2_mixer SDL2_ttf SDL2_kitchensink
    ${libnapi-lib} ${hilog-lib}
    onscripter xsystem4 mkxp easyrpg_ohos)