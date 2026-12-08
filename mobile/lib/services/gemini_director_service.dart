/// Descripción del archivo:
/// Cliente orquestador del lado móvil que se comunica con el servidor Express
/// (`/api/ai/director` y `/api/ai/subagent` con Gemini).
/// Regla estricta de aislamiento:
/// - Únicamente `/api/ai/director` recibe la petición original del usuario.
/// - Cada llamada a `/api/ai/subagent` envía exclusivamente su perfil, su única
///   misión delegada, el resumen de la línea de tiempo y capturas de pantalla
///   si aplica, aplicando luego las acciones devueltas sobre `EditorController`.

import 'dart:convert';
import 'dart:io';

import '../models/project_models.dart';
import '../state/editor_controller.dart';
import 'platform_media_service.dart';

class DirectorRunReport {
  const DirectorRunReport({
    required this.directorSummary,
    required this.createdAgents,
    required this.steps,
  });

  final String directorSummary;
  final List<AgentProfile> createdAgents;
  final List<DirectorExecutionStep> steps;
}

class GeminiDirectorService {
  const GeminiDirectorService({
    this.mediaService = const PlatformMediaService(),
  });

  final PlatformMediaService mediaService;

  Future<DirectorRunReport> runDirectorWorkflow({
    required EditorController controller,
    required String userPrompt,
    required bool includeScreenshots,
  }) async {
    final baseUrl = controller.aiServerUrl.replaceAll(RegExp(r'/+$'), '');
    final project = controller.activeProject;

    final screenshots = includeScreenshots
        ? await mediaService.captureTimelineScreenshots(project)
        : <CapturedFrameShot>[];

    final directorPayload = {
      'userPrompt': userPrompt,
      'timelineSummary': _buildTimelineSummary(controller),
      'availableSubagents': controller.agents.map((a) => a.toJson()).toList(),
      'frameScreenshots': screenshots.map((s) => s.toJson()).toList(),
    };

    final planJson = await _postJson('$baseUrl/api/ai/director', directorPayload);

    final directorSummary =
        (planJson['directorSummary'] ?? 'Plan completado.').toString();

    final createdAgents = <AgentProfile>[];
    final rawCreated = planJson['createdSubagents'] as List<dynamic>? ?? [];
    for (final entry in rawCreated) {
      if (entry is Map<String, dynamic>) {
        final agent = AgentProfile.fromJson(entry, createdBy: 'Director');
        createdAgents.add(agent);
        controller.registerAgent(agent);
      }
    }

    final steps = <DirectorExecutionStep>[];
    final rawTasks = planJson['delegatedTasks'] as List<dynamic>? ?? [];

    for (final taskRaw in rawTasks) {
      if (taskRaw is! Map<String, dynamic>) continue;
      final targetId = (taskRaw['targetSubagentId'] ?? '').toString();
      final mission = (taskRaw['mission'] ?? '').toString();
      final inspectTs = (taskRaw['inspectFrameTimestampsMs'] as List<dynamic>? ?? [])
          .map((e) => int.tryParse(e.toString()) ?? -1)
          .where((e) => e >= 0)
          .toSet();

      final profile = controller.findAgentById(targetId) ??
          controller.agents.first;

      final taskShots = inspectTs.isEmpty
          ? screenshots
          : screenshots
              .where((s) => inspectTs.contains(s.timestampMs))
              .toList();

      // NUNCA enviamos userPrompt al endpoint del subagente: solo su misión única.
      final subagentPayload = {
        'subagentProfile': profile.toJson(),
        'mission': mission,
        'timelineSummary': _buildTimelineSummary(controller),
        'frameScreenshots': taskShots.map((s) => s.toJson()).toList(),
      };

      final subResult =
          await _postJson('$baseUrl/api/ai/subagent', subagentPayload);
      final rawActions = subResult['actions'] as List<dynamic>? ?? [];
      final appliedDescriptions = <String>[];

      for (final act in rawActions) {
        if (act is! Map<String, dynamic>) continue;
        final toolName = (act['toolName'] ?? '').toString();
        final args =
            (act['args'] as Map<String, dynamic>?) ?? <String, dynamic>{};
        final desc = _applyToolAction(controller, toolName, args);
        if (desc != null) {
          appliedDescriptions.add(desc);
        }
      }

      steps.add(
        DirectorExecutionStep(
          subagentName: profile.name,
          mission: mission,
          actionsApplied: appliedDescriptions,
          usedScreenshots: taskShots.isNotEmpty,
        ),
      );
    }

    return DirectorRunReport(
      directorSummary: directorSummary,
      createdAgents: createdAgents,
      steps: steps,
    );
  }

