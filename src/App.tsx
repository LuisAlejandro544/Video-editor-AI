/**
 * @license
 * SPDX-License-Identifier: Apache-2.0
 *
 * Descripción del archivo:
 * Punto de entrada web mínimo ("Hello World") solicitado para que el entorno
 * web compile limpiamente mientras el proyecto móvil real (Flutter + Dart +
 * Rust + C++ FFmpeg puro) reside en la carpeta `/mobile`.
 */

export default function App() {
  return (
    <main className="min-h-screen flex items-center justify-center bg-neutral-950 text-neutral-100">
      <h1 className="text-3xl font-semibold tracking-tight">Hello World</h1>
    </main>
  );
}
