# CMakeLists.txt for Android build

cmake_minimum_required(VERSION 3.14)
project(onscripter)
add_library(onscripter SHARED)
target_sources(onscripter PRIVATE
  onscripter_main.cpp
  files/DirectReader.cpp
  files/NsaReader.cpp
  files/SarReader.cpp
  graphics/AnimationInfo.cpp
  graphics/DirtyRect.cpp
  graphics/FontInfo.cpp
  graphics/layer_oldmovie.cpp
  graphics/layer_snow.cpp
  graphics/resize_image.cpp
  scripter/ONScripter.cpp
  scripter/ONScripter_animation.cpp
  scripter/ONScripter_command.cpp
  scripter/ONScripter_effect.cpp
  scripter/ONScripter_effect_breakup.cpp
  scripter/ONScripter_effect_cascade.cpp
  scripter/ONScripter_effect_trig.cpp
  scripter/ONScripter_event.cpp
  scripter/ONScripter_file.cpp
  scripter/ONScripter_file2.cpp
  scripter/ONScripter_image.cpp
  scripter/ONScripter_lut.cpp
  scripter/ONScripter_rmenu.cpp
  scripter/ONScripter_sound.cpp
  scripter/ONScripter_text.cpp
  scripter/ScriptHandler.cpp
  scripter/ScriptParser.cpp
  scripter/ScriptParser_command.cpp
  utils/coding2utf16.cpp
  utils/gbk2utf16.cpp
  utils/LUAHandler.cpp
  utils/Parallel.cpp
  utils/sjis2utf16.cpp
  )

target_include_directories(onscripter PRIVATE ${BZIP2_INCLUDE_DIR})
target_include_directories(onscripter PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/files)
target_include_directories(onscripter PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/graphics)
target_include_directories(onscripter PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/scripter)
target_include_directories(onscripter PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/utils)
target_include_directories(onscripter PRIVATE ${CMAKE_CURRENT_SOURCE_DIR})

target_link_libraries(onscripter PUBLIC
    z
    libohaudio.so
    libace_ndk.z.so
    libace_napi.z.so
    libhilog_ndk.z.so
    libnative_window.so
    libnative_drm.so
    libavplayer.so
    libohfileuri.so
    libnative_media_core.so
    libnative_media_codecbase.so
    libnative_media_venc.so
    libnative_media_vdec.so
)
target_link_libraries(onscripter PRIVATE
  SDL2 SDL2_image SDL2_mixer SDL2_ttf SDL2_kitchensink
  ${LUA_LIBRARY} ${BZIP2_LIBRARIES} ${FFMPEG_LIBRARIES})

