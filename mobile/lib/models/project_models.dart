/// Descripción del archivo:
/// Modelos de datos inmutables para VeloCut: proyectos, clips de video,
/// transiciones `xfade` de FFmpeg, audio, textos superpuestos, filtros,
/// configuración de exportación y perfiles de Director + Subagentes IA.

enum AspectRatioPreset {
  vertical9x16('9:16', 9 / 16, 'Vertical'),
  landscape16x9('16:9', 16 / 9, 'Panorámico'),
  square1x1('1:1', 1.0, 'Cuadrado'),
  portrait4x5('4:5', 4 / 5, 'Retrato');

  const AspectRatioPreset(this.label, this.ratio, this.subtitle);

  final String label;
  final double ratio;
  final String subtitle;
}

enum ColorFilterPreset {
  none('Original', 0.0, 1.0, 1.0),
  vivid('Vívido', 0.05, 1.15, 1.32),
  cinema('Cine', -0.04, 1.22, 0.88),
  mono('B&N', 0.0, 1.25, 0.0),
  warm('Cálido', 0.06, 1.08, 1.18);

  const ColorFilterPreset(
    this.label,
    this.brightness,
    this.contrast,
    this.saturation,
  );

  final String label;
  final double brightness;
  final double contrast;
  final double saturation;
}

enum TransitionPreset {
  none('Ninguna', 'none'),
  fade('Fundido', 'fade'),
  wipeleft('Barrido Izq.', 'wipeleft'),
  wiperight('Barrido Der.', 'wiperight'),
  slideup('Deslizar Arriba', 'slideup'),
  dissolve('Disolver', 'dissolve'),
  circleopen('Círculo', 'circleopen');

  const TransitionPreset(this.label, this.xfadeName);

  final String label;
  final String xfadeName;

  static TransitionPreset fromName(String raw) {
    final lower = raw.trim().toLowerCase();
    for (final item in values) {
      if (item.xfadeName == lower) return item;
    }
    return TransitionPreset.fade;
  }
}

enum EditorToolKey {
  addTextOverlay('add_text_overlay', 'Textos'),
  setClipTransition('set_clip_transition', 'Transiciones'),
  splitClipAt('split_clip_at', 'Cortes'),
  trimClip('trim_clip', 'Recorte'),
  setClipSpeed('set_clip_speed', 'Velocidad'),
  applyColorFilter('apply_color_filter', 'Filtros');

  const EditorToolKey(this.wireName, this.label);

  final String wireName;
  final String label;

  static EditorToolKey? fromWire(String raw) {
    for (final t in values) {
      if (t.wireName == raw) return t;
    }
    return null;
  }
}

class AgentProfile {
  const AgentProfile({
    required this.id,
    required this.name,
    required this.role,
    required this.instructions,
    required this.allowedTools,
    this.isBuiltIn = false,
    this.createdBy = 'Usuario',
  });

  final String id;
  final String name;
  final String role;
  final String instructions;
  final List<EditorToolKey> allowedTools;
  final bool isBuiltIn;
  final String createdBy;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'role': role,
    'instructions': instructions,
    'allowedTools': allowedTools.map((t) => t.wireName).toList(),
  };

  factory AgentProfile.fromJson(
    Map<String, dynamic> json, {
    String createdBy = 'Director',
  }) {
    final rawTools = (json['allowedTools'] as List<dynamic>? ?? [])
        .map((e) => EditorToolKey.fromWire(e.toString()))
        .whereType<EditorToolKey>()
        .toList();

    return AgentProfile(
      id: (json['id'] ?? 'agent_${DateTime.now().millisecondsSinceEpoch}')
          .toString(),
      name: (json['name'] ?? 'Subagente').toString(),
      role: (json['role'] ?? 'Especialista').toString(),
      instructions: (json['instructions'] ?? '').toString(),
      allowedTools: rawTools.isEmpty
          ? const [EditorToolKey.addTextOverlay]
          : rawTools,
      isBuiltIn: false,
      createdBy: createdBy,
    );
  }
}

class DirectorExecutionStep {
  const DirectorExecutionStep({
    required this.subagentName,
    required this.mission,
    required this.actionsApplied,
    required this.usedScreenshots,
  });

  final String subagentName;
  final String mission;
  final List<String> actionsApplied;
  final bool usedScreenshots;
}

class VideoClip {
  const VideoClip({
    required this.id,
    required this.title,
    required this.sourcePath,
    required this.sourceDurationMs,
    required this.trimStartMs,
    required this.trimEndMs,
    this.timelineStartMs = 0,
    this.speed = 1.0,
    this.volume = 1.0,
    this.filter = ColorFilterPreset.none,
    this.transitionAfter = TransitionPreset.none,
    this.transitionDurationMs = 0,
    this.width = 1080,
    this.height = 1920,
  });

  final String id;
  final String title;
  final String sourcePath;
  final int sourceDurationMs;
  final int trimStartMs;
  final int trimEndMs;
  final int timelineStartMs;
  final double speed;
  final double volume;
  final ColorFilterPreset filter;
  final TransitionPreset transitionAfter;
  final int transitionDurationMs;
  final int width;
  final int height;

