/// Descripción del archivo:
/// Pantalla principal del editor de video multipista.
/// Separa claramente:
/// 1) Barra superior con regreso, formato de lienzo (popup), Deshacer/Rehacer y Exportar.
/// 2) Visor previo con relación de aspecto real, texto superpuesto y filtro.
/// 3) Línea de tiempo multipista (`TimelineWidget`).
/// 4) Barra de herramientas inferior con popups modales (`EditorToolbar`).

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../services/engine_service.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';
import '../widgets/director_popup.dart';
import '../widgets/editor_toolbar.dart';
import '../widgets/timeline_widget.dart';
import 'export_screen.dart';

class EditorScreen extends StatelessWidget {
  const EditorScreen({
    super.key,
    required this.controller,
    required this.engineService,
  });

  final EditorController controller;
  final EngineService engineService;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final project = controller.activeProject;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  project.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Lienzo ${project.aspectRatio.label}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: StudioColors.textSecondary,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Director IA (Gemini)',
                onPressed: () {
                  controller.pause();
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: StudioColors.surfacePanel,
                    builder: (_) => DirectorPopup(controller: controller),
                  );
                },
                icon: const Icon(
                  Icons.auto_awesome,
                  color: StudioColors.cyanAccent,
                ),
              ),
              PopupMenuButton<AspectRatioPreset>(
                tooltip: 'Cambiar formato de lienzo',
                icon: const Icon(Icons.aspect_ratio),
                onSelected: controller.setAspectRatio,
                itemBuilder: (_) => AspectRatioPreset.values
                    .map(
                      (p) => PopupMenuItem(
                        value: p,
                        child: Text('${p.label} • ${p.subtitle}'),
                      ),
                    )
                    .toList(),
              ),
              IconButton(
                tooltip: 'Deshacer',
                onPressed: controller.canUndo ? controller.undo : null,
                icon: const Icon(Icons.undo),
              ),
              IconButton(
                tooltip: 'Rehacer',
                onPressed: controller.canRedo ? controller.redo : null,
                icon: const Icon(Icons.redo),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10, left: 4),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: StudioColors.cyanAccent,
                    foregroundColor: const Color(0xFF041016),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: () {
                    controller.pause();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ExportScreen(
                          controller: controller,
                          engineService: engineService,
                        ),
                      ),
                    );
                  },
                  child: const Text(
                    'Exportar',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                flex: 5,
                child: _PreviewViewport(controller: controller),
              ),
              _PlaybackControlsBar(controller: controller),
              Expanded(
                flex: 4,
                child: TimelineWidget(
                  controller: controller,
                  onAddClipPressed: () => _pickAndAppendVideo(context),
                ),
              ),
              EditorToolbar(
                controller: controller,
                onAddAudioPressed: () => _pickAndAppendAudio(context),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndAppendVideo(BuildContext context) async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.video);
    if (picked == null || picked.files.isEmpty) {
      // Si el usuario cancela, ofrecemos añadir una escena de prueba rápida
      if (!context.mounted) return;
      controller.addVideoClip(
        title: 'Clip Extra',
        sourcePath: '',
        durationMs: 4000,
      );
      return;
    }
    final file = picked.files.first;
    final path = file.path ?? '';
    final probe = await engineService.probeVideoFile(path);
    controller.addVideoClip(
      title: file.name,
      sourcePath: path,
      durationMs: probe.durationMs,
      width: probe.width,
      height: probe.height,
    );
  }

  Future<void> _pickAndAppendAudio(BuildContext context) async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (picked == null || picked.files.isEmpty) {
      controller.addAudioTrackClip(
        title: 'Pista Ambiente',
        sourcePath: '',
      );
      return;
    }
    final file = picked.files.first;
    controller.addAudioTrackClip(
      title: file.name,
      sourcePath: file.path ?? '',
    );
  }
}

class _PreviewViewport extends StatelessWidget {
  const _PreviewViewport({required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final project = controller.activeProject;
    final playhead = controller.playheadMs;

    VideoClip? activeClip;
    for (final clip in project.videoClips) {
      final start = clip.timelineStartMs;
      final end = start + clip.effectiveDurationMs;
      if (playhead >= start && playhead <= end) {
        activeClip = clip;
        break;
      }
    }
    activeClip ??= project.videoClips.firstOrNull;

    final visibleTexts = project.textOverlays.where((t) {
      return playhead >= t.startMs && playhead <= t.startMs + t.durationMs;
    }).toList();

    return Container(
      width: double.infinity,
      color: const Color(0xFF06080B),
      padding: const EdgeInsets.all(14),
      child: Center(
        child: AspectRatio(
          aspectRatio: project.aspectRatio.ratio,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _colorsForFilter(
                  activeClip?.filter ?? ColorFilterPreset.none,
                ),
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: StudioColors.borderSubtle),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.movie_filter_outlined,
                        size: 40,
                        color: Colors.white70,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        activeClip?.title ?? 'Sin clips',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (activeClip != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Filtro: ${activeClip.filter.label} • ${activeClip.speed.toStringAsFixed(2)}x',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                for (final overlay in visibleTexts)
                  Align(
                    alignment: Alignment(0, (overlay.yNormalized * 2) - 1),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        overlay.text,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: overlay.fontSize * 0.72,
                          fontWeight: FontWeight.w800,
                          color: Color(overlay.colorValue),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Color> _colorsForFilter(ColorFilterPreset filter) {
    return switch (filter) {
      ColorFilterPreset.none => const [Color(0xFF1A2332), Color(0xFF10151F)],
      ColorFilterPreset.vivid => const [Color(0xFF14486B), Color(0xFF3E1854)],
      ColorFilterPreset.cinema => const [Color(0xFF13262F), Color(0xFF2E1E17)],
      ColorFilterPreset.mono => const [Color(0xFF2A2D32), Color(0xFF121316)],
      ColorFilterPreset.warm => const [Color(0xFF4B2817), Color(0xFF231612)],
    };
  }
}

class _PlaybackControlsBar extends StatelessWidget {
  const _PlaybackControlsBar({required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      color: StudioColors.obsidianBg,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: 'Ir al inicio',
            onPressed: () => controller.seekTo(0),
            icon: const Icon(Icons.skip_previous, size: 22),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: StudioColors.cyanAccent,
              foregroundColor: const Color(0xFF041016),
            ),
            tooltip: controller.isPlaying ? 'Pausar' : 'Reproducir',
            onPressed: controller.togglePlayback,
            icon: Icon(
              controller.isPlaying ? Icons.pause : Icons.play_arrow,
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Ir al final',
            onPressed: () =>
                controller.seekTo(controller.activeProject.totalDurationMs),
            icon: const Icon(Icons.skip_next, size: 22),
          ),
        ],
      ),
    );
  }
}
