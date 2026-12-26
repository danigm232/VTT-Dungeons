# Tarea: Auditoría y Mejora Geográfica, Estructural y de Montaje Físico del Retiro del Dragón

- **Identificador de tarea:** `RETIRO-GEO-AUDIT-20261225`
- **Agente responsable:** Antigravity
- **Rama y worktree:** `feat/godot-camps-redesign` · raíz (`c:\Users\User\Desktop\Dungeons`)
- **Punto de recuperación Git previo:** `backup/retiro-geo-audit-pre-20261225` (`cd6f2c3d`, sobre el estado aceptado del Templo A5)
- **Objetivo:** Auditar físicamente todo el escenario del Retiro del Dragón (`Z1`–`Z11`, interiores `A1`–`A5`, escaleras, bordes y costa) y corregir fallos estructurales, geográficos y de montaje preservando las mejoras visuales HD-2D del Templo A5, narrativa, `WALKABLE_GRID` y límite de `2048 MiB` VRAM en GeForce MX350.
- **Archivos modificados en este bloque (integrados junto a los 5 del Templo A5):**
  - `prototypes/godot-retiro/scripts/retreat_upper_architecture.gd`
  - `prototypes/godot-retiro/scripts/retreat_scene_enhancer.gd`
  - `prototypes/godot-retiro/scripts/retreat_layout_builder.gd`
  - `prototypes/godot-retiro/scripts/retreat_aquatic_builder.gd`
  - `prototypes/godot-retiro/scripts/retreat_winch_and_stairs.gd`
  - `prototypes/godot-retiro/scripts/retreat_cove_hydrology.gd`
  - `prototypes/godot-retiro/scenes/main.tscn`
  - `prototypes/godot-shared/retreat_a1/retreat_a1_canonical_builder.gd`
  - `prototypes/godot-shared/retreat_a1/retreat_a1_geometry.gd`
- **Informe visual interactivo Antes/Después (fuera de Git en `output/`):**
  - `output/retiro-geo-audit-20261225/index.html` (12 pares `1440×810` de todo el mapa con SHA-256 registrados)
- **Estado:** `LISTA PARA REVISIÓN` (construido, verificado técnicamente, revisado visualmente y sincronizado en `runtime/godot-table/`; commit/push autorizado por el usuario junto al bloque aceptado del Templo A5)
- **Hallazgos residuales (P2/P3):**
  - **P2 (océano profundo):** en los escollos más lejanos de `DragonTeethReefPerimeter` (`z > 110`) persiste un borde de refracción subacuática cian sutil sobre las rocas base sumergidas; mejora sin riesgo en un futuro pase dedicado de agua.
  - **P2/P3 preexistentes ajenos al alcance:** `test_camera_contract.gd` (`48/49` en `vtt_map_interaction.gd`), `test_retreat_residents.gd` (`character_sprite_catalog.gd` y rutas) y auditoría Nivel B global de deduplicación (`ROADMAP_V1.md` §2).
- **Fecha de actualización:** `2026-12-25`
- **Siguiente paso:** Revisión visual del usuario sobre `output/retiro-geo-audit-20261225/index.html` y ensayo físico en mesa/proyector.

## Verificaciones ejecutadas (Nivel A)

- `--headless --check-only` en los 6 scripts modificados de `prototypes/godot-retiro/scripts/`: **PASS (0 errores)**.
- Captura final Vulkan Forward+ MX350 (`12` vistas completas `1440×810` + `geo_audit.json`): **EXIT=0, 0 errores de motor/shader/SurfaceTool**, `weird_scales: 3 → 0`, VRAM `1150.0–1161.9 MiB / 2048 MiB`.
- `scripts/test_retreat_layout.gd`: **152 PASS / 0 FAIL**.
- `scripts/test_retreat_walkable.gd`: **21 PASS / 0 FAIL** (`WALKABLE_GRID` idéntico: `1187` casillas, `71` chunks, `9405` aristas).
- Sincronización `node scripts/build-godot-table.mjs`: **PASS**.
- Verificación Playwright MCP del informe HTML interactivo `output/retiro-geo-audit-20261225/index.html`: **PASS** (`24/24` imágenes `1440×810`, `0` rotas, alternancia clic `ANTES ↔ DESPUÉS` y modal `Ampliar` verificados, `0` errores JS).
