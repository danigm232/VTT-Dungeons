# Tarea: Auditoría de la expedición 01

- **Identificador:** EXP01-AUDIT-20261205
- **Agente responsable:** Codex
- **Rama y worktrees de referencia:** feat/godot-camps-redesign, feat/travel-2d-v3 y feat/travel-2d-v3-1, consulta en solo lectura.
- **Objetivo:** revisar Retiro, R1, Arrecife, Playa y Pecio antes de autorizar su integración.
- **Sistemas auditados:** cartografía, Godot 3D, Viajes 2D, campamentos y Mesa Stormwreck.
- **Estado:** LISTA PARA REVISIÓN. Informe local con 86 capturas, 9 comparativas superpuestas y 5 perfiles de rendimiento de diagnóstico.
- **Dependencias:** PDF privado, instantáneas aisladas, GPU y Godot 4.7.2.
- **Bloqueos conocidos:** la prueba física requiere los dispositivos de mesa. Falta certificar 30 FPS por tramo y ejecutar los recorridos sobre una instalación limpia del ensamblado nuevo.
- **Último commit de referencia:** 491a896d para el árbol principal con cambios locales, b6369a55 para el prototipo Viajes 2D v3.1.
- **Fecha de actualización:** 2026-12-05.
- **Siguiente paso:** iniciar la candidata del [encargo de Expedición 01 para Antigravity](20261205-antigravity-expedicion-01.md) cuando el usuario pida ejecutarlo. La Playa queda como propuesta de cala lateral para una fase posterior.

## Evidencia

- [Informe interactivo local](../../../output/expedicion-01-audit-20261205/index.html).
- La prueba focal de R1 superó 9/9. Una copia del ensamblado existente superó la prueba de ida y vuelta mediante confirmación DM 11/11 y la suite de Viajes/Mesa 26/26, con aviso de retícula ausente en esa copia. El ensamblado nuevo sí contiene el archivo de retícula y superó 14/14 comprobaciones de archivos.
- La primera prueba local de salidas del Retiro registró 125/130, con avisos de tiempo y fallos de la salida marítima alternativa a Pleamar. Campamentos 297/297, layout del Retiro 152/152 y movimiento de la barca del Pecio 512/512.
- Todo el trabajo ejecutable se hizo sobre copias. No se editaron escenas, guardados, ramas de trabajo ni configuración de la mesa habitual. Sin commit ni publicación.

