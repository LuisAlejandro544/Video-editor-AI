// Descripción del archivo:
// Bindings FFI crudos en Rust hacia el puente puro de C++23 (`libvelocut_ffmpeg.so`),
// incluyendo inspección (`probe`), extracción de capturas JPEG en memoria y
// composición `xfade` + `overlay` mediante `libavfilter` de FFmpeg 9.1.

use libc::{c_char, c_double, c_int};

#[repr(C)]
#[derive(Debug, Clone, Copy)]
pub struct VcFfmpegProbe {
    pub width: i32,
    pub height: i32,
    pub duration_ms: i64,
    pub fps: f64,
    pub status_code: i32,
}

pub type ProgressCallback = extern "C" fn(percent: c_int);

#[cfg(target_os = "android")]
unsafe extern "C" {
    pub fn vc_ffmpeg_get_version() -> *const c_char;
    pub fn vc_ffmpeg_probe_file(path: *const c_char) -> VcFfmpegProbe;
    pub fn vc_ffmpeg_extract_frame_jpg(
        input_path: *const c_char,
        timestamp_ms: i64,
        max_width: i32,
        out_buf: *mut *mut u8,
        out_len: *mut i32,
    ) -> c_int;
    pub fn vc_ffmpeg_free_buffer(buf: *mut u8);
    pub fn vc_ffmpeg_transcode_clip(
        input_path: *const c_char,
        output_path: *const c_char,
        trim_start_ms: i64,
        trim_end_ms: i64,
        target_height: c_int,
        target_fps: c_int,
        bitrate_mbps: c_int,
        speed: c_double,
        use_hw_codec: c_int,
        progress_cb: ProgressCallback,
    ) -> c_int;
    pub fn vc_ffmpeg_apply_xfade_and_overlay(
        clip_a_path: *const c_char,
        clip_b_path: *const c_char,
        overlay_png_path: *const c_char,
        output_path: *const c_char,
        xfade_name: *const c_char,
        transition_duration_sec: c_double,
        transition_offset_sec: c_double,
        overlay_start_sec: c_double,
        overlay_end_sec: c_double,
        target_height: c_int,
        target_fps: c_int,
        bitrate_mbps: c_int,
        use_hw_codec: c_int,
    ) -> c_int;
    pub fn vc_ffmpeg_request_cancel();
}

#[cfg(not(target_os = "android"))]
pub unsafe fn vc_ffmpeg_get_version() -> *const c_char {
    c"FFmpeg 9.1 (host test)".as_ptr()
}

#[cfg(not(target_os = "android"))]
pub unsafe fn vc_ffmpeg_probe_file(_path: *const c_char) -> VcFfmpegProbe {
    VcFfmpegProbe {
        width: 1080,
        height: 1920,
        duration_ms: 5000,
        fps: 30.0,
        status_code: 0,
    }
}

#[cfg(not(target_os = "android"))]
pub unsafe fn vc_ffmpeg_extract_frame_jpg(
    _input_path: *const c_char,
    _timestamp_ms: i64,
    _max_width: i32,
    out_buf: *mut *mut u8,
    out_len: *mut i32,
) -> c_int {
    unsafe {
        if !out_buf.is_null() {
            *out_buf = std::ptr::null_mut();
        }
        if !out_len.is_null() {
            *out_len = 0;
        }
    }
    -1
}

#[cfg(not(target_os = "android"))]
pub unsafe fn vc_ffmpeg_free_buffer(_buf: *mut u8) {}

#[cfg(not(target_os = "android"))]
pub unsafe fn vc_ffmpeg_transcode_clip(
    _input_path: *const c_char,
    _output_path: *const c_char,
    _trim_start_ms: i64,
    _trim_end_ms: i64,
    _target_height: c_int,
    _target_fps: c_int,
    _bitrate_mbps: c_int,
    _speed: c_double,
    _use_hw_codec: c_int,
    progress_cb: ProgressCallback,
) -> c_int {
    progress_cb(100);
    0
}

#[cfg(not(target_os = "android"))]
pub unsafe fn vc_ffmpeg_apply_xfade_and_overlay(
    _clip_a_path: *const c_char,
    _clip_b_path: *const c_char,
    _overlay_png_path: *const c_char,
    _output_path: *const c_char,
    _xfade_name: *const c_char,
    _transition_duration_sec: c_double,
    _transition_offset_sec: c_double,
    _overlay_start_sec: c_double,
    _overlay_end_sec: c_double,
    _target_height: c_int,
    _target_fps: c_int,
    _bitrate_mbps: c_int,
    _use_hw_codec: c_int,
) -> c_int {
    0
}

#[cfg(not(target_os = "android"))]
pub unsafe fn vc_ffmpeg_request_cancel() {}
