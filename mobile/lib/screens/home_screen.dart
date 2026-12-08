/// Descripción del archivo:
/// Pantalla inicial de estudio ("Proyectos").
/// Presenta el botón principal "Nuevo Proyecto" (con popup de formato),
/// accesos rápidos de edición básica y la lista de proyectos recientes con
/// menú contextual para abrir, duplicar o eliminar.

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../services/engine_service.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';
import '../utils/time_formatter.dart';
import 'editor_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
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
        final projects = controller.projects;
        return Scaffold(
          appBar: AppBar(
            title: const Row(
              children: [
                Icon(Icons.movie_edit, color: StudioColors.cyanAccent),
                SizedBox(width: 10),
                Text(
                  'VeloCut Studio',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Nuevo proyecto rápido',
                onPressed: () => _showNewProjectPopup(context),
                icon: const Icon(Icons.add_box_outlined),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _HeroCreateCard(
                onCreateTap: () => _showNewProjectPopup(context),
                onImportVideoTap: () => _importAndCreateProject(context),
              ),
              const SizedBox(height: 18),
              const Text(
                'Herramientas rápidas',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _QuickToolTile(
                      icon: Icons.content_cut,
                      label: 'Recortar',
                      accent: StudioColors.cyanAccent,
                      onTap: () => _importAndCreateProject(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickToolTile(
                      icon: Icons.speed,
                      label: 'Velocidad',
                      accent: StudioColors.amberAccent,
                      onTap: () => _openFirstOrNew(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickToolTile(
                      icon: Icons.title,
                      label: 'Subtítulos',
                      accent: StudioColors.coralAccent,
                      onTap: () => _openFirstOrNew(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Text(
                    'Proyectos recientes',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    '${projects.length} guardados',
                    style: const TextStyle(
                      fontSize: 12,
                      color: StudioColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (projects.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.video_call_outlined,
                          size: 36,
                          color: StudioColors.textMuted,
                        ),
                        SizedBox(height: 8),
                        Text('Aún no tienes proyectos. Crea el primero arriba.'),
                      ],
                    ),
                  ),
                )
              else
                for (final project in projects)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ProjectCard(
                      project: project,
                      onOpen: () {
                        controller.openProject(project.id);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EditorScreen(
                              controller: controller,
                              engineService: engineService,
                            ),
                          ),
                        );
                      },
                      onDuplicate: () =>
                          controller.duplicateProject(project.id),
                      onDelete: () => controller.deleteProject(project.id),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }

  void _openFirstOrNew(BuildContext context) {
    if (controller.projects.isNotEmpty) {
      controller.openProject(controller.projects.first.id);
    } else {
      controller.createNewProject(name: 'Proyecto Rápido');
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(
          controller: controller,
          engineService: engineService,
        ),
      ),
    );
  }

  Future<void> _importAndCreateProject(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.video,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) {
      return;
    }
    final picked = result.files.first;
    final path = picked.path ?? '';
    final probe = await engineService.probeVideoFile(path);

    final project = controller.createNewProject(
      name: picked.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
      aspectRatio: probe.width >= probe.height
          ? AspectRatioPreset.landscape16x9
          : AspectRatioPreset.vertical9x16,
    );

    if (path.isNotEmpty) {
      controller.addVideoClip(
        title: picked.name,
        sourcePath: path,
        durationMs: probe.durationMs,
        width: probe.width,
        height: probe.height,
      );
      if (project.videoClips.isNotEmpty) {
        controller.selectClip(controller.activeProject.videoClips.last.id);
      }
    }

    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorScreen(
          controller: controller,
          engineService: engineService,
        ),
      ),
    );
  }

  void _showNewProjectPopup(BuildContext context) {
    final nameCtrl = TextEditingController(text: 'Nuevo Reel');
    var selectedRatio = AspectRatioPreset.vertical9x16;

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: StudioColors.surfacePanel,
              title: const Text('Crear nuevo proyecto'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del proyecto',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Formato de lienzo',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AspectRatioPreset.values.map((preset) {
                      return ChoiceChip(
                        label: Text(preset.label),
                        selected: selectedRatio == preset,
                        onSelected: (_) =>
                            setDialogState(() => selectedRatio = preset),
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    final title = nameCtrl.text.trim().isEmpty
                        ? 'Proyecto sin título'
                        : nameCtrl.text.trim();
                    controller.createNewProject(
                      name: title,
                      aspectRatio: selectedRatio,
                    );
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => EditorScreen(
                          controller: controller,
                          engineService: engineService,
                        ),
                      ),
                    );
                  },
                  child: const Text('Abrir editor'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _HeroCreateCard extends StatelessWidget {
  const _HeroCreateCard({
    required this.onCreateTap,
    required this.onImportVideoTap,
  });

  final VoidCallback onCreateTap;
  final VoidCallback onImportVideoTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0E3A4D), Color(0xFF1A2236)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: StudioColors.cyanAccent.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: StudioColors.cyanAccent, size: 20),
              SizedBox(width: 8),
              Text(
                'Motor Nativo Rust + FFmpeg 9.1',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: StudioColors.cyanAccent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Nuevo Proyecto de Video',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Corta, ajusta velocidad, añade textos y exporta en 32/64 bits sin marcas de agua.',
            style: TextStyle(fontSize: 13, color: StudioColors.textSecondary),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: StudioColors.cyanAccent,
                    foregroundColor: const Color(0xFF041016),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: onImportVideoTap,
                  icon: const Icon(Icons.video_file_outlined),
                  label: const Text(
                    'Importar Video',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 14,
                  ),
                ),
                onPressed: onCreateTap,
                icon: const Icon(Icons.add),
                label: const Text('Vacío'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickToolTile extends StatelessWidget {
  const _QuickToolTile({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: StudioColors.elevatedCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StudioColors.borderSubtle),
        ),
        child: Column(
          children: [
            Icon(icon, color: accent, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.onOpen,
    required this.onDuplicate,
    required this.onDelete,
  });

  final VideoProject project;
  final VoidCallback onOpen;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 68,
                height: 54,
                decoration: BoxDecoration(
                  color: StudioColors.videoTrackBlock,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: StudioColors.borderSubtle),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.play_circle_outline,
                      color: StudioColors.cyanAccent,
                      size: 22,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      project.aspectRatio.label,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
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
                    const SizedBox(height: 4),
                    Text(
                      '${formatCompactDuration(project.totalDurationMs)} • ${project.videoClips.length} clips • ${project.updatedAtLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: StudioColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'open') onOpen();
                  if (value == 'dup') onDuplicate();
                  if (value == 'del') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'open', child: Text('Abrir en editor')),
                  PopupMenuItem(value: 'dup', child: Text('Duplicar')),
                  PopupMenuItem(value: 'del', child: Text('Eliminar')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
