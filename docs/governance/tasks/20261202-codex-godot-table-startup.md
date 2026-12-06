# Tarea: Arranque de la Mesa Godot

- **Identificador de tarea:** TABLE-20261202-STARTUP
- **Agente responsable:** Codex
- **Rama y worktree:** `feat/godot-camps-redesign` en la raíz.
- **Objetivo:** Recuperar el arranque desde `JUGAR-MESA-GODOT.cmd`.
- **Archivos y sistemas afectados:** `scripts/build-godot-table.mjs` y el proyecto generado en `runtime/godot-table/`.
- **Estado:** LISTA PARA REVISIÓN. Reparación instalada en el runtime local.
- **Dependencias:** Recursos de la interfaz del 1 de diciembre presentes en las fuentes locales.
- **Bloqueos:** P0 resuelto. El ensamblado incluía los scripts modificados de la UI y omitía `player_ui_style.gd` y los iconos SVG nuevos.
- **Último commit:** Cambios locales.
- **Fecha de actualización:** 2026-12-02
- **Validación y revisión de Nivel A:** 19/19 comprobaciones sin ventana ni LAN y 3/3 en el arranque de Retiro con Forward+. Revisados el diff y los recursos importados de los tres mapas. Los avisos de liberación al cierre se recogen en la [evidencia de la mesa](../../evidence/GODOT_UNIFIED_TABLE_20261128.md#reparación-del-arranque-local-del-02122026).
- **Siguiente paso:** Incorporar este bloque al contador común cuando se integre en la rama compartida.

### Seguimiento del arranque con un puerto LAN ocupado

- **Bloqueo P0:** `EADDRINUSE` en el relay provocaba que el lanzador terminara antes de iniciar Godot.
- **Alcance:** `scripts/start-godot-table.ps1`, `godot-table/lan.gd` y `godot-table/table.gd`. El lanzador inicia el modo local si falla el relay. El modo local omite el servidor móvil, el QR y los controles de conexión.
- **Validación del lanzador:** Prueba aislada con el relay real y un puerto temporal ocupado y libre. El proceso que ocupaba el puerto siguió escuchando.
