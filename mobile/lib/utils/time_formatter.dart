/// Descripción del archivo:
/// Utilidades puras para formatear milisegundos en códigos de tiempo de
/// edición (MM:SS.cc) y etiquetas compactas para tarjetas de proyecto.

String formatTimecode(int milliseconds) {
  final clamped = milliseconds < 0 ? 0 : milliseconds;
  final totalSeconds = clamped ~/ 1000;
  final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  final centiseconds = ((clamped % 1000) ~/ 10).toString().padLeft(2, '0');
  return '$minutes:$seconds.$centiseconds';
}

String formatCompactDuration(int milliseconds) {
  final totalSeconds = (milliseconds / 1000).round();
  final minutes = totalSeconds ~/ 60;
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
