/// Descripción del archivo:
/// Pruebas unitarias de Flutter para verificar la lógica de línea de tiempo,
/// transiciones `xfade`, textos estilizados y registro de subagentes creados
/// por el usuario o el Director.

import 'package:flutter_test/flutter_test.dart';
import 'package:velocut_editor/models/project_models.dart';
import 'package:velocut_editor/state/editor_controller.dart';

void main() {
  test('crear proyecto y dividir clip en el cabezal actualiza la línea de tiempo', () {
    final controller = EditorController();
    controller.createNewProject(
      name: 'Prueba Corte',
      aspectRatio: AspectRatioPreset.vertical9x16,
    );

    expect(controller.activeProject.videoClips.length, 1);
    expect(controller.activeProject.totalDurationMs, 6000);

    controller.seekTo(2500);
    final splitOk = controller.splitAtPlayhead();

    expect(splitOk, isTrue);
    expect(controller.activeProject.videoClips.length, 2);
    expect(controller.activeProject.totalDurationMs, 6000);

    controller.undo();
    expect(controller.activeProject.videoClips.length, 1);

    controller.redo();
    expect(controller.activeProject.videoClips.length, 2);
  });

  test('ajustar velocidad recalcula la duración efectiva del clip', () {
    final controller = EditorController();
    controller.createNewProject(name: 'Prueba Velocidad');
    final clipId = controller.activeProject.videoClips.first.id;
    controller.selectClip(clipId);

    controller.updateSelectedClipSpeed(2.0);
    expect(controller.activeProject.totalDurationMs, 3000);
  });

  test('asignar transición entre clips acota su duración al clip más corto', () {
    final controller = EditorController();
    controller.createNewProject(name: 'Prueba Transición');
    controller.addVideoClip(
      title: 'Clip Corto',
      sourcePath: '',
      durationMs: 1200,
    );

    controller.setClipTransition(0, TransitionPreset.slideup, durationMs: 900);
    final first = controller.activeProject.videoClips.first;
    expect(first.transitionAfter, TransitionPreset.slideup);
    expect(first.transitionDurationMs, 600);
  });

  test('registrar y eliminar subagentes personalizados respeta los integrados', () {
    final controller = EditorController();
    final initialCount = controller.agents.length;

    controller.registerAgent(
      const AgentProfile(
        id: 'custom_1',
        name: 'Titulador Flash',
        role: 'Títulos',
        instructions: 'Agrega títulos cortos.',
        allowedTools: [EditorToolKey.addTextOverlay],
        isBuiltIn: false,
        createdBy: 'Usuario',
      ),
    );
    expect(controller.agents.length, initialCount + 1);

    controller.deleteCustomAgent('sub_textos');
    expect(controller.agents.length, initialCount + 1);

    controller.deleteCustomAgent('custom_1');
    expect(controller.agents.length, initialCount);
  });
}
