/// Descripción del archivo:
/// Servicio de plataforma Android que comunica Flutter con Kotlin (`MethodChannel`)
/// y con el motor FFmpeg en Rust (`Isolate.run`) para extraer capturas JPEG de
/// fotogramas de video y registrar archivos MP4 en la galería del dispositivo.

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../ffi/rust_engine_bindings.dart';
import '../models/project_models.dart';

class CapturedFrameShot {
  const CapturedFrameShot({
    required this.timestampMs,
    required this.mimeType,
    required this.base64Data,
  });

  final int timestampMs;
  final String mimeType;
  final String base64Data;

  Map<String, dynamic> toJson() => {
    'timestampMs': timestampMs,
    'mimeType': mimeType,
    'base64Data': base64Data,
  };
}

class PlatformMediaService {
  const PlatformMediaService();

  static const MethodChannel _channel =
      MethodChannel('com.velocut.editor/platform');

  /// Extrae capturas representativas (inicio, medio, final) de los clips reales
  /// del proyecto para que el modelo multimodal Gemini pueda ver el video.
  Future<List<CapturedFrameShot>> captureTimelineScreenshots(
    VideoProject project, {
    int maxShots = 4,
  }) async {
    final shots = <CapturedFrameShot>[];
    final realClips =
        project.videoClips.where((c) => c.sourcePath.isNotEmpty).toList();
    if (realClips.isEmpty) {
      return shots;
    }

    for (final clip in realClips) {
      if (shots.length >= maxShots) break;
      final midSourceMs =
          clip.trimStartMs + ((clip.trimEndMs - clip.trimStartMs) ~/ 2);
      final bytes = await _extractSingleFrame(clip.sourcePath, midSourceMs);
      if (bytes != null && bytes.isNotEmpty) {
        shots.add(
          CapturedFrameShot(
            timestampMs:
                clip.timelineStartMs + (clip.effectiveDurationMs ~/ 2),
            mimeType: 'image/jpeg',
            base64Data: base64Encode(bytes),
          ),
        );
      }
    }
    return shots;
  }

  Future<Uint8List?> _extractSingleFrame(String path, int timestampMs) async {
    // Primero intentamos con FFmpeg puro vía Rust en un Isolate secundario
    final nativeBytes = await Isolate.run(() {
      return RustEngineBindings.tryLoad()?.extractFrameJpeg(path, timestampMs);
    });
    if (nativeBytes != null && nativeBytes.isNotEmpty) {
      return nativeBytes;
    }

    // Respaldo vía Android MediaMetadataRetriever en corrutina Kotlin
    try {
      final kotlinBytes = await _channel.invokeMethod<Uint8List>(
        'extractFrameJpeg',
        {'path': path, 'timestampMs': timestampMs},
      );
      return kotlinBytes;
    } catch (_) {
      return null;
    }
  }

  Future<void> scanExportedFile(String outputPath) async {
    try {
      await _channel.invokeMethod<bool>('scanMediaFile', {'path': outputPath});
    } catch (_) {
      // Ignorado fuera de Android
    }
  }
}
