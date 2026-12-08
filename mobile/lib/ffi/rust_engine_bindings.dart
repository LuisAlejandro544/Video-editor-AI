/// Descripción del archivo:
/// Enlaces directos `dart:ffi` hacia `libvelocut_engine.so` (Rust 1.100.1),
/// incluyendo inspección de medios, extracción de capturas JPEG con FFmpeg puro
/// y exportación de clips/transiciones `xfade` para 32 y 64 bits.

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

final class NativeProbeOut extends Struct {
  @Int32()
  external int width;

  @Int32()
  external int height;

  @Int64()
  external int durationMs;

  @Double()
  external double fps;

  @Int32()
  external int statusCode;
}

final class NativeFrameBufferOut extends Struct {
  external Pointer<Uint8> data;

  @Int32()
  external int len;

  @Int32()
  external int statusCode;
}

typedef _VcEngineVersionC = Pointer<Utf8> Function();
typedef _VcEngineVersionDart = Pointer<Utf8> Function();

typedef _VcFreeStringC = Void Function(Pointer<Utf8> ptr);
typedef _VcFreeStringDart = void Function(Pointer<Utf8> ptr);

typedef _VcProbeMediaC = NativeProbeOut Function(Pointer<Utf8> pathPtr);
typedef _VcProbeMediaDart = NativeProbeOut Function(Pointer<Utf8> pathPtr);

typedef _VcExtractFrameJpgC = NativeFrameBufferOut Function(
  Pointer<Utf8> pathPtr,
  Int64 timestampMs,
  Int32 maxWidth,
);
typedef _VcExtractFrameJpgDart = NativeFrameBufferOut Function(
  Pointer<Utf8> pathPtr,
  int timestampMs,
  int maxWidth,
);

typedef _VcFreeBytesC = Void Function(Pointer<Uint8> ptr);
typedef _VcFreeBytesDart = void Function(Pointer<Uint8> ptr);

typedef _VcEstimateSizeKbC = Int64 Function(
  Int64 durationMs,
  Int32 bitrateMbps,
  Int32 audioKbps,
);
typedef _VcEstimateSizeKbDart = int Function(
  int durationMs,
  int bitrateMbps,
  int audioKbps,
);

typedef _VcStartExportC = Int32 Function(
  Pointer<Utf8> inputPath,
  Pointer<Utf8> outputPath,
  Int64 trimStartMs,
  Int64 trimEndMs,
  Int32 targetHeight,
  Int32 targetFps,
  Int32 bitrateMbps,
  Double speed,
  Int32 useHwCodec,
);
typedef _VcStartExportDart = int Function(
  Pointer<Utf8> inputPath,
  Pointer<Utf8> outputPath,
  int trimStartMs,
  int trimEndMs,
  int targetHeight,
  int targetFps,
  int bitrateMbps,
  double speed,
  int useHwCodec,
);

typedef _VcGetExportProgressC = Int32 Function();
typedef _VcGetExportProgressDart = int Function();

typedef _VcCancelExportC = Void Function();
typedef _VcCancelExportDart = void Function();

class RustEngineBindings {
  RustEngineBindings._(this._lib)
      : _engineVersion = _lib
            .lookupFunction<_VcEngineVersionC, _VcEngineVersionDart>(
              'vc_engine_version',
            ),
        _freeString =
            _lib.lookupFunction<_VcFreeStringC, _VcFreeStringDart>(
              'vc_free_string',
            ),
        _probeMedia =
            _lib.lookupFunction<_VcProbeMediaC, _VcProbeMediaDart>(
              'vc_probe_media',
            ),
        _extractFrameJpg = _lib
            .lookupFunction<_VcExtractFrameJpgC, _VcExtractFrameJpgDart>(
              'vc_extract_frame_jpg',
            ),
        _freeBytes =
            _lib.lookupFunction<_VcFreeBytesC, _VcFreeBytesDart>(
              'vc_free_bytes',
            ),
        _estimateSizeKb = _lib
            .lookupFunction<_VcEstimateSizeKbC, _VcEstimateSizeKbDart>(
              'vc_estimate_output_kb',
            ),
        _startExport =
            _lib.lookupFunction<_VcStartExportC, _VcStartExportDart>(
              'vc_start_export',
            ),
        _getExportProgress = _lib
            .lookupFunction<_VcGetExportProgressC, _VcGetExportProgressDart>(
              'vc_get_export_progress',
            ),
        _cancelExport =
            _lib.lookupFunction<_VcCancelExportC, _VcCancelExportDart>(
              'vc_cancel_export',
            );

  final DynamicLibrary _lib;
  final _VcEngineVersionDart _engineVersion;
  final _VcFreeStringDart _freeString;
  final _VcProbeMediaDart _probeMedia;
  final _VcExtractFrameJpgDart _extractFrameJpg;
  final _VcFreeBytesDart _freeBytes;
  final _VcEstimateSizeKbDart _estimateSizeKb;
  final _VcStartExportDart _startExport;
  final _VcGetExportProgressDart _getExportProgress;
  final _VcCancelExportDart _cancelExport;

  static RustEngineBindings? tryLoad() {
    try {
      if (Platform.isAndroid) {
        final lib = DynamicLibrary.open('libvelocut_engine.so');
        return RustEngineBindings._(lib);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  String readEngineVersion() {
    final ptr = _engineVersion();
    try {
      return ptr.toDartString();
    } finally {
      _freeString(ptr);
    }
  }

  NativeProbeOut probeMedia(String path) {
    final pathPtr = path.toNativeUtf8();
    try {
      return _probeMedia(pathPtr);
    } finally {
      calloc.free(pathPtr);
    }
  }

  Uint8List? extractFrameJpeg(String path, int timestampMs, {int maxWidth = 512}) {
    final pathPtr = path.toNativeUtf8();
    try {
      final result = _extractFrameJpg(pathPtr, timestampMs, maxWidth);
      if (result.statusCode != 0 || result.data == nullptr || result.len <= 0) {
        if (result.data != nullptr) {
          _freeBytes(result.data);
        }
        return null;
      }
      try {
        return Uint8List.fromList(result.data.asTypedList(result.len));
      } finally {
        _freeBytes(result.data);
      }
    } finally {
      calloc.free(pathPtr);
    }
  }

  int estimateOutputKb({
    required int durationMs,
    required int bitrateMbps,
    int audioKbps = 192,
  }) {
    return _estimateSizeKb(durationMs, bitrateMbps, audioKbps);
  }

  int startExport({
    required String inputPath,
    required String outputPath,
    required int trimStartMs,
    required int trimEndMs,
    required int targetHeight,
    required int targetFps,
    required int bitrateMbps,
    required double speed,
    required bool useHardwareCodec,
  }) {
    final inPtr = inputPath.toNativeUtf8();
    final outPtr = outputPath.toNativeUtf8();
    try {
      return _startExport(
        inPtr,
        outPtr,
        trimStartMs,
        trimEndMs,
        targetHeight,
        targetFps,
        bitrateMbps,
        speed,
        useHardwareCodec ? 1 : 0,
      );
    } finally {
      calloc.free(inPtr);
      calloc.free(outPtr);
    }
  }

  int getExportProgress() => _getExportProgress();

  void cancelExport() => _cancelExport();
}
