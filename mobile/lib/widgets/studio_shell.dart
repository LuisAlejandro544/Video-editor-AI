/// Descripción del archivo:
/// Contenedor principal con barra de navegación entre 4 pantallas separadas:
/// Proyectos (HomeScreen), Plantillas (TemplatesScreen), Agentes (AgentsScreen)
/// y Ajustes (SettingsScreen).

import 'package:material_ui/material_ui.dart';

import '../screens/agents_screen.dart';
import '../screens/home_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/templates_screen.dart';
import '../services/engine_service.dart';
import '../state/editor_controller.dart';

class StudioShell extends StatefulWidget {
  const StudioShell({
    super.key,
    required this.controller,
    required this.engineService,
  });

  final EditorController controller;
  final EngineService engineService;

  @override
  State<StudioShell> createState() => _StudioShellState();
}

class _StudioShellState extends State<StudioShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        controller: widget.controller,
        engineService: widget.engineService,
      ),
      TemplatesScreen(
        controller: widget.controller,
        engineService: widget.engineService,
      ),
      AgentsScreen(
        controller: widget.controller,
      ),
      SettingsScreen(
        controller: widget.controller,
        engineService: widget.engineService,
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _tabIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.video_library_outlined),
            selectedIcon: Icon(Icons.video_library),
            label: 'Proyectos',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_customize_outlined),
            selectedIcon: Icon(Icons.dashboard_customize),
            label: 'Plantillas',
          ),
          NavigationDestination(
            icon: Icon(Icons.psychology_alt_outlined),
            selectedIcon: Icon(Icons.psychology_alt),
            label: 'Agentes',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}
