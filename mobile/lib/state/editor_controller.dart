/// Descripción del archivo:
/// Controlador central de estado del editor (`ChangeNotifier`).
/// Administra proyectos, historial Undo/Redo, reproducción, corte/recorte,
/// transiciones entre clips, textos estilizados, filtros y el registro de
/// subagentes disponibles (integrados, creados por el usuario o por el Director).

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/project_models.dart';

class EditorController extends ChangeNotifier {
  EditorController() {
    _projects = _buildInitialSampleProjects();
    _activeProject = _projects.first;
    _agents = _buildDefaultSubagents();
  }

  late List<VideoProject> _projects;
  late VideoProject _activeProject;
  late List<AgentProfile> _agents;

  final List<VideoProject> _undoStack = [];
  final List<VideoProject> _redoStack = [];

  int _playheadMs = 0;
  bool _isPlaying = false;
  String? _selectedClipId;
  String? _selectedOverlayId;
  double _timelineZoom = 1.0;
  Timer? _playbackTimer;

  // Preferencias globales de estudio
  int _defaultFps = 30;
  int _defaultResolution = 1080;
  bool _hardwareAcceleration = true;
  String _aiServerUrl = const String.fromEnvironment(
    'VELOCUT_AI_URL',
    defaultValue:
        'https://ais-dev-us6ktrbj3qtjz67lppjs4v-424579945257.us-east1.run.app',
  );

  List<VideoProject> get projects => List.unmodifiable(_projects);
  VideoProject get activeProject => _activeProject;
  List<AgentProfile> get agents => List.unmodifiable(_agents);
  int get playheadMs => _playheadMs;
  bool get isPlaying => _isPlaying;
  String? get selectedClipId => _selectedClipId;
  String? get selectedOverlayId => _selectedOverlayId;
  double get timelineZoom => _timelineZoom;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  int get defaultFps => _defaultFps;
  int get defaultResolution => _defaultResolution;
  bool get hardwareAcceleration => _hardwareAcceleration;
  String get aiServerUrl => _aiServerUrl;

  VideoClip? get selectedClip {
    if (_selectedClipId == null) return null;
    for (final clip in _activeProject.videoClips) {
      if (clip.id == _selectedClipId) return clip;
    }
    return null;
  }

  AgentProfile? findAgentById(String id) {
    for (final agent in _agents) {
      if (agent.id == id) return agent;
    }
    return null;
  }

  void registerAgent(AgentProfile agent) {
    final existingIdx = _agents.indexWhere((a) => a.id == agent.id);
    if (existingIdx >= 0) {
      final copy = [..._agents];
      copy[existingIdx] = agent;
      _agents = copy;
    } else {
      _agents = [..._agents, agent];
    }
    notifyListeners();
  }

  void deleteCustomAgent(String id) {
    _agents = _agents.where((a) => a.isBuiltIn || a.id != id).toList();
    notifyListeners();
  }

  void updatePreferences({
    int? defaultFps,
    int? defaultResolution,
    bool? hardwareAcceleration,
    String? aiServerUrl,
  }) {
    if (defaultFps != null) _defaultFps = defaultFps;
    if (defaultResolution != null) _defaultResolution = defaultResolution;
    if (hardwareAcceleration != null) {
      _hardwareAcceleration = hardwareAcceleration;
    }
    if (aiServerUrl != null && aiServerUrl.trim().isNotEmpty) {
      _aiServerUrl = aiServerUrl.trim();
    }
    notifyListeners();
  }

  void openProject(String projectId) {
    pause();
    final found = _projects.where((p) => p.id == projectId).firstOrNull;
    if (found == null) return;
    _activeProject = found;
    _undoStack.clear();
    _redoStack.clear();
    _playheadMs = 0;
    _selectedClipId =
        found.videoClips.isNotEmpty ? found.videoClips.first.id : null;
    _selectedOverlayId = null;
    notifyListeners();
  }

  VideoProject createNewProject({
    required String name,
    AspectRatioPreset aspectRatio = AspectRatioPreset.vertical9x16,
  }) {
    pause();
    final id = 'proj_${DateTime.now().millisecondsSinceEpoch}';
    final created = VideoProject(
      id: id,
      name: name,
      aspectRatio: aspectRatio,
      updatedAtLabel: 'Ahora mismo',
      videoClips: [
        VideoClip(
          id: 'clip_${id}_1',
          title: 'Escena principal',
          sourcePath: '',
          sourceDurationMs: 6000,
          trimStartMs: 0,
          trimEndMs: 6000,
          timelineStartMs: 0,
        ),
      ],
    );
    _projects = [created, ..._projects];
    _activeProject = created;
    _undoStack.clear();
    _redoStack.clear();
    _playheadMs = 0;
    _selectedClipId = created.videoClips.first.id;
    notifyListeners();
    return created;
  }

