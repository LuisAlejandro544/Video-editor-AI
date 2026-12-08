/// Descripción del archivo:
/// Pantalla separada de "Plantillas y Formatos" para iniciar rápidamente un
/// montaje con relación de aspecto preconfigurada (9:16, 16:9, 1:1, 4:5).

import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../services/engine_service.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';
import 'editor_screen.dart';

class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({
    super.key,
    required this.controller,
    required this.engineService,
  });

  final EditorController controller;
  final EngineService engineService;

  @override
  Widget build(BuildContext context) {
    final presets = [
      const _TemplateItem(
        title: 'Vertical Dinámico',
        description: 'Ideal para videos cortos en pantalla completa (1080x1920).',
        ratio: AspectRatioPreset.vertical9x16,
        badge: 'Popular',
        accent: StudioColors.cyanAccent,
      ),
      const _TemplateItem(
        title: 'Cine Panorámico',
        description: 'Formato horizontal clásico para vlogs y gameplay (1920x1080).',
        ratio: AspectRatioPreset.landscape16x9,
        badge: 'HD / 4K',
        accent: StudioColors.amberAccent,
      ),
      const _TemplateItem(
        title: 'Cuadrado Social',
        description: 'Encuadre equilibrado 1:1 para publicaciones compactas.',
        ratio: AspectRatioPreset.square1x1,
        badge: '1:1',
        accent: StudioColors.emeraldOk,
      ),
      const _TemplateItem(
        title: 'Retrato Editorial',
        description: 'Proporción vertical intermedia 4:5 con márgenes amplios.',
        ratio: AspectRatioPreset.portrait4x5,
        badge: '4:5',
        accent: StudioColors.coralAccent,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Plantillas de Lienzo',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.80,
        ),
        itemCount: presets.length,
        itemBuilder: (context, index) {
          final item = presets[index];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: item.accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          item.badge,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: item.accent,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        item.ratio.label,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: item.ratio.ratio.clamp(0.55, 1.8),
                        child: Container(
                          decoration: BoxDecoration(
                            color: StudioColors.surfacePanel,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: item.accent, width: 1.5),
                          ),
                          child: Icon(
                            Icons.crop_free,
                            color: item.accent,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: StudioColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        controller.createNewProject(
                          name: item.title,
                          aspectRatio: item.ratio,
                        );
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EditorScreen(
                              controller: controller,
                              engineService: engineService,
                            ),
                          ),
                        );
                      },
                      child: const Text('Usar'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TemplateItem {
  const _TemplateItem({
    required this.title,
    required this.description,
    required this.ratio,
    required this.badge,
    required this.accent,
  });

  final String title;
  final String description;
  final AspectRatioPreset ratio;
  final String badge;
  final Color accent;
}
