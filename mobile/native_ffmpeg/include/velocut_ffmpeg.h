// Descripción del archivo:
// Cabecera C ABI del puente puro en C++23 hacia FFmpeg 9.1 ("Gauss").
// Expone funciones de inspección (`probe`), extracción de capturas JPEG en
// memoria (`extract_frame_jpg`), transcodificación de clips y composición de
// transiciones `xfade` + superposición de imágenes/textos PNG vía `libavfilter`.

#pragma once

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct VcFfmpegProbe {
    int32_t width;
    int32_t height;
    int64_t duration_ms;
    double fps;
    int32_t status_code;
} VcFfmpegProbe;

typedef void (*VcProgressCallback)(int32_t percent);

const char* vc_ffmpeg_get_version(void);

VcFfmpegProbe vc_ffmpeg_probe_file(const char* path);

int32_t vc_ffmpeg_extract_frame_jpg(
    const char* input_path,
    int64_t timestamp_ms,
    int32_t max_width,
    uint8_t** out_buf,
    int32_t* out_len
);

void vc_ffmpeg_free_buffer(uint8_t* buf);

int32_t vc_ffmpeg_transcode_clip(
    const char* input_path,
    const char* output_path,
    int64_t trim_start_ms,
    int64_t trim_end_ms,
    int32_t target_height,
    int32_t target_fps,
    int32_t bitrate_mbps,
    double speed,
    int32_t use_hw_codec,
    VcProgressCallback progress_cb
);

int32_t vc_ffmpeg_apply_xfade_and_overlay(
    const char* clip_a_path,
    const char* clip_b_path,
    const char* overlay_png_path,
    const char* output_path,
    const char* xfade_name,
    double transition_duration_sec,
    double transition_offset_sec,
    double overlay_start_sec,
    double overlay_end_sec,
    int32_t target_height,
    int32_t target_fps,
    int32_t bitrate_mbps,
    int32_t use_hw_codec
);

void vc_ffmpeg_request_cancel(void);

#ifdef __cplusplus
}
#endif