  void duplicateProject(String projectId) {
    final source = _projects.where((p) => p.id == projectId).firstOrNull;
    if (source == null) return;
    final copy = source.copyWith(
      id: 'proj_${DateTime.now().millisecondsSinceEpoch}',
      name: '${source.name} (Copia)',
      updatedAtLabel: 'Duplicado ahora',
    );
    _projects = [copy, ..._projects];
    notifyListeners();
  }

  void deleteProject(String projectId) {
    _projects = _projects.where((p) => p.id != projectId).toList();
    if (_activeProject.id == projectId && _projects.isNotEmpty) {
      _activeProject = _projects.first;
    }
    notifyListeners();
  }

  void selectClip(String? clipId) {
    _selectedClipId = clipId;
    _selectedOverlayId = null;
    notifyListeners();
  }

  void selectOverlay(String? overlayId) {
    _selectedOverlayId = overlayId;
    _selectedClipId = null;
    notifyListeners();
  }

  void setTimelineZoom(double zoom) {
    _timelineZoom = zoom.clamp(0.5, 3.0);
    notifyListeners();
  }

  void seekTo(int ms) {
    final maxMs = _activeProject.totalDurationMs;
    _playheadMs = ms.clamp(0, maxMs > 0 ? maxMs : 0);
    notifyListeners();
  }

  void togglePlayback() {
    if (_isPlaying) {
      pause();
    } else {
      play();
    }
  }

