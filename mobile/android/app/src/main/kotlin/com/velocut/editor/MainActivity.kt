// Descripción del archivo:
// Actividad principal Kotlin de Android (`MainActivity.kt`).
// 1) Precarga en `Dispatchers.IO` las librerías nativas compartidas de C++23,
//    FFmpeg 9.1 y Rust para evitar fallos en dispositivos de 32 bits.
// 2) Expone el `MethodChannel` ("com.velocut.editor/platform") usando corrutinas
//    (`Dispatchers.IO` -> `Dispatchers.Main`) para extraer capturas JPEG rápidas
//    con `MediaMetadataRetriever` (cuando se inspecciona un video del teléfono
//    para Gemini multimodal) y registrar MP4 exportados en la galería Android.

package com.velocut.editor

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private val activityScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        activityScope.launch(Dispatchers.IO) {
            preloadNativeLibraries()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.velocut.editor/platform"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "extractFrameJpeg" -> {
                    val path = call.argument<String>("path").orEmpty()
                    val timestampMs = call.argument<Number>("timestampMs")?.toLong() ?: 0L
                    if (path.isEmpty()) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    activityScope.launch {
                        val bytes = withContext(Dispatchers.IO) {
                            extractFrameBytes(path, timestampMs)
                        }
                        result.success(bytes)
                    }
                }
                "scanMediaFile" -> {
                    val path = call.argument<String>("path").orEmpty()
                    if (path.isNotEmpty()) {
                        MediaScannerConnection.scanFile(
                            applicationContext,
                            arrayOf(path),
                            arrayOf("video/mp4"),
                            null
                        )
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        activityScope.cancel()
        super.onDestroy()
    }

    private fun extractFrameBytes(path: String, timestampMs: Long): ByteArray? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(path)
            val bmp = retriever.getFrameAtTime(
                timestampMs * 1000L,
                MediaMetadataRetriever.OPTION_CLOSEST_SYNC
            ) ?: return null
            val scaled = if (bmp.width > 512) {
                val targetHeight = (bmp.height * 512) / bmp.width
                Bitmap.createScaledBitmap(bmp, 512, targetHeight.coerceAtLeast(1), true)
            } else {
                bmp
            }
            val out = ByteArrayOutputStream()
            scaled.compress(Bitmap.CompressFormat.JPEG, 76, out)
            if (scaled !== bmp) scaled.recycle()
            bmp.recycle()
            out.toByteArray()
        } catch (_: Throwable) {
            null
        } finally {
            runCatching { retriever.release() }
        }
    }

    private fun preloadNativeLibraries() {
        val libs = listOf(
            "c++_shared",
            "avutil",
            "swresample",
            "swscale",
            "avcodec",
            "avformat",
            "avfilter",
            "velocut_ffmpeg",
            "velocut_engine"
        )
        for (lib in libs) {
            runCatching { System.loadLibrary(lib) }
        }
    }
}