  Map<String, dynamic> _buildTimelineSummary(EditorController controller) {
    final p = controller.activeProject;
    return {
      'projectName': p.name,
      'aspectRatio': p.aspectRatio.label,
      'totalDurationMs': p.totalDurationMs,
      'playheadMs': controller.playheadMs,
      'clips': [
        for (var i = 0; i < p.videoClips.length; i++)
          {
            'index': i,
            'id': p.videoClips[i].id,
            'title': p.videoClips[i].title,
            'timelineStartMs': p.videoClips[i].timelineStartMs,
            'effectiveDurationMs': p.videoClips[i].effectiveDurationMs,
            'trimStartMs': p.videoClips[i].trimStartMs,
            'trimEndMs': p.videoClips[i].trimEndMs,
            'sourceDurationMs': p.videoClips[i].sourceDurationMs,
            'speed': p.videoClips[i].speed,
            'filter': p.videoClips[i].filter.label,
            'transitionAfter': p.videoClips[i].transitionAfter.xfadeName,
            'transitionDurationMs': p.videoClips[i].transitionDurationMs,
          },
      ],
      'textOverlays': [
        for (final t in p.textOverlays)
          {
            'id': t.id,
            'text': t.text,
            'startMs': t.startMs,
            'durationMs': t.durationMs,
          },
      ],
    };
  }

  String? _applyToolAction(
    EditorController controller,
    String toolName,
    Map<String, dynamic> args,
  ) {
    switch (toolName) {
      case 'add_text_overlay':
        final text = (args['text'] ?? '').toString().trim();
        if (text.isEmpty) return null;
        final startMs = (args['startMs'] as num?)?.round() ?? 0;
        final durationMs = (args['durationMs'] as num?)?.round() ?? 2500;
        final yNorm = (args['yNormalized'] as num?)?.toDouble() ?? 0.78;
        final fontSize = (args['fontSize'] as num?)?.toDouble() ?? 24.0;
        final colorInt = _parseHexColor((args['colorHex'] ?? '#FFFFFF').toString());
        controller.addStyledTextOverlay(
          text: text,
          startMs: startMs,
          durationMs: durationMs,
          yNormalized: yNorm,
          fontSize: fontSize,
          colorValue: colorInt,
        );
        return 'Texto "$text" en ${startMs}ms';

      case 'set_clip_transition':
        final idx = (args['afterClipIndex'] as num?)?.round() ?? 0;
        final typeRaw = (args['transitionType'] ?? 'fade').toString();
        final durMs = (args['durationMs'] as num?)?.round() ?? 600;
        final preset = TransitionPreset.fromName(typeRaw);
        controller.setClipTransition(idx, preset, durationMs: durMs);
        return 'Transición ${preset.label} tras clip #$idx (${durMs}ms)';

      case 'split_clip_at':
        final ms = (args['playheadMs'] as num?)?.round() ?? 0;
        controller.seekTo(ms);
        final ok = controller.splitAtPlayhead();
        return ok ? 'Corte en ${ms}ms' : null;

      case 'trim_clip':
        final idx = (args['clipIndex'] as num?)?.round() ?? 0;
        final startMs = (args['trimStartMs'] as num?)?.round() ?? 0;
        final endMs = (args['trimEndMs'] as num?)?.round() ?? 3000;
        if (idx >= 0 && idx < controller.activeProject.videoClips.length) {
          controller.selectClip(controller.activeProject.videoClips[idx].id);
          controller.trimSelectedClip(trimStartMs: startMs, trimEndMs: endMs);
          return 'Recorte clip #$idx [$startMs..$endMs]';
        }
        return null;

      case 'set_clip_speed':
        final idx = (args['clipIndex'] as num?)?.round() ?? 0;
        final speed = (args['speed'] as num?)?.toDouble() ?? 1.0;
        if (idx >= 0 && idx < controller.activeProject.videoClips.length) {
          controller.selectClip(controller.activeProject.videoClips[idx].id);
          controller.updateSelectedClipSpeed(speed);
          return 'Velocidad ${speed.toStringAsFixed(2)}x en clip #$idx';
        }
        return null;

      case 'apply_color_filter':
        final idx = (args['clipIndex'] as num?)?.round() ?? 0;
        final filterRaw = (args['filterName'] ?? 'none').toString().toLowerCase();
        final filter = ColorFilterPreset.values.firstWhere(
          (f) => f.name.toLowerCase() == filterRaw,
          orElse: () => ColorFilterPreset.vivid,
        );
        if (idx >= 0 && idx < controller.activeProject.videoClips.length) {
          controller.selectClip(controller.activeProject.videoClips[idx].id);
          controller.updateSelectedClipFilter(filter);
          return 'Filtro ${filter.label} en clip #$idx';
        }
        return null;

      default:
        return null;
    }
  }

  int _parseHexColor(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      return int.tryParse('FF$cleaned', radix: 16) ?? 0xFFFFFFFF;
    }
    return 0xFFFFFFFF;
  }

  Future<Map<String, dynamic>> _postJson(
    String url,
    Map<String, dynamic> body,
  ) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 25);
    try {
      final request = await client.postUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.write(jsonEncode(body));
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Respuesta inválida del servidor IA');
      }
      if (response.statusCode >= 400) {
        throw Exception(decoded['error'] ?? 'Error HTTP ${response.statusCode}');
      }
      return decoded;
    } finally {
      client.close(force: true);
    }
  }
}
