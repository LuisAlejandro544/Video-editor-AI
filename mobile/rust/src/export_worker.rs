// Descripción del archivo:
// Trabajador asíncrono de exportación en Rust (`export_worker.rs`).
// Lanza el transcodificador puro de C++23/FFmpeg en un hilo dedicado del sistema
// operativo (`std::thread`) y mantiene el progreso y cancelación mediante
// variables atómicas libres de bloqueos.

use std::ffi::CString;
use std::sync::atomic::{AtomicBool, AtomicI32, Ordering};
use std::thread;

use libc::c_int;

use crate::ffmpeg_ffi::{vc_ffmpeg_request_cancel, vc_ffmpeg_transcode_clip};

static EXPORT_PROGRESS: AtomicI32 = AtomicI32::new(0);
static EXPORT_RUNNING: AtomicBool = AtomicBool::new(false);

extern "C" fn on_native_progress(percent: c_int) {
    EXPORT_PROGRESS.store(percent.clamp(0, 100), Ordering::Relaxed);
}

pub struct ExportJobParams {
    pub input_path: String,
    pub output_path: String,
    pub trim_start_ms: i64,
    pub trim_end_ms: i64,
    pub target_height: i32,
    pub target_fps: i32,
    pub bitrate_mbps: i32,
    pub speed: f64,
    pub use_hw_codec: bool,
}

pub fn start_export_job(params: ExportJobParams) -> Result<(), i32> {
    if EXPORT_RUNNING.swap(true, Ordering::SeqCst) {
        return Err(-10);
    }

    EXPORT_PROGRESS.store(0, Ordering::SeqCst);

    let input_c = CString::new(params.input_path).map_err(|_| {
        EXPORT_RUNNING.store(false, Ordering::SeqCst);
        -11
    })?;
    let output_c = CString::new(params.output_path).map_err(|_| {
        EXPORT_RUNNING.store(false, Ordering::SeqCst);
        -12
    })?;

    thread::spawn(move || {
        let code = unsafe {
            vc_ffmpeg_transcode_clip(
                input_c.as_ptr(),
                output_c.as_ptr(),
                params.trim_start_ms,
                params.trim_end_ms,
                params.target_height,
                params.target_fps,
                params.bitrate_mbps,
                params.speed,
                i32::from(params.use_hw_codec),
                on_native_progress,
            )
        };
        if code == 0 {
            EXPORT_PROGRESS.store(100, Ordering::SeqCst);
        }
        EXPORT_RUNNING.store(false, Ordering::SeqCst);
    });

    Ok(())
}

pub fn current_progress() -> i32 {
    EXPORT_PROGRESS.load(Ordering::Relaxed)
}

pub fn cancel_current_export() {
    unsafe {
        vc_ffmpeg_request_cancel();
    }
    EXPORT_RUNNING.store(false, Ordering::SeqCst);
}
