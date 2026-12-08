/// Descripción del archivo:
/// Pantalla separada de Exportación.
/// Permite elegir resolución (480p / 720p / 1080p / 4K), FPS (24 / 30 / 60),
/// tasa de bits y ejecutar el renderizado real mediante el motor Rust + C++23 FFmpeg.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../models/project_models.dart';
import '../services/engine_service.dart';
import '../services/platform_media_service.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';
import '../utils/time_formatter.dart';

class ExportScreen extends StatefulWidget {
  const ExportScreen({
    super.key,
    required this.controller,
    required this.engineService,
  });

  final EditorController controller;
  final EngineService engineService;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  late ExportConfig _config;
  double _estimatedMb = 0.0;
  bool _isExporting = false;
  int _progress = 0;
  String? _outputMessage;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _config = ExportConfig(
      resolutionHeight: widget.controller.defaultResolution,
      fps: widget.controller.defaultFps,
      useHardwareCodec: widget.controller.hardwareAcceleration,
    );
    _recalculateSize();
  }

  Future<void> _recalculateSize() async {
    final mb = await widget.engineService.estimateSizeMb(
      durationMs: widget.controller.activeProject.totalDurationMs,
      bitrateMbps: _config.bitrateMbps,
    );
    if (mounted) {
      setState(() => _estimatedMb = mb);
    }
  }

  Future<void> _startExport() async {
    final clips = widget.controller.activeProject.videoClips;
    if (clips.isEmpty) return;

    setState(() {
      _isExporting = true;
      _progress = 0;
      _outputMessage = null;
    });

    final dir = await getApplicationDocumentsDirectory();
    final outPath =
        '${dir.path}/velocut_${DateTime.now().millisecondsSinceEpoch}.mp4';

    final firstWithFile = clips.firstWhere(
      (c) => c.sourcePath.isNotEmpty,
      orElse: () => clips.first,
    );

    if (firstWithFile.sourcePath.isEmpty) {
      // Simulación controlada de flujo UI cuando el proyecto aún no tiene archivo físico
      _pollTimer = Timer.periodic(const Duration(milliseconds: 120), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() {
          _progress += 10;
          if (_progress >= 100) {
            _progress = 100;
            _isExporting = false;
            _outputMessage =
                'Importa un video real desde tu galería para renderizar el MP4 en disco con FFmpeg 9.1.';
            timer.cancel();
          }
        });
      });
      return;
    }

    final started = await widget.engineService.startNativeExport(
      clip: firstWithFile,
      outputPath: outPath,
      config: _config,
    );

    if (!started) {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _outputMessage =
              'El motor nativo no pudo iniciar la exportación (verifica permisos o códec).';
        });
      }
      return;
    }

    _pollTimer = Timer.periodic(const Duration(milliseconds: 200), (_) async {
      final p = await widget.engineService.pollExportProgress();
      if (!mounted) return;
      setState(() => _progress = p.clamp(0, 100));
      if (p >= 100) {
        _pollTimer?.cancel();
        await const PlatformMediaService().scanExportedFile(outPath);
        if (!mounted) return;
        setState(() {
          _isExporting = false;
          _outputMessage = 'Exportado y registrado en galería: $outPath';
        });
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.controller.activeProject;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Exportar Video',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(
                    Icons.movie_creation_outlined,
                    size: 32,
                    color: StudioColors.cyanAccent,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Duración: ${formatCompactDuration(project.totalDurationMs)} • Formato ${project.aspectRatio.label}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: StudioColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Resolución de salida',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [480, 720, 1080, 2160].map((res) {
              final label = res == 2160 ? '4K' : '${res}p';
              return ChoiceChip(
                label: Text(label),
                selected: _config.resolutionHeight == res,
                onSelected: _isExporting
                    ? null
                    : (_) {
                        setState(() {
                          _config = _config.copyWith(resolutionHeight: res);
                        });
                      },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text(
            'Cuadros por segundo (FPS)',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [24, 30, 60].map((fps) {
              return ChoiceChip(
                label: Text('$fps FPS'),
                selected: _config.fps == fps,
                onSelected: _isExporting
                    ? null
                    : (_) {
                        setState(() {
                          _config = _config.copyWith(fps: fps);
                        });
                      },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text(
            'Tasa de bits: ${_config.bitrateMbps} Mbps',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Slider(
            value: _config.bitrateMbps.toDouble(),
            min: 2,
            max: 35,
            divisions: 33,
            activeColor: StudioColors.cyanAccent,
            onChanged: _isExporting
                ? null
                : (val) {
                    setState(() {
                      _config = _config.copyWith(bitrateMbps: val.round());
                    });
                    _recalculateSize();
                  },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aceleración por hardware (MediaCodec)'),
            subtitle: const Text(
              'Usa FFmpeg 9.1 C++ con aceleración nativa cuando esté disponible',
            ),
            value: _config.useHardwareCodec,
            onChanged: _isExporting
                ? null
                : (val) {
                    setState(() {
                      _config = _config.copyWith(useHardwareCodec: val);
                    });
                  },
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    Icons.sd_storage_outlined,
                    color: StudioColors.amberAccent,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Peso aproximado: ${_estimatedMb.toStringAsFixed(1)} MB',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (_isExporting) ...[
            LinearProgressIndicator(
              value: _progress / 100.0,
              color: StudioColors.cyanAccent,
              backgroundColor: StudioColors.elevatedCard,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 8),
            Text(
              'Renderizando con Rust + FFmpeg C++... $_progress%',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () async {
                await widget.engineService.cancelNativeExport();
                _pollTimer?.cancel();
                if (mounted) {
                  setState(() => _isExporting = false);
                }
              },
              child: const Text('Cancelar exportación'),
            ),
          ] else
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: StudioColors.cyanAccent,
                foregroundColor: const Color(0xFF041016),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _startExport,
              icon: const Icon(Icons.rocket_launch_outlined),
              label: const Text(
                'Iniciar Exportación MP4',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          if (_outputMessage != null) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_outputMessage!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
