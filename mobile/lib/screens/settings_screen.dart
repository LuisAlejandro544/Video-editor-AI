/// Descripción del archivo:
/// Pantalla separada de "Ajustes".
/// Permite configurar resolución y FPS predeterminados, aceleración MediaCodec
/// e inspeccionar la información técnica del motor (Flutter 3.50, Rust 1.100.1,
/// C++23 y FFmpeg 9.1 puro) mediante un popup dedicado.

import 'package:material_ui/material_ui.dart';

import '../services/engine_service.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    required this.engineService,
  });

  final EditorController controller;
  final EngineService engineService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _engineBanner = 'Cargando motor nativo...';

  @override
  void initState() {
    super.initState();
    _loadEngineInfo();
  }

  Future<void> _loadEngineInfo() async {
    final banner = await widget.engineService.fetchEngineBanner();
    if (mounted) {
      setState(() => _engineBanner = banner);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Ajustes de Estudio',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Valores por defecto de exportación',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.high_quality_outlined,
                        color: StudioColors.cyanAccent,
                      ),
                      title: const Text('Resolución predeterminada'),
                      trailing: DropdownButton<int>(
                        value: widget.controller.defaultResolution,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(value: 720, child: Text('720p')),
                          DropdownMenuItem(value: 1080, child: Text('1080p')),
                          DropdownMenuItem(value: 2160, child: Text('4K')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            widget.controller.updatePreferences(
                              defaultResolution: v,
                            );
                          }
                        },
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.speed_outlined,
                        color: StudioColors.amberAccent,
                      ),
                      title: const Text('FPS predeterminados'),
                      trailing: DropdownButton<int>(
                        value: widget.controller.defaultFps,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(value: 24, child: Text('24 FPS')),
                          DropdownMenuItem(value: 30, child: Text('30 FPS')),
                          DropdownMenuItem(value: 60, child: Text('60 FPS')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            widget.controller.updatePreferences(defaultFps: v);
                          }
                        },
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.memory_outlined,
                        color: StudioColors.emeraldOk,
                      ),
                      title: const Text('Aceleración MediaCodec'),
                      subtitle: const Text(
                        'Codificación por hardware en Android 32/64 bits',
                      ),
                      value: widget.controller.hardwareAcceleration,
                      onChanged: (v) => widget.controller.updatePreferences(
                        hardwareAcceleration: v,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Arquitectura y Motor',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.cloud_done_outlined,
                        color: StudioColors.cyanAccent,
                      ),
                      title: const Text('Servidor Orquestador IA (Gemini)'),
                      subtitle: Text(
                        widget.controller.aiServerUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _showServerUrlDialog(context),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.developer_board,
                        color: StudioColors.coralAccent,
                      ),
                      title: const Text('Detalles del motor nativo'),
                      subtitle: Text(_engineBanner),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showArchitecturePopup(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showServerUrlDialog(BuildContext context) {
    final urlCtrl = TextEditingController(text: widget.controller.aiServerUrl);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StudioColors.surfacePanel,
        title: const Text('URL del servidor Gemini'),
        content: TextField(
          controller: urlCtrl,
          decoration: const InputDecoration(
            labelText: 'Endpoint del backend',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              widget.controller.updatePreferences(aiServerUrl: urlCtrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  void _showArchitecturePopup(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StudioColors.surfacePanel,
        title: const Text('Pila Nativa VeloCut'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Estado: $_engineBanner'),
            const SizedBox(height: 10),
            const Text('• UI: Flutter 3.50 + Dart 3.14 (material_ui)'),
            const Text('• Motor: Rust 1.100.1 (FFI + hilos trabajadores)'),
            const Text('• Video: C++23 + FFmpeg 9.1 C API pura (xfade/overlay)'),
            const Text('• IA: Director + Subagentes aislados vía Gemini servidor'),
            const Text('• ABIs Android: armeabi-v7a (32-bit) y arm64-v8a (64-bit)'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}
