// Descripción del archivo:
// Módulo de línea de tiempo y validación de subagentes en Rust (`timeline.rs`).
// Modela clips, cortes, recorte, velocidad, transiciones `xfade` acotadas a la
// duración real de los clips adyacentes y verificación estricta de permisos de
// herramientas para los subagentes. Incluye pruebas unitarias (`cargo test`).

use serde::{Deserialize, Serialize};
use thiserror::Error;

#[derive(Debug, Error, PartialEq, Eq)]
pub enum TimelineError {
    #[error("el punto de corte ({0} ms) está fuera de los límites del clip")]
    SplitOutOfBounds(i64),
    #[error("la velocidad debe estar entre 0.25x y 4.0x")]
    InvalidSpeed,
    #[error("el rango de recorte [{start_ms}, {end_ms}] no es válido")]
    InvalidTrimRange { start_ms: i64, end_ms: i64 },
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum TransitionKind {
    None,
    Fade,
    Wipeleft,
    Wiperight,
    Slideup,
    Dissolve,
    Circleopen,
}

impl TransitionKind {
    pub fn as_xfade_name(self) -> &'static str {
        match self {
            TransitionKind::None => "none",
            TransitionKind::Fade => "fade",
            TransitionKind::Wipeleft => "wipeleft",
            TransitionKind::Wiperight => "wiperight",
            TransitionKind::Slideup => "slideup",
            TransitionKind::Dissolve => "dissolve",
            TransitionKind::Circleopen => "circleopen",
        }
    }
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum SubagentTool {
    AddTextOverlay,
    SetClipTransition,
    SplitClipAt,
    TrimClip,
    SetClipSpeed,
    ApplyColorFilter,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct TimelineClip {
    pub id: String,
    pub source_duration_ms: i64,
    pub trim_start_ms: i64,
    pub trim_end_ms: i64,
    pub speed: f64,
    pub transition_after: TransitionKind,
    pub transition_duration_ms: i64,
}

impl TimelineClip {
    pub fn effective_duration_ms(&self) -> i64 {
        let raw = (self.trim_end_ms - self.trim_start_ms).max(100);
        let speed = self.speed.clamp(0.25, 4.0);
        ((raw as f64) / speed).round() as i64
    }

    pub fn set_speed(&mut self, speed: f64) -> Result<(), TimelineError> {
        if !(0.25..=4.0).contains(&speed) {
            return Err(TimelineError::InvalidSpeed);
        }
        self.speed = speed;
        Ok(())
    }

    pub fn trim(&mut self, start_ms: i64, end_ms: i64) -> Result<(), TimelineError> {
        if start_ms < 0 || end_ms > self.source_duration_ms || end_ms - start_ms < 200 {
            return Err(TimelineError::InvalidTrimRange { start_ms, end_ms });
        }
        self.trim_start_ms = start_ms;
        self.trim_end_ms = end_ms;
        Ok(())
    }

    /// Divide el clip en dos partes tomando un desplazamiento en tiempo de línea de tiempo.
    pub fn split_at_offset(
        &self,
        timeline_offset_ms: i64,
        new_id: String,
    ) -> Result<(TimelineClip, TimelineClip), TimelineError> {
        let effective = self.effective_duration_ms();
        if timeline_offset_ms <= 150 || timeline_offset_ms >= effective - 150 {
            return Err(TimelineError::SplitOutOfBounds(timeline_offset_ms));
        }

        let source_offset = ((timeline_offset_ms as f64) * self.speed).round() as i64;
        let split_point = self.trim_start_ms + source_offset;

        let left = TimelineClip {
            id: self.id.clone(),
            source_duration_ms: self.source_duration_ms,
            trim_start_ms: self.trim_start_ms,
            trim_end_ms: split_point,
            speed: self.speed,
            transition_after: TransitionKind::None,
            transition_duration_ms: 0,
        };

        let right = TimelineClip {
            id: new_id,
            source_duration_ms: self.source_duration_ms,
            trim_start_ms: split_point,
            trim_end_ms: self.trim_end_ms,
            speed: self.speed,
            transition_after: self.transition_after,
            transition_duration_ms: self.transition_duration_ms,
        };

        Ok((left, right))
    }
}

/// Limita la duración de una transición para no superar la mitad del clip más corto.
pub fn clamp_transition_duration_ms(
    clip_a_ms: i64,
    clip_b_ms: i64,
    requested_ms: i64,
) -> i64 {
    let min_clip = clip_a_ms.min(clip_b_ms);
    if min_clip < 500 {
        return 0;
    }
    let max_allowed = (min_clip / 2).min(1500);
    requested_ms.clamp(250, max_allowed)
}

/// Comprueba si un subagente tiene permiso explícito para invocar una herramienta.
pub fn is_tool_authorized(allowed_tools: &[SubagentTool], requested: SubagentTool) -> bool {
    allowed_tools.contains(&requested)
}

/// Calcula el peso estimado del MP4 resultante en KiB.
pub fn estimate_output_kib(duration_ms: i64, video_bitrate_mbps: i32, audio_kbps: i32) -> i64 {
    if duration_ms <= 0 || video_bitrate_mbps <= 0 {
        return 0;
    }
    let seconds = (duration_ms as f64) / 1000.0;
    let total_kbps = (video_bitrate_mbps as f64) * 1000.0 + (audio_kbps.max(64) as f64);
    let total_kib = (seconds * total_kbps) / 8.0;
    total_kib.round() as i64
}

/// Serializa una lista de clips de la línea de tiempo a JSON usando `serde_json`.
pub fn serialize_timeline_clips_json(clips: &[TimelineClip]) -> Result<String, serde_json::Error> {
    serde_json::to_string(clips)
}

/// Deserializa una línea de tiempo en JSON hacia estructuras tipadas de Rust.
pub fn deserialize_timeline_clips_json(raw: &str) -> Result<Vec<TimelineClip>, serde_json::Error> {
    serde_json::from_str(raw)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn split_clip_respects_speed_and_preserves_duration() {
        let clip = TimelineClip {
            id: "c1".to_string(),
            source_duration_ms: 8000,
            trim_start_ms: 0,
            trim_end_ms: 8000,
            speed: 2.0,
            transition_after: TransitionKind::Fade,
            transition_duration_ms: 500,
        };
        assert_eq!(clip.effective_duration_ms(), 4000);

        let (left, right) = clip
            .split_at_offset(1500, "c2".to_string())
            .expect("el corte válido debe funcionar");
        assert_eq!(left.trim_end_ms, 3000);
        assert_eq!(right.trim_start_ms, 3000);
        assert_eq!(right.transition_after, TransitionKind::Fade);
        assert_eq!(
            left.effective_duration_ms() + right.effective_duration_ms(),
            4000
        );
    }

    #[test]
    fn clamp_transition_respects_short_clips() {
        assert_eq!(clamp_transition_duration_ms(1200, 4000, 900), 600);
        assert_eq!(clamp_transition_duration_ms(300, 4000, 500), 0);
        assert_eq!(clamp_transition_duration_ms(5000, 5000, 2500), 1500);
    }

    #[test]
    fn subagent_tool_authorization_blocks_unlisted_tools() {
        let allowed = [SubagentTool::AddTextOverlay];
        assert!(is_tool_authorized(&allowed, SubagentTool::AddTextOverlay));
        assert!(!is_tool_authorized(&allowed, SubagentTool::TrimClip));
    }

    #[test]
    fn estimate_output_kib_computes_expected_size() {
        let kib = estimate_output_kib(10_000, 10, 192);
        assert!(kib > 12_000 && kib < 13_500);
    }

    #[test]
    fn timeline_clips_roundtrip_serde_json() {
        let clips = vec![TimelineClip {
            id: "c_json".to_string(),
            source_duration_ms: 5000,
            trim_start_ms: 500,
            trim_end_ms: 4500,
            speed: 1.5,
            transition_after: TransitionKind::Dissolve,
            transition_duration_ms: 600,
        }];
        let json = serialize_timeline_clips_json(&clips).expect("debe serializar clips");
        let parsed = deserialize_timeline_clips_json(&json).expect("debe deserializar clips");
        assert_eq!(parsed, clips);
    }
}
