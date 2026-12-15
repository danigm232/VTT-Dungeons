# RETIRO-AAA-4OBJ-20261214 · Antigravity · feat/retiro-aaa-river-waterfall-trees-light-20261214 · worktree `tmp/integracion-20261213`

**Estado:** Completada y validada técnicamente y visualmente (15/12/2026). Lista para fusión en `feat/godot-camps-redesign` junto a `e0d53aee` (`INICIO-PNJ-20261214`) y reconstrucción de `runtime/godot-table`.  
**Evidencia:** [`docs/evidence/RETIRO_AAA_4OBJ_20261214.md`](../../evidence/RETIRO_AAA_4OBJ_20261214.md).

## Alcance
1. Rediseño del cañón del río sobre/bajo el puente (`retreat_layout_builder.gd`, `retreat_cove_hydrology.gd`, `river_waterfall_kit.gd`) eliminando la lámina fina de piedra sobre el cauce y las estrías del shader de agua.
2. Cascada volumétrica 3D con espesor real, rotura física en repisa media y VFX AAA (vapor ascendente volumétrico FBM, chorros balísticos, domo en ebullición y espuma expansiva sincronizada con clima/marea).
3. Auditoría y rediseño botánico HD-2D AAA de árboles y follaje (`_make_pine_tier_mesh`, `make_lush_canopy_cluster_mesh`, troncos con raíces acampanadas y vaivén orgánico por viento en `object_occlusion_controller.gd`).
4. Iluminación adaptativa dinámica HD-2D en todos los PJ y PNJ (Retiro, Pecio y Campamentos) mediante módulo compartido desacoplado (`characters/adaptive_character_lighting.gd` + `.gdshader` y mejora de `actor_surface.gdshader` en Pecio, con gancho mínimo de 1 línea en `player_token.gd` para fusión sin conflictos con Codex).
