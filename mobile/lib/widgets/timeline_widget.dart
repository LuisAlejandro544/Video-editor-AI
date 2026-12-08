/// Descripción del archivo:
/// Widget modular de línea de tiempo multipista (Video con transiciones, Audio y Texto).
/// Permite desplazar el cabezal, seleccionar clips, configurar transiciones entre
/// clips mediante popup y hacer zoom horizontal.

import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';
import '../utils/time_formatter.dart';

class TimelineWidget extends StatelessWidget {
  const TimelineWidget({
    super.key,
    required this.controller,
    required this.onAddClipPressed,
  });

  final EditorController controller;
  final VoidCallback onAddClipPressed;

  static const double _basePixelsPerSecond = 52.0;

  @override
  Widget build(BuildContext context) {
    final project = controller.activeProject;
    final pxPerMs =
        (_basePixelsPerSecond * controller.timelineZoom) / 1000.0;
    final totalMs = project.totalDurationMs < 6000
        ? 6000
        : project.totalDurationMs + 2000;
    final trackWidth = (totalMs * pxPerMs).clamp(360.0, 4800.0);
    final playheadX = controller.playheadMs * pxPerMs;

    return Container(
      decoration: const BoxDecoration(
        color: StudioColors.surfacePanel,
        border: Border(
          top: BorderSide(color: StudioColors.borderSubtle, width: 1),
          bottom: BorderSide(color: StudioColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        children: [
          _TimelineHeaderBar(
            controller: controller,
            onAddClipPressed: onAddClipPressed,
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (details) {
                  final targetMs = (details.localPosition.dx / pxPerMs).round();
                  controller.seekTo(targetMs);
                },
                onHorizontalDragUpdate: (details) {
                  final targetMs = (details.localPosition.dx / pxPerMs).round();
                  controller.seekTo(targetMs);
                },
                child: SizedBox(
                  width: trackWidth,
                  child: Stack(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _TimeRuler(
                            totalMs: totalMs,
                            pxPerMs: pxPerMs,
                          ),
                          const SizedBox(height: 8),
                          _VideoTrackRow(
                            clips: project.videoClips,
                            selectedClipId: controller.selectedClipId,
                            pxPerMs: pxPerMs,
                            onSelectClip: controller.selectClip,
                            onTransitionTap: (clipIdx) =>
                                _showTransitionPopup(context, clipIdx),
                          ),
                          const SizedBox(height: 8),
                          _AudioTrackRow(
                            audioClips: project.audioClips,
                            pxPerMs: pxPerMs,
                          ),
                          const SizedBox(height: 8),
                          _TextTrackRow(
                            overlays: project.textOverlays,
                            selectedOverlayId: controller.selectedOverlayId,
                            pxPerMs: pxPerMs,
                            onSelectOverlay: controller.selectOverlay,
                          ),
                        ],
                      ),
                      Positioned(
                        left: playheadX.clamp(0.0, trackWidth - 2),
                        top: 0,
                        bottom: 0,
                        child: IgnorePointer(
                          child: Column(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: const BoxDecoration(
                                  color: StudioColors.cyanAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Expanded(
                                child: Container(
                                  width: 2,
                                  color: StudioColors.cyanAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showTransitionPopup(BuildContext context, int clipIndex) {
    final clip = controller.activeProject.videoClips[clipIndex];
    var selected = clip.transitionAfter;
    var durMs =
        clip.transitionDurationMs > 0 ? clip.transitionDurationMs : 600;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: StudioColors.surfacePanel,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Transición tras "${clip.title}" (FFmpeg xfade)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: TransitionPreset.values.map((preset) {
                      return ChoiceChip(
                        label: Text(preset.label),
                        selected: selected == preset,
                        onSelected: (_) =>
                            setModalState(() => selected = preset),
                      );
                    }).toList(),
                  ),
                  if (selected != TransitionPreset.none) ...[
                    const SizedBox(height: 12),
                    Text('Duración: ${durMs}ms'),
                    Slider(
                      value: durMs.toDouble(),
                      min: 250,
                      max: 1500,
                      divisions: 10,
                      activeColor: StudioColors.cyanAccent,
                      onChanged: (v) =>
                          setModalState(() => durMs = v.round()),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        controller.setClipTransition(
                          clipIndex,
                          selected,
                          durationMs: durMs,
                        );
                        Navigator.pop(ctx);
                      },
                      child: const Text('Aplicar transición'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TimelineHeaderBar extends StatelessWidget {
  const _TimelineHeaderBar({
    required this.controller,
    required this.onAddClipPressed,
  });

  final EditorController controller;
  final VoidCallback onAddClipPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: const BoxDecoration(
        color: StudioColors.elevatedCard,
        border: Border(
          bottom: BorderSide(color: StudioColors.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.view_timeline_outlined,
            size: 16,
            color: StudioColors.cyanAccent,
          ),
          const SizedBox(width: 6),
          Text(
            '${formatTimecode(controller.playheadMs)} / ${formatTimecode(controller.activeProject.totalDurationMs)}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const Spacer(),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Alejar línea de tiempo',
            onPressed: () =>
                controller.setTimelineZoom(controller.timelineZoom - 0.25),
            icon: const Icon(Icons.zoom_out, size: 18),
          ),
          Text(
            '${(controller.timelineZoom * 100).round()}%',
            style: const TextStyle(
              fontSize: 11,
              color: StudioColors.textSecondary,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Acercar línea de tiempo',
            onPressed: () =>
                controller.setTimelineZoom(controller.timelineZoom + 0.25),
            icon: const Icon(Icons.zoom_in, size: 18),
          ),
          const SizedBox(width: 6),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 30),
              backgroundColor: StudioColors.cyanAccent,
              foregroundColor: const Color(0xFF041016),
            ),
            onPressed: onAddClipPressed,
            icon: const Icon(Icons.add, size: 16),
            label: const Text(
              'Clip',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeRuler extends StatelessWidget {
  const _TimeRuler({
    required this.totalMs,
    required this.pxPerMs,
  });

  final int totalMs;
  final double pxPerMs;

  @override
  Widget build(BuildContext context) {
    final secondsCount = (totalMs / 1000).ceil();
    return SizedBox(
      height: 20,
      child: Stack(
        children: [
          for (var s = 0; s <= secondsCount; s++)
            Positioned(
              left: s * 1000 * pxPerMs,
              top: 0,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 1,
                    height: 8,
                    color: StudioColors.textMuted,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${s}s',
                    style: const TextStyle(
                      fontSize: 10,
                      color: StudioColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _VideoTrackRow extends StatelessWidget {
  const _VideoTrackRow({
    required this.clips,
    required this.selectedClipId,
    required this.pxPerMs,
    required this.onSelectClip,
    required this.onTransitionTap,
  });

  final List<VideoClip> clips;
  final String? selectedClipId;
  final double pxPerMs;
  final ValueChanged<String> onSelectClip;
  final ValueChanged<int> onTransitionTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: Stack(
        children: [
          for (var i = 0; i < clips.length; i++) ...[
            Positioned(
              left: clips[i].timelineStartMs * pxPerMs,
              width: (clips[i].effectiveDurationMs * pxPerMs)
                  .clamp(42.0, 2000.0),
              top: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: () => onSelectClip(clips[i].id),
                child: Container(
                  margin: const EdgeInsets.only(right: 2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: StudioColors.videoTrackBlock,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: clips[i].id == selectedClipId
                          ? StudioColors.cyanAccent
                          : StudioColors.borderSubtle,
                      width: clips[i].id == selectedClipId ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        clips[i].title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: StudioColors.textPrimary,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            '${clips[i].speed.toStringAsFixed(2)}x',
                            style: const TextStyle(
                              fontSize: 10,
                              color: StudioColors.cyanAccent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            formatCompactDuration(
                              clips[i].effectiveDurationMs,
                            ),
                            style: const TextStyle(
                              fontSize: 10,
                              color: StudioColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (i < clips.length - 1)
              Positioned(
                left: ((clips[i].timelineStartMs +
                            clips[i].effectiveDurationMs) *
                        pxPerMs) -
                    13,
                top: 14,
                child: GestureDetector(
                  onTap: () => onTransitionTap(i),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: clips[i].transitionAfter == TransitionPreset.none
                          ? StudioColors.elevatedCard
                          : StudioColors.amberAccent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: StudioColors.borderSubtle,
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      Icons.compare_arrows,
                      size: 14,
                      color: clips[i].transitionAfter == TransitionPreset.none
                          ? StudioColors.textSecondary
                          : const Color(0xFF041016),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AudioTrackRow extends StatelessWidget {
  const _AudioTrackRow({
    required this.audioClips,
    required this.pxPerMs,
  });

  final List<AudioClip> audioClips;
  final double pxPerMs;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Stack(
        children: [
          if (audioClips.isEmpty)
            Container(
              width: 180,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: StudioColors.elevatedCard.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: StudioColors.borderSubtle),
              ),
              child: const Text(
                'Pista de audio vacía',
                style: TextStyle(fontSize: 11, color: StudioColors.textMuted),
              ),
            ),
          for (final audio in audioClips)
            Positioned(
              left: audio.startMs * pxPerMs,
              width: (audio.durationMs * pxPerMs).clamp(60.0, 2000.0),
              top: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: StudioColors.audioTrackBlock,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: StudioColors.emeraldOk),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.graphic_eq,
                      size: 14,
                      color: StudioColors.emeraldOk,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        audio.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TextTrackRow extends StatelessWidget {
  const _TextTrackRow({
    required this.overlays,
    required this.selectedOverlayId,
    required this.pxPerMs,
    required this.onSelectOverlay,
  });

  final List<TextOverlay> overlays;
  final String? selectedOverlayId;
  final double pxPerMs;
  final ValueChanged<String> onSelectOverlay;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: Stack(
        children: [
          if (overlays.isEmpty)
            Container(
              width: 180,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: StudioColors.elevatedCard.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: StudioColors.borderSubtle),
              ),
              child: const Text(
                'Pista de textos vacía',
                style: TextStyle(fontSize: 11, color: StudioColors.textMuted),
              ),
            ),
          for (final overlay in overlays)
            Positioned(
              left: overlay.startMs * pxPerMs,
              width: (overlay.durationMs * pxPerMs).clamp(54.0, 1400.0),
              top: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: () => onSelectOverlay(overlay.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: StudioColors.textTrackBlock,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: overlay.id == selectedOverlayId
                          ? StudioColors.amberAccent
                          : StudioColors.coralAccent,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.title,
                        size: 13,
                        color: StudioColors.amberAccent,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          overlay.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
