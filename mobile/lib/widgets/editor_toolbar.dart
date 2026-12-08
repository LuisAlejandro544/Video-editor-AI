/// Descripción del archivo:
/// Barra de herramientas inferior del editor con botones táctiles y popups
/// modales (BottomSheets) para Velocidad, Recorte, Audio, Texto y Filtros.
/// Mantiene la interfaz limpia evitando amontonar controles en la vista principal.

import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';
import '../utils/time_formatter.dart';

class EditorToolbar extends StatelessWidget {
  const EditorToolbar({
    super.key,
    required this.controller,
    required this.onAddAudioPressed,
  });

  final EditorController controller;
  final VoidCallback onAddAudioPressed;

  @override
  Widget build(BuildContext context) {
    final hasClip = controller.selectedClip != null;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      color: StudioColors.surfacePanel,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _ToolActionButton(
                icon: Icons.content_cut,
                label: 'Dividir',
                accent: StudioColors.cyanAccent,
                onTap: () {
                  final didSplit = controller.splitAtPlayhead();
                  if (!didSplit && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Coloca el cabezal dentro de un clip para dividirlo.',
                        ),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
              _ToolActionButton(
                icon: Icons.tune,
                label: 'Recortar',
                enabled: hasClip,
                onTap: () => _showTrimPopup(context),
              ),
              _ToolActionButton(
                icon: Icons.speed,
                label: 'Velocidad',
                enabled: hasClip,
                onTap: () => _showSpeedPopup(context),
              ),
              _ToolActionButton(
                icon: Icons.color_lens_outlined,
                label: 'Filtros',
                enabled: hasClip,
                onTap: () => _showFiltersPopup(context),
              ),
              _ToolActionButton(
                icon: Icons.title,
                label: 'Texto',
                onTap: () => _showTextPopup(context),
              ),
              _ToolActionButton(
                icon: Icons.music_note_outlined,
                label: 'Audio',
                onTap: onAddAudioPressed,
              ),
              _ToolActionButton(
                icon: Icons.volume_up_outlined,
                label: 'Volumen',
                enabled: hasClip,
                onTap: () => _showVolumePopup(context),
              ),
              _ToolActionButton(
                icon: Icons.delete_outline,
                label: 'Eliminar',
                accent: StudioColors.coralAccent,
                enabled: hasClip &&
                    controller.activeProject.videoClips.length > 1,
                onTap: controller.deleteSelectedClip,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSpeedPopup(BuildContext context) {
    final clip = controller.selectedClip;
    if (clip == null) return;
    var speed = clip.speed;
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
                    'Velocidad del clip (${speed.toStringAsFixed(2)}x)',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Slider(
                    value: speed,
                    min: 0.25,
                    max: 4.0,
                    divisions: 15,
                    activeColor: StudioColors.cyanAccent,
                    onChanged: (val) => setModalState(() => speed = val),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [0.5, 1.0, 1.5, 2.0, 3.0].map((preset) {
                      return ChoiceChip(
                        label: Text('${preset}x'),
                        selected: (speed - preset).abs() < 0.05,
                        onSelected: (_) => setModalState(() => speed = preset),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        controller.updateSelectedClipSpeed(speed);
                        Navigator.pop(ctx);
                      },
                      child: const Text('Aplicar velocidad'),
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

  void _showTrimPopup(BuildContext context) {
    final clip = controller.selectedClip;
    if (clip == null) return;
    var range = RangeValues(
      clip.trimStartMs.toDouble(),
      clip.trimEndMs.toDouble(),
    );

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
                    'Recortar "${clip.title}"',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Inicio: ${formatTimecode(range.start.round())}   Fin: ${formatTimecode(range.end.round())}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: StudioColors.textSecondary,
                    ),
                  ),
                  RangeSlider(
                    values: range,
                    min: 0,
                    max: clip.sourceDurationMs.toDouble(),
                    activeColor: StudioColors.cyanAccent,
                    onChanged: (values) {
                      if (values.end - values.start >= 250) {
                        setModalState(() => range = values);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        controller.trimSelectedClip(
                          trimStartMs: range.start.round(),
                          trimEndMs: range.end.round(),
                        );
                        Navigator.pop(ctx);
                      },
                      child: const Text('Guardar recorte'),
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

  void _showFiltersPopup(BuildContext context) {
    final clip = controller.selectedClip;
    if (clip == null) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: StudioColors.surfacePanel,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filtros de color básicos',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: ColorFilterPreset.values.map((preset) {
                  final selected = clip.filter == preset;
                  return ChoiceChip(
                    label: Text(preset.label),
                    selected: selected,
                    onSelected: (_) {
                      controller.updateSelectedClipFilter(preset);
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  void _showVolumePopup(BuildContext context) {
    final clip = controller.selectedClip;
    if (clip == null) return;
    var vol = clip.volume;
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
                    'Volumen del clip (${(vol * 100).round()}%)',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Slider(
                    value: vol,
                    min: 0.0,
                    max: 2.0,
                    activeColor: StudioColors.emeraldOk,
                    onChanged: (v) => setModalState(() => vol = v),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        controller.updateSelectedClipVolume(vol);
                        Navigator.pop(ctx);
                      },
                      child: const Text('Aplicar volumen'),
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

  void _showTextPopup(BuildContext context) {
    final textCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StudioColors.surfacePanel,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Agregar texto en el cabezal',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Ej. Título de escena',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    controller.addTextOverlay(textCtrl.text);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Insertar en línea de tiempo'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ToolActionButton extends StatelessWidget {
  const _ToolActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accent,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? accent;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? StudioColors.textMuted
        : (accent ?? StudioColors.textPrimary);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 68,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: StudioColors.elevatedCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: StudioColors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
