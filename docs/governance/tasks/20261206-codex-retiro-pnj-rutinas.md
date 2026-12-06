# Rutinas direccionales de los habitantes del Retiro

- **Identificador** RETIRO-PNJ-RUTINAS-20261206
- **Responsable** Codex
- **Rama** `codex/retiro-pnj-rutinas-20261206`
- **Objetivo** Completar los gestos y puntos de contacto que falten en los ángulos jugables de los doce habitantes.
- **Estado** LISTA PARA REVISIÓN
- **Base** `d5f53183` y entregas de marcha, pesca y carga ya integradas.
- **Alcance** Animaciones, anclajes, herramientas y pruebas del Retiro. Criterios VA-03, VA-07, VA-10 y VA-14.
- **Pruebas** Inventario de las 24 rutinas en escena y comparativas por fase y ángulo en Godot.
- **Fecha** 2026-12-06

Godot 4.7.2 pasó 1041 comprobaciones de escena, con 600 muestras de cámara y 24 contactos registrados. El taller pasó 165 y Forward+ pasó 922 comprobaciones. La mesa unificada pasó 950, la suite de marcha 588 y el pipeline 27. Hay 18 pares de antes y después con cámara y fase coincidentes. Dos tomas usan un recorte de cámara para examinar poses que tapa la roca. Quedan la aceptación artística y la prueba en la mesa física.

Los 146 fotogramas WebP conservan los píxeles de los recortes. Ocupan 12,77 MiB frente a 19,23 MiB en PNG equivalente. La reducción medida es del 33,6 %. Los originales conservados ocupan 28,93 MiB. El levantamiento y depósito comparten texturas.

- **Catálogo revisado** · retreat-routine-views · b0f926484f52f172845cb6d594059ba843668ba290a74a9dba1e6e7d372bb133
- **Nivel A** · Revisión de diffs, recursos, huellas, anclajes por fase y regresiones. Prueba de marcha y matriz de rutinas separadas. El coste en disco no sustituye un perfil sostenido en el equipo de mesa.
- **P3** · La iluminación y las oclusiones del escenario pueden reducir la lectura a zoom lejano. Queda la comprobación en proyector.
- **Evidencia** · [Rutinas características](../../evidence/RETIRO_RUTINAS_CARACTERISTICAS_20261125.md).
