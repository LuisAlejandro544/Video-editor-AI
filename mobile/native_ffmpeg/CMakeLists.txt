# Descripción del archivo:
# Configuración CMake para compilar `libvelocut_ffmpeg.so` en C++23 puro
# enlazando directamente `libavformat`, `libavcodec`, `libavfilter`,
# `libswscale` y `libavutil` de FFmpeg 9.1 (sin wrappers externos).

cmake_minimum_required(VERSION 3.22)
project(velocut_ffmpeg LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

if(NOT DEFINED FFMPEG_PREBUILT_DIR)
    set(FFMPEG_PREBUILT_DIR "${CMAKE_CURRENT_SOURCE_DIR}/prebuilt/${ANDROID_ABI}")
endif()

add_library(velocut_ffmpeg SHARED
    src/ffmpeg_probe.cpp
    src/ffmpeg_transcode.cpp
    src/ffmpeg_filter_and_frame.cpp
)

target_include_directories(velocut_ffmpeg
    PUBLIC "${CMAKE_CURRENT_SOURCE_DIR}/include"
    PRIVATE "${FFMPEG_PREBUILT_DIR}/include"
)

target_compile_features(velocut_ffmpeg PUBLIC cxx_std_23)

foreach(FFMPEG_LIB avformat avcodec avfilter swscale avutil)
    add_library(ffmpeg_${FFMPEG_LIB} SHARED IMPORTED)
    set_target_properties(ffmpeg_${FFMPEG_LIB} PROPERTIES
        IMPORTED_LOCATION "${FFMPEG_PREBUILT_DIR}/lib/lib${FFMPEG_LIB}.so"
    )
    target_link_libraries(velocut_ffmpeg PRIVATE ffmpeg_${FFMPEG_LIB})
endforeach()

find_library(ANDROID_LOG_LIB log)
target_link_libraries(velocut_ffmpeg PRIVATE ${ANDROID_LOG_LIB})
