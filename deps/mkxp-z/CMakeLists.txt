# CMakeLists.txt for Android build

cmake_minimum_required(VERSION 3.14)
project(mkxp)
add_library(mkxp SHARED)
target_sources(mkxp PRIVATE
  src/main.cpp
  src/config.cpp
  src/eventthread.cpp
  src/settingsmenu.cpp
  src/sharedstate.cpp

  src/audio/alstream.cpp
  src/audio/audio.cpp
  src/audio/audiostream.cpp
  src/audio/fluid-fun.cpp
  src/audio/midisource.cpp
  src/audio/sdlsoundsource.cpp
  src/audio/soundemitter.cpp
  src/audio/vorbissource.cpp
  src/theoraplay/theoraplay.c

  src/crypto/rgssad.cpp

  src/display/autotiles.cpp
  src/display/autotilesvx.cpp
  src/display/bitmap.cpp
  src/display/font.cpp
  src/display/graphics.cpp
  src/display/plane.cpp
  src/display/sprite.cpp
  src/display/tilemap.cpp
  src/display/tilemapvx.cpp
  src/display/viewport.cpp
  src/display/window.cpp
  src/display/windowvx.cpp

  src/display/libnsgif/libnsgif.c
  src/display/libnsgif/lzw.c

  src/display/gl/gl-debug.cpp
  src/display/gl/gl-fun.cpp
  src/display/gl/gl-meta.cpp
  src/display/gl/glstate.cpp
  src/display/gl/scene.cpp
  src/display/gl/shader.cpp
  src/display/gl/texpool.cpp
  src/display/gl/tileatlas.cpp
  src/display/gl/tileatlasvx.cpp
  src/display/gl/tilequad.cpp
  src/display/gl/vertex.cpp

  src/util/iniconfig.cpp
  src/util/win-consoleutils.cpp

  src/etc/etc.cpp
  src/etc/table.cpp

  src/filesystem/filesystem.cpp
  src/filesystem/filesystemImpl.cpp

  src/input/input.cpp
  src/input/keybindings.cpp

  src/net/LUrlParser.cpp
  src/net/net.cpp

  src/system/systemImpl.cpp

  binding/binding-mri.cpp
  binding/binding-util.cpp
  binding/table-binding.cpp
  binding/etc-binding.cpp
  binding/bitmap-binding.cpp
  binding/font-binding.cpp
  binding/graphics-binding.cpp
  binding/input-binding.cpp
  binding/sprite-binding.cpp
  binding/viewport-binding.cpp
  binding/plane-binding.cpp
  binding/window-binding.cpp
  binding/tilemap-binding.cpp
  binding/audio-binding.cpp
  binding/module_rpg.cpp
  binding/filesystem-binding.cpp
  binding/windowvx-binding.cpp
  binding/tilemapvx-binding.cpp
  binding/http-binding.cpp
  )

target_compile_definitions(mkxp PRIVATE
    MKXPZ_VERSION="1.0.0"
    MKXPZ_GIT_HASH="123456789abcdef"
)

target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/audio)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/crypto)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/display)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/display/gl)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/display/libnsgif)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/display/utils)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/util)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/util/sigslot)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/util/sigslot/adapter)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/etc)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/filesystem)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/filesystem/ghc)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/input)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/net)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src/system)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/assets)
target_include_directories(mkxp PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/shader)

target_include_directories(mkxp PRIVATE ${OGG_INCLUDE_DIR})
target_include_directories(mkxp PRIVATE ${VORBIS_INCLUDE_DIR})
target_include_directories(mkxp PRIVATE ${THEORA_INCLUDE_DIR})
target_include_directories(mkxp PRIVATE ${PHYSFS_INCLUDE_DIR})
target_include_directories(mkxp PRIVATE ${OPENAL_INCLUDE_DIR})
target_include_directories(mkxp PRIVATE ${PIXMAN_INCLUDE_DIR})
target_include_directories(mkxp PRIVATE ${UCHARDET_INCLUDE_DIR})
target_include_directories(mkxp PRIVATE ${FREETYPE_INCLUDE_DIRS})
target_include_directories(mkxp PRIVATE ${RUBY317_INCLUDE_DIRS})
target_link_libraries(mkxp PRIVATE
    z
    ${OGG_LIBRARY}
    ${VORBIS_LIBRARY}
    ${THEORA_LIBRARY}
    ${PHYSFS_LIBRARY}
    ${OPENAL_LIBRARY}
    ${PIXMAN_LIBRARY}
    ${UCHARDET_LIBRARY}
    ${FREETYPE_LIBRARY}
    ${RUBY317_LIBRARY}
    SDL2
    SDL2_ttf
    SDL2_image
    SDL2_sound)