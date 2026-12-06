# Fichas de Tareas Activas por Rama (Anti-Conflictos)

Para evitar conflictos de fusión (`merge conflicts`) entre ramas o *worktrees* paralelos:

1. Al iniciar un trabajo concurrente o un bloque no trivial, crea un archivo propio en esta carpeta con el formato:
   `<YYYYMMDD>-<agente>-<slug>.md` (ejemplo: `20261201-codex-godot-save.md`).
2. Copia la plantilla definida en [`COORDINATION_AND_MAINTENANCE.md`](../COORDINATION_AND_MAINTENANCE.md).
3. Actualiza únicamente tu ficha mientras dure el trabajo en esa rama.
4. Al cerrar o integrar en la rama compartida, refleja el resultado en [`PROJECT_STATE.md`](../../../PROJECT_STATE.md), [`COORDINATION_AND_MAINTENANCE.md`](../COORDINATION_AND_MAINTENANCE.md) y archiva o marca `CERRADA` tu ficha.
