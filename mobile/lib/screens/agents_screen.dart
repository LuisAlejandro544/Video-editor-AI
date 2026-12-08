/// Descripción del archivo:
/// Pantalla separada de "Agentes IA".
/// Muestra al Director Gemini, la lista de Subagentes disponibles (sistema,
/// creados por el Director o creados por el usuario) y un popup para que el
/// usuario cree nuevos subagentes definiendo rol, instrucciones y herramientas.

import 'package:material_ui/material_ui.dart';

import '../models/project_models.dart';
import '../state/editor_controller.dart';
import '../theme/studio_theme.dart';

class AgentsScreen extends StatelessWidget {
  const AgentsScreen({
    super.key,
    required this.controller,
  });

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final agents = controller.agents;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Equipo de Agentes IA',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: StudioColors.cyanAccent,
                    foregroundColor: const Color(0xFF041016),
                  ),
                  onPressed: () => _showCreateAgentDialog(context),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text(
                    'Crear',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF142B40), Color(0xFF1A202E)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: StudioColors.cyanAccent.withValues(alpha: 0.45),
                  ),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.psychology_alt,
                          color: StudioColors.cyanAccent,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Director Orquestador (Gemini)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Recibe tu petición y capturas del video, planifica subtareas y delega misiones únicas. Los subagentes nunca ven tu mensaje original.',
                      style: TextStyle(
                        fontSize: 12,
                        color: StudioColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Text(
                    'Subagentes registrados',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    '${agents.length} activos',
                    style: const TextStyle(
                      fontSize: 12,
                      color: StudioColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final agent in agents)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.smart_toy_outlined,
                                color: StudioColors.emeraldOk,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  agent.name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                agent.createdBy,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: StudioColors.amberAccent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (!agent.isBuiltIn)
                                IconButton(
                                  tooltip: 'Eliminar subagente',
                                  onPressed: () =>
                                      controller.deleteCustomAgent(agent.id),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: StudioColors.coralAccent,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            agent.role,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: StudioColors.cyanAccent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            agent.instructions,
                            style: const TextStyle(
                              fontSize: 12,
                              color: StudioColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: agent.allowedTools
                                .map(
                                  (t) => Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      t.label,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showCreateAgentDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final roleCtrl = TextEditingController();
    final instrCtrl = TextEditingController();
    final selectedTools = <EditorToolKey>{EditorToolKey.addTextOverlay};

    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: StudioColors.surfacePanel,
              title: const Text('Nuevo Subagente'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nombre del subagente',
                        hintText: 'Ej: Titulador Dinámico',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: roleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Rol',
                        hintText: 'Ej: Especialista en subtítulos de gancho',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: instrCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Instrucciones de trabajo',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Herramientas permitidas:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: EditorToolKey.values.map((tool) {
                        final active = selectedTools.contains(tool);
                        return FilterChip(
                          label: Text(tool.label),
                          selected: active,
                          onSelected: (val) {
                            setDialogState(() {
                              if (val) {
                                selectedTools.add(tool);
                              } else if (selectedTools.length > 1) {
                                selectedTools.remove(tool);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    controller.registerAgent(
                      AgentProfile(
                        id: 'user_agent_${DateTime.now().millisecondsSinceEpoch}',
                        name: name,
                        role: roleCtrl.text.trim().isEmpty
                            ? 'Subagente personalizado'
                            : roleCtrl.text.trim(),
                        instructions: instrCtrl.text.trim().isEmpty
                            ? 'Completa la misión asignada usando tus herramientas.'
                            : instrCtrl.text.trim(),
                        allowedTools: selectedTools.toList(),
                        isBuiltIn: false,
                        createdBy: 'Usuario',
                      ),
                    );
                    Navigator.pop(ctx);
                  },
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
