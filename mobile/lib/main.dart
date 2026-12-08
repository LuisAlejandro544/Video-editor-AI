/// Descripción del archivo:
/// Punto de entrada principal de la aplicación móvil VeloCut (Flutter 3.50.2).
/// Inicializa el controlador de estado, el servicio de motor Rust/FFmpeg y
/// monta el contenedor principal con tema oscuro de estudio.

import 'package:material_ui/material_ui.dart';

import 'services/engine_service.dart';
import 'state/editor_controller.dart';
import 'theme/studio_theme.dart';
import 'widgets/studio_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VeloCutApp());
}

class VeloCutApp extends StatefulWidget {
  const VeloCutApp({super.key});

  @override
  State<VeloCutApp> createState() => _VeloCutAppState();
}

class _VeloCutAppState extends State<VeloCutApp> {
  final EditorController _controller = EditorController();
  final EngineService _engineService = const EngineService();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VeloCut',
      debugShowCheckedModeBanner: false,
      theme: StudioTheme.buildDarkTheme(),
      home: StudioShell(
        controller: _controller,
        engineService: _engineService,
      ),
    );
  }
}
