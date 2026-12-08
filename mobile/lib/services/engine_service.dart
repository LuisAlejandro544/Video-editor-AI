/// Descripción del archivo:
/// Servicio asíncrono que ejecuta todas las llamadas al motor Rust y FFmpeg
/// dentro de `Isolate.run` (equivalente en Dart a despachar trabajo pesado
/// fuera del hilo principal de interfaz, manteniendo 60/120 FPS fluidos).

import 'dart:isolate';

import '../ffi/rust_engine_bindings.dart';
import '../models/project_models.dart';

class EngineService {
  const EngineService();

  /// Consulta de forma asíncrona la versión real de Rust + FFmpeg cargada.
  Future<String> fetchEngineBanner() async {
    return Isolate.run(() {
      final bindings = RustEngineBindings.tryLoad();
      if (bindings == null) {
        return 'Rust 1.100.1 + C++23 / FFmpeg 9.1 (Modo diseño)';
      }
      return bindings.readEngineVersion();
    });
  }

  /// Inspecciona un archivo de video real mediante FFmpeg C puro (sin wrappers).
  Future<EngineProbeResult> probeVideoFile(String filePath) async {
    return Isolate.run(() {
      final bindings = RustEngineBindings.tryLoad();
      if (bindings == null) {
        return const EngineProbeResult(
          width: 1080,
          height: 1920,
          durationMs: 12000,
          fps: 30.0,
          codecName: 'h264 (simulado en host)',
          ffmpegVersion: '9.1-dev',
          isNativeLoaded: false,
        );
      }
      final probe = bindings.probeMedia(filePath);
      final banner = bindings.readEngineVersion();
      return EngineProbeResult(
        width: probe.width > 0 ? probe.width : 1080,
        height: probe.height > 0 ? probe.height : 1920,
        durationMs: probe.durationMs > 0 ? probe.durationMs : 5000,
        fps: probe.fps > 0 ? probe.fps : 30.0,
        codecName: probe.statusCode == 0 ? 'libavcodec nativo' : 'desconocido',
        ffmpegVersion: banner,
        isNativeLoaded: true,
      );
    });
  }

  /// Calcula el tamaño estimado de exportación usando la lógica del motor Rust.
  Future<double> estimateSizeMb({
    required int durationMs,
    required int bitrateMbps,
  }) async {
    return Isolate.run(() {
      final bindings = RustEngineBindings.tryLoad();
      if (bindings != null) {
        final kb = bindings.estimateOutputKb(
          durationMs: durationMs,
          bitrateMbps: bitrateMbps,
        );
        return kb / 1024.0;
      }
      final seconds = durationMs / 1000.0;
      final totalBits = seconds * (bitrateMbps * 1000000.0 + 192000.0);
      return totalBits / (8.0 * 1024.0 * 1024.0);
    });
  }

  /// Lanza la exportación en un hilo trabajador de Rust + C++23 FFmpeg.
  Future<bool> startNativeExport({
    required VideoClip clip,
    required String outputPath,
    required ExportConfig config,
  }) async {
    return Isolate.run(() {
      final bindings = RustEngineBindings.tryLoad();
      if (bindings == null) {
        return false;
      }
      final code = bindings.startExport(
        inputPath: clip.sourcePath,
        outputPath: outputPath,
        trimStartMs: clip.trimStartMs,
        trimEndMs: clip.trimEndMs,
        targetHeight: config.resolutionHeight,
        targetFps: config.fps,
        bitrateMbps: config.bitrateMbps,
        speed: clip.speed,
        useHardwareCodec: config.useHardwareCodec,
      );
      return code == 0;
    });
  }

  Future<int> pollExportProgress() async {
    return Isolate.run(() {
      final bindings = RustEngineBindings.tryLoad();
      return bindings?.getExportProgress() ?? 0;
    });
  }

  Future<void> cancelNativeExport() async {
    await Isolate.run(() {
      RustEngineBindings.tryLoad()?.cancelExport();
    });
  }
}