  /// Duración efectiva en la línea de tiempo considerando recorte y velocidad.
  int get effectiveDurationMs {
    final raw = (trimEndMs - trimStartMs).clamp(100, sourceDurationMs);
    return (raw / speed).round().clamp(100, 3600000);
  }

  VideoClip copyWith({
    String? id,
    String? title,
    String? sourcePath,
    int? sourceDurationMs,
    int? trimStartMs,
    int? trimEndMs,
    int? timelineStartMs,
    double? speed,
    double? volume,
    ColorFilterPreset? filter,
    TransitionPreset? transitionAfter,
    int? transitionDurationMs,
    int? width,
    int? height,
  }) {
    return VideoClip(
      id: id ?? this.id,
      title: title ?? this.title,
      sourcePath: sourcePath ?? this.sourcePath,
      sourceDurationMs: sourceDurationMs ?? this.sourceDurationMs,
      trimStartMs: trimStartMs ?? this.trimStartMs,
      trimEndMs: trimEndMs ?? this.trimEndMs,
      timelineStartMs: timelineStartMs ?? this.timelineStartMs,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      filter: filter ?? this.filter,
      transitionAfter: transitionAfter ?? this.transitionAfter,
      transitionDurationMs: transitionDurationMs ?? this.transitionDurationMs,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }
}

class AudioClip {
  const AudioClip({
    required this.id,
    required this.title,
    required this.sourcePath,
    required this.startMs,
    required this.durationMs,
    this.volume = 0.85,
  });

  final String id;
  final String title;
  final String sourcePath;
  final int startMs;
  final int durationMs;
  final double volume;
}

class TextOverlay {
  const TextOverlay({
    required this.id,
    required this.text,
    required this.startMs,
    required this.durationMs,
    this.fontSize = 24,
    this.colorValue = 0xFFFFFFFF,
    this.yNormalized = 0.78,
  });

  final String id;
  final String text;
  final int startMs;
  final int durationMs;
  final double fontSize;
  final int colorValue;
  final double yNormalized;
}

class VideoProject {
  const VideoProject({
    required this.id,
    required this.name,
    required this.aspectRatio,
    required this.updatedAtLabel,
    required this.videoClips,
    this.audioClips = const [],
    this.textOverlays = const [],
  });

  final String id;
  final String name;
  final AspectRatioPreset aspectRatio;
  final String updatedAtLabel;
  final List<VideoClip> videoClips;
  final List<AudioClip> audioClips;
  final List<TextOverlay> textOverlays;

  int get totalDurationMs {
    var maxEnd = 0;
    for (final clip in videoClips) {
      final end = clip.timelineStartMs + clip.effectiveDurationMs;
      if (end > maxEnd) maxEnd = end;
    }
    for (final audio in audioClips) {
      final end = audio.startMs + audio.durationMs;
      if (end > maxEnd) maxEnd = end;
    }
    for (final overlay in textOverlays) {
      final end = overlay.startMs + overlay.durationMs;
      if (end > maxEnd) maxEnd = end;
    }
    return maxEnd;
  }

  VideoProject copyWith({
    String? id,
    String? name,
    AspectRatioPreset? aspectRatio,
    String? updatedAtLabel,
    List<VideoClip>? videoClips,
    List<AudioClip>? audioClips,
    List<TextOverlay>? textOverlays,
  }) {
    return VideoProject(
      id: id ?? this.id,
      name: name ?? this.name,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      updatedAtLabel: updatedAtLabel ?? this.updatedAtLabel,
      videoClips: videoClips ?? this.videoClips,
      audioClips: audioClips ?? this.audioClips,
      textOverlays: textOverlays ?? this.textOverlays,
    );
  }
}

class ExportConfig {
  const ExportConfig({
    this.resolutionHeight = 1080,
    this.fps = 30,
    this.bitrateMbps = 10,
    this.useHardwareCodec = true,
  });

  final int resolutionHeight;
  final int fps;
  final int bitrateMbps;
  final bool useHardwareCodec;

  ExportConfig copyWith({
    int? resolutionHeight,
    int? fps,
    int? bitrateMbps,
    bool? useHardwareCodec,
  }) {
    return ExportConfig(
      resolutionHeight: resolutionHeight ?? this.resolutionHeight,
      fps: fps ?? this.fps,
      bitrateMbps: bitrateMbps ?? this.bitrateMbps,
      useHardwareCodec: useHardwareCodec ?? this.useHardwareCodec,
    );
  }
}

class EngineProbeResult {
  const EngineProbeResult({
    required this.width,
    required this.height,
    required this.durationMs,
    required this.fps,
    required this.codecName,
    required this.ffmpegVersion,
    required this.isNativeLoaded,
  });

  final int width;
  final int height;
  final int durationMs;
  final double fps;
  final String codecName;
  final String ffmpegVersion;
  final bool isNativeLoaded;
}
