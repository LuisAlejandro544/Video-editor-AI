/// Descripción del archivo:
/// Hoja modal ("Director IA") que conecta el editor móvil con Gemini.
/// Permite redactar una petición de edición, activar envío de capturas de
/// pantalla del video (multimodal) y visualizar paso a paso cómo el Director
/// delega misiones aisladas a cada Subagente sin revelar la petición original.

import 'package:material_ui/material_ui.dart';

import '../services/gemini_director_service.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';

class DirectorPopup extends StatefulWidget {
  const DirectorPopup({
    super.key,
    required this.controller,
  });

  final EditorController controller;

  @override
  State<DirectorPopup> createState() => _DirectorPopupState();
}

class _DirectorPopupState extends State<DirectorPopup> {
  final TextEditingController _promptCtrl = TextEditingController();
  final GeminiDirectorService _directorService = const GeminiDirectorService();

  bool _includeScreenshots = true;
  bool _isRunning = false;
  String? _errorText;
  DirectorRunReport? _report;

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  Future<void> _executeDirector() async {
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) return;

    setState(() {
      _isRunning = true;
      _errorText = null;
      _report = null;
    });

    try {
      final result = await _directorService.runDirectorWorkflow(
        controller: widget.controller,
        userPrompt: prompt,
        includeScreenshots: _includeScreenshots,
      );
      if (mounted) {
        setState(() {
          _report = result;
          _isRunning = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.toString();
          _isRunning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 18,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.psychology_alt, color: StudioColors.cyanAccent),
                SizedBox(width: 8),
                Text(
                  'Director IA (Gemini + Subagentes)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'El Director analiza tu pedido, puede crear nuevos especialistas si hacen falta y delega misiones aisladas a cada subagente.',
              style: TextStyle(fontSize: 12, color: StudioColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _promptCtrl,
              maxLines: 3,
              enabled: !_isRunning,
              decoration: const InputDecoration(
                hintText:
                    'Ej: Pon un título al inicio, mete transición fade entre los clips y aplica filtro cine al primero.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Ver capturas de pantalla del video',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'Extrae fotogramas JPEG del clip real para inspección multimodal',
                style: TextStyle(fontSize: 11),
              ),
              value: _includeScreenshots,
              onChanged: _isRunning
                  ? null
                  : (v) => setState(() => _includeScreenshots = v),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: StudioColors.cyanAccent,
                  foregroundColor: const Color(0xFF041016),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _isRunning ? null : _executeDirector,
                icon: _isRunning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(
                  _isRunning
                      ? 'Director delegando misiones...'
                      : 'Ejecutar con Director Gemini',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Card(
                color: StudioColors.coralAccent.withValues(alpha: 0.16),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
            if (_report != null) ...[
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Plan del Director:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: StudioColors.cyanAccent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _report!.directorSummary,
                        style: const TextStyle(fontSize: 13),
                      ),
                      if (_report!.createdAgents.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Subagentes creados: ${_report!.createdAgents.map((a) => a.name).join(', ')}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: StudioColors.amberAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final step in _report!.steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.smart_toy_outlined,
                                size: 16,
                                color: StudioColors.emeraldOk,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  step.subagentName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              if (step.usedScreenshots)
                                const Icon(
                                  Icons.image_outlined,
                                  size: 15,
                                  color: StudioColors.cyanAccent,
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Misión aislada: ${step.mission}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: StudioColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            step.actionsApplied.isEmpty
                                ? 'Sin cambios aplicados.'
                                : step.actionsApplied.join(' • '),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: StudioColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