  void play() {
    if (_activeProject.totalDurationMs <= 0) return;
    if (_playheadMs >= _activeProject.totalDurationMs) {
      _playheadMs = 0;
    }
    _isPlaying = true;
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      final next = _playheadMs + 33;
      if (next >= _activeProject.totalDurationMs) {
        _playheadMs = _activeProject.totalDurationMs;
        pause();
      } else {
        _playheadMs = next;
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void pause() {
    _isPlaying = false;
    _playbackTimer?.cancel();
    _playbackTimer = null;
    notifyListeners();
  }

  void _commitProjectChange(VideoProject updated) {
    _undoStack.add(_activeProject);
    _redoStack.clear();
    _activeProject = _repackVideoTimeline(updated);
    _projects = _projects
        .map((p) => p.id == _activeProject.id ? _activeProject : p)
        .toList();
    notifyListeners();
  }

  /// Recalcula posiciones secuenciales sin huecos y limpia transiciones en el último clip.
  VideoProject _repackVideoTimeline(VideoProject project) {
    var cursor = 0;
    final packed = <VideoClip>[];
    for (var i = 0; i < project.videoClips.length; i++) {
      final clip = project.videoClips[i];
      final isLast = i == project.videoClips.length - 1;
      packed.add(
        clip.copyWith(
          timelineStartMs: cursor,
          transitionAfter: isLast ? TransitionPreset.none : clip.transitionAfter,
          transitionDurationMs: isLast ? 0 : clip.transitionDurationMs,
        ),
      );
      cursor += clip.effectiveDurationMs;
    }
    return project.copyWith(
      videoClips: packed,
      updatedAtLabel: 'Editado recientemente',
    );
  }

  void undo() {
    if (_undoStack.isEmpty) return;
    pause();
    _redoStack.add(_activeProject);
    _activeProject = _undoStack.removeLast();
    _projects = _projects
        .map((p) => p.id == _activeProject.id ? _activeProject : p)
        .toList();
    notifyListeners();
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    pause();
    _undoStack.add(_activeProject);
    _activeProject = _redoStack.removeLast();
    _projects = _projects
        .map((p) => p.id == _activeProject.id ? _activeProject : p)
        .toList();
    notifyListeners();
  }

  void setAspectRatio(AspectRatioPreset preset) {
    _commitProjectChange(_activeProject.copyWith(aspectRatio: preset));
  }

  void addVideoClip({
    required String title,
    required String sourcePath,
    required int durationMs,
    int width = 1080,
    int height = 1920,
  }) {
    final safeDuration = durationMs.clamp(500, 3600000);
    final newClip = VideoClip(
      id: 'clip_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      sourcePath: sourcePath,
      sourceDurationMs: safeDuration,
      trimStartMs: 0,
      trimEndMs: safeDuration,
      width: width,
      height: height,
    );
    _selectedClipId = newClip.id;
    _commitProjectChange(
      _activeProject.copyWith(
        videoClips: [..._activeProject.videoClips, newClip],
      ),
    );
  }

  void setClipTransition(
    int afterClipIndex,
    TransitionPreset transition, {
    int durationMs = 600,
  }) {
    final clips = _activeProject.videoClips;
    if (afterClipIndex < 0 || afterClipIndex >= clips.length - 1) {
      return;
    }
    final clipA = clips[afterClipIndex];
    final clipB = clips[afterClipIndex + 1];
    final minDur = clipA.effectiveDurationMs < clipB.effectiveDurationMs
        ? clipA.effectiveDurationMs
        : clipB.effectiveDurationMs;
    final maxAllowed = (minDur ~/ 2).clamp(250, 1500);
    final safeDuration = transition == TransitionPreset.none
        ? 0
        : durationMs.clamp(250, maxAllowed);

    final updated = [
      for (var i = 0; i < clips.length; i++)
        i == afterClipIndex
            ? clips[i].copyWith(
                transitionAfter: transition,
                transitionDurationMs: safeDuration,
              )
            : clips[i],
    ];
    _commitProjectChange(_activeProject.copyWith(videoClips: updated));
  }

  /// Divide el clip bajo el cabezal en dos segmentos independientes.
  bool splitAtPlayhead() {
    for (var i = 0; i < _activeProject.videoClips.length; i++) {
      final clip = _activeProject.videoClips[i];
      final start = clip.timelineStartMs;
      final end = start + clip.effectiveDurationMs;
      if (_playheadMs > start + 150 && _playheadMs < end - 150) {
        final offsetInTimeline = _playheadMs - start;
        final offsetInSource = (offsetInTimeline * clip.speed).round();
        final splitSourcePoint = clip.trimStartMs + offsetInSource;

        final leftClip = clip.copyWith(
          trimEndMs: splitSourcePoint,
          transitionAfter: TransitionPreset.none,
          transitionDurationMs: 0,
        );
        final rightClip = clip.copyWith(
          id: 'clip_${DateTime.now().millisecondsSinceEpoch}',
          title: '${clip.title} (2)',
          trimStartMs: splitSourcePoint,
        );

        final updatedList = [..._activeProject.videoClips];
        updatedList.replaceRange(i, i + 1, [leftClip, rightClip]);
        _selectedClipId = rightClip.id;
        _commitProjectChange(_activeProject.copyWith(videoClips: updatedList));
        return true;
      }
    }
    return false;
  }

  void updateSelectedClipSpeed(double speed) {
    final target = selectedClip;
    if (target == null) return;
    final clamped = speed.clamp(0.25, 4.0);
    final updated = _activeProject.videoClips
        .map((c) => c.id == target.id ? c.copyWith(speed: clamped) : c)
        .toList();
    _commitProjectChange(_activeProject.copyWith(videoClips: updated));
  }

  void updateSelectedClipVolume(double volume) {
    final target = selectedClip;
    if (target == null) return;
    final clamped = volume.clamp(0.0, 2.0);
    final updated = _activeProject.videoClips
        .map((c) => c.id == target.id ? c.copyWith(volume: clamped) : c)
        .toList();
    _commitProjectChange(_activeProject.copyWith(videoClips: updated));
  }

  void updateSelectedClipFilter(ColorFilterPreset filter) {
    final target = selectedClip;
    if (target == null) return;
    final updated = _activeProject.videoClips
        .map((c) => c.id == target.id ? c.copyWith(filter: filter) : c)
        .toList();
    _commitProjectChange(_activeProject.copyWith(videoClips: updated));
  }

  void trimSelectedClip({required int trimStartMs, required int trimEndMs}) {
    final target = selectedClip;
    if (target == null) return;
    final safeStart = trimStartMs.clamp(0, target.sourceDurationMs - 200);
    final safeEnd = trimEndMs.clamp(safeStart + 200, target.sourceDurationMs);
    final updated = _activeProject.videoClips
        .map(
          (c) => c.id == target.id
              ? c.copyWith(trimStartMs: safeStart, trimEndMs: safeEnd)
              : c,
        )
        .toList();
    _commitProjectChange(_activeProject.copyWith(videoClips: updated));
  }

  void deleteSelectedClip() {
    if (_selectedClipId == null || _activeProject.videoClips.length <= 1) {
      return;
    }
    final remaining = _activeProject.videoClips
        .where((c) => c.id != _selectedClipId)
        .toList();
    _selectedClipId = remaining.isNotEmpty ? remaining.first.id : null;
    _commitProjectChange(_activeProject.copyWith(videoClips: remaining));
  }

  void addTextOverlay(String text, {int durationMs = 2500}) {
    addStyledTextOverlay(
      text: text,
      startMs: _playheadMs,
      durationMs: durationMs,
    );
  }

  void addStyledTextOverlay({
    required String text,
    required int startMs,
    int durationMs = 2500,
    double yNormalized = 0.78,
    double fontSize = 24,
    int colorValue = 0xFFFFFFFF,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final overlay = TextOverlay(
      id: 'txt_${DateTime.now().millisecondsSinceEpoch}_${_activeProject.textOverlays.length}',
      text: trimmed,
      startMs: startMs.clamp(0, 3600000),
      durationMs: durationMs.clamp(500, 15000),
      fontSize: fontSize.clamp(14.0, 48.0),
      colorValue: colorValue,
      yNormalized: yNormalized.clamp(0.12, 0.88),
    );
    _selectedOverlayId = overlay.id;
    _commitProjectChange(
      _activeProject.copyWith(
        textOverlays: [..._activeProject.textOverlays, overlay],
      ),
    );
  }

  void addAudioTrackClip({required String title, required String sourcePath}) {
    final audio = AudioClip(
      id: 'aud_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      sourcePath: sourcePath,
      startMs: _playheadMs,
      durationMs: 4000,
    );
    _commitProjectChange(
      _activeProject.copyWith(
        audioClips: [..._activeProject.audioClips, audio],
      ),
    );
  }

  List<AgentProfile> _buildDefaultSubagents() {
    return const [
      AgentProfile(
        id: 'sub_textos',
        name: 'Tipógrafo',
        role: 'Especialista en textos y títulos',
        instructions:
            'Coloca textos breves, contrastados y legibles evitando tapar los bordes extremos del lienzo.',
        allowedTools: [EditorToolKey.addTextOverlay],
        isBuiltIn: true,
        createdBy: 'Sistema',
      ),
      AgentProfile(
        id: 'sub_transiciones',
        name: 'Maestro de Transiciones',
        role: 'Especialista en xfade de FFmpeg',
        instructions:
            'Conecta clips adyacentes con transiciones suaves (`fade`, `slideup`, `wipeleft`, `dissolve`) entre 350ms y 900ms.',
        allowedTools: [EditorToolKey.setClipTransition],
        isBuiltIn: true,
        createdBy: 'Sistema',
      ),
      AgentProfile(
        id: 'sub_montaje',
        name: 'Editor de Ritmo',
        role: 'Especialista en cortes, velocidad y color',
        instructions:
            'Ejecuta cortes precisos, ajusta velocidad o aplica filtros de color según la misión exacta recibida.',
        allowedTools: [
          EditorToolKey.splitClipAt,
          EditorToolKey.trimClip,
          EditorToolKey.setClipSpeed,
          EditorToolKey.applyColorFilter,
        ],
        isBuiltIn: true,
        createdBy: 'Sistema',
      ),
    ];
  }

  List<VideoProject> _buildInitialSampleProjects() {
    return [
      const VideoProject(
        id: 'demo_reel_1',
        name: 'Vlog Urbano Nocturno',
        aspectRatio: AspectRatioPreset.vertical9x16,
        updatedAtLabel: 'Hace 15 min',
        videoClips: [
          VideoClip(
            id: 'clip_a1',
            title: 'Toma Metro',
            sourcePath: '',
            sourceDurationMs: 4500,
            trimStartMs: 0,
            trimEndMs: 4500,
            timelineStartMs: 0,
            filter: ColorFilterPreset.cinema,
            transitionAfter: TransitionPreset.fade,
            transitionDurationMs: 600,
          ),
          VideoClip(
            id: 'clip_a2',
            title: 'Luces Neón',
            sourcePath: '',
            sourceDurationMs: 5200,
            trimStartMs: 0,
            trimEndMs: 5200,
            timelineStartMs: 4500,
            speed: 1.25,
            filter: ColorFilterPreset.vivid,
          ),
        ],
        audioClips: [
          AudioClip(
            id: 'aud_a1',
            title: 'Synthwave Beat 118 BPM',
            sourcePath: '',
            startMs: 0,
            durationMs: 8500,
          ),
        ],
        textOverlays: [
          TextOverlay(
            id: 'txt_a1',
            text: 'Noche en la ciudad',
            startMs: 500,
            durationMs: 3200,
          ),
        ],
      ),
      const VideoProject(
        id: 'demo_cine_2',
        name: 'Resumen Viaje Costa',
        aspectRatio: AspectRatioPreset.landscape16x9,
        updatedAtLabel: 'Ayer',
        videoClips: [
          VideoClip(
            id: 'clip_b1',
            title: 'Amanecer Dron',
            sourcePath: '',
            sourceDurationMs: 7000,
            trimStartMs: 0,
            trimEndMs: 7000,
            timelineStartMs: 0,
            filter: ColorFilterPreset.warm,
          ),
        ],
      ),
    ];
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }
}
