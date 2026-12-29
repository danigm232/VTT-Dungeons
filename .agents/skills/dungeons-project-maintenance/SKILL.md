---
name: dungeons-project-maintenance
description: >-
  Ejecuta mantenimiento proactivo Nivel A (tras cada bloque funcional) y Nivel B (auditoría
  profunda cada 3–5 bloques o antes de versión) en Dungeons, cuidando disco, duplicados,
  regresiones, rendimiento y protección de originales y archivos .uid de Godot.
---

# Dungeons — Mantenimiento Proactivo (Nivel A y Nivel B)

## Objetivo

Mantener limpio, sano, modular y sostenible el repositorio y el equipo de desarrollo
(especialmente crítico con `~12 GB` libres en `C:`), protegiendo originales, escenas y `.uid`.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md) (§6)
- [docs/WORKSPACE_MAINTENANCE.md](../../../docs/WORKSPACE_MAINTENANCE.md)
- [docs/governance/DUNGEONS_INSTRUCTIONS.md](../../../docs/governance/DUNGEONS_INSTRUCTIONS.md) (§VI)
- [docs/governance/COORDINATION_AND_MAINTENANCE.md](../../../docs/governance/COORDINATION_AND_MAINTENANCE.md)

## Herramientas recomendadas

- `MANTENIMIENTO.cmd` y `scripts/maintain-workspace.ps1` (ejecutar primero en modo auditoría/simulación si aplica).
- Git CLI (`git status`, `git diff`, `git worktree list`).
- PowerShell para inspeccionar tamaño de `tmp/`, `runtime/`, `output/` y espacio libre en `C:`.

## Procedimiento

### Nivel A (al cerrar cada bloque funcional)
1. Revisar `git diff` completo: sin cambios ajenos, secretos, `data/`, PDF comerciales ni salidas `.playwright-mcp/`.
2. Ejecutar las pruebas pertinentes y comprobar ausencia de regresiones.
3. Verificar duplicados evidentes o recursos temporales creados en el bloque.
4. Confirmar que no quedan procesos Godot/Node huérfanos.
5. Documentar estado real, métricas y deuda **P0–P3** en la ficha de tarea y actualizar el contador de bloques en el cierre correspondiente.

### Nivel B (cada 3–5 bloques o antes de versión)
1. Auditar espacio en disco (`Get-PSDrive C`), cachés y copias duplicadas en `tmp/`, `runtime/` y `output/`.
2. Revisar arquitectura, módulos huérfanos y dependencias transitivas.
3. Comprobar rendimiento y VRAM con `dungeons-performance`.
4. Proponer limpiezas seguras con estimación exacta de espacio ahorrado **antes** de borrar nada.

## Restricciones

- Nunca borrar originales, referencias, escenas, `data/` ni archivos `.uid` de Godot sin comprobación y autorización explícita.
- No ejecutar `git clean -fd` ni borrados masivos automáticos.
- Respetar copias de seguridad de configuración en `%USERPROFILE%\.dungeons-tools\backups\`.

## Pruebas y criterios de aceptación

- `git status` limpio respecto a temporales generados por la propia tarea.
- Registro honesto de espacio ocupado/ahorrado, hallazgos **P0–P3** y puntos de recuperación conservados.
