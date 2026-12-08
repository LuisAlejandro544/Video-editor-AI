// Descripción del archivo:
// Punto de entrada C ABI del motor `velocut_engine` en Rust 1.100.1.
// Expone funciones seguras `extern "C"` para Flutter (`dart:ffi`):
// - Versión e inspección (`vc_engine_version`, `vc_probe_media`)
// - Extracción de capturas JPEG (`vc_extract_frame_jpg`)
// - Transcodificación y transiciones `xfade` (`vc_start_export`, `vc_export_transition_pair`)

pub mod export_worker;
pub mod ffmpeg_ffi;
pub mod timeline;

use std::ffi::{CStr, CString};
use std::ptr;

use libc::{c_char, c_double, c_int};

use crate::export_worker::{
    ExportJobParams, cancel_current_export, current_progress, start_export_job,
};
use crate::ffmpeg_ffi::{
    vc_ffmpeg_apply_xfade_and_overlay, vc_ffmpeg_extract_frame_jpg, vc_ffmpeg_free_buffer,
    vc_ffmpeg_get_version, vc_ffmpeg_probe_file,
};
use crate::timeline::{
    deserialize_timeline_clips_json, estimate_output_kib, serialize_timeline_clips_json,
};

#[repr(C)]
pub struct VcProbeOut {
    pub width: i32,
    pub height: i32,
    pub duration_ms: i64,
    pub fps: f64,
    pub status_code: i32,
}

#[repr(C)]
pub struct VcFrameBufferOut {
    pub data: *mut u8,
    pub len: i32,
    pub status_code: i32,
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_engine_version() -> *mut c_char {
    let ffmpeg_ver = unsafe {
        let raw = vc_ffmpeg_get_version();
        if raw.is_null() {
            "desconocida".to_string()
        } else {
            CStr::from_ptr(raw).to_string_lossy().into_owned()
        }
    };
    let banner = format!("Rust 1.100.1 + C++23 / FFmpeg {ffmpeg_ver}");
    CString::new(banner)
        .map(CString::into_raw)
        .unwrap_or(ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            drop(CString::from_raw(ptr));
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_probe_media(path_ptr: *const c_char) -> VcProbeOut {
    if path_ptr.is_null() {
        return VcProbeOut {
            width: 0,
            height: 0,
            duration_ms: 0,
            fps: 0.0,
            status_code: -1,
        };
    }

    let raw = unsafe { vc_ffmpeg_probe_file(path_ptr) };
    VcProbeOut {
        width: raw.width,
        height: raw.height,
        duration_ms: raw.duration_ms,
        fps: raw.fps,
        status_code: raw.status_code,
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_extract_frame_jpg(
    path_ptr: *const c_char,
    timestamp_ms: i64,
    max_width: i32,
) -> VcFrameBufferOut {
    if path_ptr.is_null() {
        return VcFrameBufferOut {
            data: ptr::null_mut(),
            len: 0,
            status_code: -1,
        };
    }

    let mut out_ptr: *mut u8 = ptr::null_mut();
    let mut out_len: i32 = 0;
    let status = unsafe {
        vc_ffmpeg_extract_frame_jpg(
            path_ptr,
            timestamp_ms,
            max_width,
            &raw mut out_ptr,
            &raw mut out_len,
        )
    };
    VcFrameBufferOut {
        data: out_ptr,
        len: out_len,
        status_code: status,
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_free_bytes(ptr: *mut u8) {
    if !ptr.is_null() {
        unsafe {
            vc_ffmpeg_free_buffer(ptr);
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_estimate_output_kb(
    duration_ms: i64,
    bitrate_mbps: i32,
    audio_kbps: i32,
) -> i64 {
    estimate_output_kib(duration_ms, bitrate_mbps, audio_kbps)
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_start_export(
    input_path: *const c_char,
    output_path: *const c_char,
    trim_start_ms: i64,
    trim_end_ms: i64,
    target_height: c_int,
    target_fps: c_int,
    bitrate_mbps: c_int,
    speed: c_double,
    use_hw_codec: c_int,
) -> c_int {
    if input_path.is_null() || output_path.is_null() {
        return -1;
    }

    let in_str = unsafe { CStr::from_ptr(input_path).to_string_lossy().into_owned() };
    let out_str = unsafe { CStr::from_ptr(output_path).to_string_lossy().into_owned() };

    let params = ExportJobParams {
        input_path: in_str,
        output_path: out_str,
        trim_start_ms,
        trim_end_ms,
        target_height,
        target_fps,
        bitrate_mbps,
        speed,
        use_hw_codec: use_hw_codec != 0,
    };

    match start_export_job(params) {
        Ok(()) => 0,
        Err(code) => code,
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_export_transition_pair(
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
) -> c_int {
    if clip_a_path.is_null() || clip_b_path.is_null() || output_path.is_null() {
        return -1;
    }
    unsafe {
        vc_ffmpeg_apply_xfade_and_overlay(
            clip_a_path,
            clip_b_path,
            overlay_png_path,
            output_path,
            xfade_name,
            transition_duration_sec,
            transition_offset_sec,
            overlay_start_sec,
            overlay_end_sec,
            target_height,
            target_fps,
            bitrate_mbps,
            use_hw_codec,
        )
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_get_export_progress() -> c_int {
    current_progress()
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_cancel_export() {
    cancel_current_export();
}

#[unsafe(no_mangle)]
pub extern "C" fn vc_normalize_timeline_json(json_ptr: *const c_char) -> *mut c_char {
    if json_ptr.is_null() {
        return ptr::null_mut();
    }
    let raw = unsafe { CStr::from_ptr(json_ptr).to_string_lossy() };
    let Ok(clips) = deserialize_timeline_clips_json(&raw) else {
        return ptr::null_mut();
    };
    let Ok(normalized) = serialize_timeline_clips_json(&clips) else {
        return ptr::null_mut();
    };
    CString::new(normalized)
        .map(CString::into_raw)
        .unwrap_or(ptr::null_mut())
}
