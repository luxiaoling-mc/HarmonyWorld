# CMakeLists.txt for Android build

cmake_minimum_required(VERSION 3.14)
project(tapir C)

set(TAPIR_SRC
	src/archive.c
	src/Audio.c
	src/Bitmap.c
	src/BitmapArray.c
	src/Color.c
	src/Font.c
	src/gl_misc.c
	src/font_lookup.c
	src/Graphics.c
	src/ini.c
	src/Input.c
	src/launcher.c
	src/main_rb.c
	src/misc.c
	src/openres.c
	src/Plane.c
	src/Rect.c
	src/RGSSError.c
	src/RGSSReset.c
	src/sdl_misc.c
	src/Sprite.c
	src/surface_misc.c
	src/surface_misc.h
	src/Table.c
	src/tapir_config.c
	src/Tilemap.c
	src/Tone.c
	src/Viewport.c
	src/Win32APIFake.c
	src/Window.c
    )

add_library(tapir_RGSS1 SHARED ${TAPIR_SRC})
add_dependencies(tapir_RGSS1 SDL2 SDL2_image SDL2_mixer SDL2_ttf)
target_compile_definitions(tapir_RGSS1 PRIVATE
    RGSS=1
)
target_include_directories(tapir_RGSS1 PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${RUBY187_INCLUDE_DIRS}
    ${FONTCONFIG_INCLUDE_DIR})
target_link_libraries(tapir_RGSS1 PRIVATE GLESv2 SDL2 SDL2_image SDL2_mixer SDL2_ttf libconfig ${RUBY187_LIBRARY} ${FONTCONFIG_LIBRARY})
	
add_library(tapir_RGSS2 SHARED ${TAPIR_SRC})
add_dependencies(tapir_RGSS2 SDL2 SDL2_image SDL2_mixer SDL2_ttf)
target_compile_definitions(tapir_RGSS2 PRIVATE
    RGSS=2
)
target_include_directories(tapir_RGSS2 PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${RUBY193_INCLUDE_DIRS}
    ${FONTCONFIG_INCLUDE_DIR})
target_link_libraries(tapir_RGSS2 PRIVATE GLESv2 SDL2 SDL2_image SDL2_mixer SDL2_ttf libconfig ${RUBY193_LIBRARY} ${FONTCONFIG_LIBRARY})
	
add_library(tapir_RGSS3 SHARED ${TAPIR_SRC})
add_dependencies(tapir_RGSS3 SDL2 SDL2_image SDL2_mixer SDL2_ttf)
target_compile_definitions(tapir_RGSS3 PRIVATE
    RGSS=3
)
target_include_directories(tapir_RGSS3 PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
    ${RUBY193_INCLUDE_DIRS}
    ${FONTCONFIG_INCLUDE_DIR})
target_link_libraries(tapir_RGSS3 PRIVATE GLESv2 SDL2 SDL2_image SDL2_mixer SDL2_ttf libconfig ${RUBY193_LIBRARY} ${FONTCONFIG_LIBRARY})