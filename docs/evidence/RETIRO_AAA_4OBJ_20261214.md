# Retiro del Dragón y Personajes Globales · 4 mejoras AAA (Río, Cascada, Árboles e Iluminación Adaptativa) · 14–15/12/2026

> **Rama de trabajo:** `feat/retiro-aaa-river-waterfall-trees-light-20261214` (worktree aislado `tmp/integracion-20261213`, base `58c08342`, commits `4a4c46b0`..`1002755d`). Codex integró la instantánea Pass 2 en `d0fa53c1` (junto a `30dd429c` `EXP01-R3` y `8e4ea836` diorama P1), y sobre `8e4ea836` se aplicó limpiamente el delta final Pass 3–4 en `feat/godot-camps-redesign` (conservando íntegros `build_lagoon_outlet_crossing` y `WaterKit.create_plunge_foam_material()`).
> **Informe visual interactivo (Antes ↔ Después, misma cámara, `1440×810` Forward+, SHA-256):** [`output/retiro-aaa-river-waterfall-trees-light-20261214/index.html`](../../output/retiro-aaa-river-waterfall-trees-light-20261214/index.html) *(generado localmente en `/output/`, ignorado por Git).*  
> **Dependencias y activos externos nuevos:** **0** (todo se construye procedimentalmente reutilizando texturas y shaders existentes del repositorio).

## 1. Hallazgos y clasificación (P0–P3)

| Prioridad | Área | Causa raíz auditada | Solución implementada |
| --- | --- | --- | --- |
| **P0** | Cañón del río (sobre y bajo el puente) | El recorte Babylon previo (`retreat_layout_builder.gd`) solo cubría `z = 42.0..46.4`, dejando una lámina fina diagonal de piedra sobre el cauce (`z = 24..42.4`), un tapón rocoso bajo el puente (`z = 46.8..57.8`) y un hueco negro tras `RusticStair_A5RidgeW`. | Recorte sin asignaciones del corredor completo (`z = 8..57.8`), paredes 3D continuas de basalto musgoso (`RiverGorgeCanyonWalls`) y talud `A5RidgeNorthEmbankment` (`x = 22.6..50.2, z = 35.2..43.25`). |
| **P0** | Shader del río (estrías, aliasing temporal y rendijas) | En baseline faltaban tangentes para `NORMAL_MAP`; en Pass 2 multiplicar `TIME` por variables espaciales (`center_boost`, `COLOR.g`) introducía cizalladura/aliasing en sesiones largas, y recomputar `prev_perp` dejaba rendijas de 1 px entre filas de la malla. | Normales analíticas isotrópicas en mundo XZ con ruido periódico `pnoise` (`mod(i, 64.0)`) y `t_wrap` estrictamente uniforme (`mod(TIME * flow_speed, 256.0)`), perfil parabólico en V mediante desplazamiento estático, compartición exacta de vértices y `COLOR` entre filas consecutivas, y espuma automática de contacto por profundidad (`depth_tex`). |
| **P0** | Hierba flotante dentro del cauce | `retreat_scene_enhancer.gd` (`MM_VibrantGrassTufts`, `MM_LushFerns`) sembraba sobre `understory_points` sin excluir la garganta del río; `sal1__`/`r3land__` tampoco se recortaban allí. | Exclusión del corredor fluvial (`absf(x - eval_river_center_x(z)) < 5.8..6.45`) en bosque, matorral y `VibrantMeadowsAndPlanters`, más recorte de `sal1__a1_painted-foliage-v6` y `r3land__r3_*`. |
| **P0** | Cascada plana y sin física/vapor | Cintas finas sin espesor real en vistas oblicuas; en Pass 1–2 `WaterfallSpillwayLip` terminaba sin fundido alfa en `UV.y = 0.16` (línea horizontal recta), `depth_draw_opaque` en capas exteriores producía pliegues y `ROUGHNESS` bajo generaba brillo plástico. | Columna volumétrica 3D semielíptica de 180° (`WaterfallStream_Main`, espesor `1.45–1.95 m`), manto exterior (`WaterfallStream_Veil`), 3 penachos parabólicos de rebote en repisa media (`WaterfallLedgeRebound_C/W/E`), 2 cascadas laterales (`depth_draw_never` en capas exteriores), domo 3D en ebullición (`WaterfallPlungeBoilDome`), filamentos verticales mate/aireados con silueta flecada, fundido alfa en `WaterfallSpillwayLip` y bordes superiores, y VFX de vapor FBM ascendente con `soft_depth` + ráfagas de rocío (`WaterfallPlungeMist`, `WaterfallCanyonVaporDrift`, `WaterfallMidLedgeVFX`) acoplados a `storm_factor`. |
| **P0** | Iluminación adaptativa global de PJ y PNJ | Los sprites 2D no reflejaban de forma convincente la proximidad a velas, antorchas, faroles, hogueras ni el contraste de sombras proyectadas. | Módulo compartido desacoplado (`characters/adaptive_character_lighting.gd` + `.gdshader`, sincronizado en `godot-shared/retiro/campamentos/pecio`) con pseudonormal cilíndrica/bóveda 3D, perfilado direccional de 2 muestras en silueta, recepción real de sombras PSSM, envoltura cálida para luces locales (`OmniLight3D`/`SpotLight3D`), sincronización día/atardecer/noche y mejora de `SeatedCharacterSurface`. Enlace mínimo de 1 línea en `player_token.gd` (Retiro y Campamentos, cubre también PNJ colocados por DM) y actualización directa de `prototypes/godot-pecio/shaders/actor_surface.gdshader`. |
| **P1** | Árboles facetados, troncos planos y winding invertido | Pinos con facetas duras tipo origami, encinas en bloque y troncos cilíndricos lisos sin raíces. En Pass 1 se detectó y corrigió winding invertido CW/CCW en troncos y frondas. | `_make_pine_tier_mesh()` (`216` tris, igual coste que baseline) y `make_lush_canopy_cluster_mesh()` (`12` racimos, `504` tris) con normales suavizadas en bóveda esférica (`0.90` bóveda / `0.10` geométrica) y guarda automática de winding CW; `_make_organic_tree_trunk_mesh()` con 5 raíces acampanadas (`y = -0.78..+0.54`, cero troncos flotantes); vaivén por viento desfasado y grano foliar trigonométrico en `object_occlusion_controller.gd` (conservando el `Bayer 4×4`). Reubicada encina de borde de acantilado `(28.6, 26.5, 54.4) → (31.2, 26.8, 56.8)`. |
| **P1** | Flanco izquierdo de la cascada y cantos del río oscuros | En vista `-28°` asomaba una rendija vertical negra tras las rocas izquierdas y los cantos del río resultaban casi negros y brillantes al multiplicar `#384244` por `tex_basalt`. | Ensanchados y solapados hacia `-X/-Z` los bloques húmedos izquierdos (incluyendo contrafuerte de cierre) con albedo pizarra-musgo equilibrado (`#7c827b`, `roughness = 0.56`); tonos de `MM_RiverbankWetBoulders` ajustados a `#7c8c84..#a6aca2` (`roughness = 0.54`). |
| **P2** | Velas interiores de A1 durante el día | Las mesillas con vela carecían de fuente luminosa `OmniLight3D` y los apliques interiores se apagaban de día. | Añadida `NightstandCandleLight` (`#ffad47`, `energy = 1.65`, `range = 6.0`, `distance_fade` `22..30 m`, `always_lit = true`), etiquetados apliques A3/A4 con `always_lit = true` (respetando `manually_extinguished`) y ajustada `CampfireLight` (`energy = 3.55`, `range = 16.5`). |
| **P3** | Discrepancia preexistente en `test_retreat_residents.gd` | 8 kobolds (`myla`, `blepp`, `frub`, `kilnip`, `laylee`, `mumpo`, `rix`, `zark`) usan `Featured.HEIGHTS` en `retreat_residents.gd:131` (intacto en esta tarea) en lugar de `definition.heightMeters`. | Documentado sin alterar fuera de alcance; las otras 202 comprobaciones de la suite pasaron íntegras. |

## 2. Validación técnica y pruebas ejecutadas

Motor: `Godot_v4.7.2-stable_win64_console.exe` · GPU: `NVIDIA GeForce MX350` (Forward+ Vulkan 1.1.119).

| Suite / Comprobación | Resultado | Duración | Notas |
| --- | --- | ---: | --- |
| Compilación Vulkan Forward+ (`actor_surface.gdshader` Pecio + `adaptive_character_lighting.gdshader`) | **PASS** (`RC=0`, `0` errores) | 19,1 s | Ambos shaders `valid=true` y renderizados en escena 3D con sol + omni. |
| Captura y verificación Forward+ `1440×810` (`capture_after_4targets.gd` + Pass 4) | **6 PASS / 0 FAIL** | — | 11 PNG revisados visualmente (`01`–`09` misma cámara que `before` + `10` vela + `11` tormenta `+9°`). |
| Retiro · `scripts/test_retreat_layout.gd` | **152 PASS / 0 FAIL** | 88,1 s | Incluye `observatory_approach` y `pecio_cove_arrival`. |
| Retiro · `scripts/test_map_exits.gd` | **130 PASS / 0 FAIL** | 164,6 s | Mareas y retornos de Pleamar intactos. |
| Retiro · `scripts/test_camera_contract.gd` | **49 PASS / 0 FAIL** | 2,9 s | — |
| Retiro · `scripts/test_retreat_aquatic.gd` | **36 PASS / 0 FAIL** | 51,0 s | Nado y buceo en laguna interior intactos. |
| Retiro · `scripts/test_retreat_walkable.gd` | **21 PASS / 0 FAIL** | 50,2 s | `1140` celdas transitables en worktree (`1138` en raíz tras `30dd429c` `EXP01-R3`, igual que `8e4ea836`). |
| Retiro · `scripts/test_retreat_routines.gd` | **483 PASS / 0 FAIL** | 152,1 s | `72` contactos, cooperación intacta. |
| Retiro · `scripts/test_retreat_residents.gd` | **202 PASS / 8 FAIL** *(preexistentes)* | 251,0 s | Los 8 fallos son únicamente la escala `Featured.HEIGHTS` de 8 kobolds (ver P3). |
| Campamentos · `scripts/test_a1_canonical_parity.gd` | **122 PASS / 0 FAIL** | 40,3 s | Paridad A1 tras `NightstandCandleLight` y `CampfireLight`. |
| Campamentos · `scripts/test_camps_layout.gd` | **297 PASS / 0 FAIL** | 42,2 s | — |
| Campamentos · `sprites/test_npc_regressions.gd` | **99 PASS / 0 FAIL** | 8,8 s | — |
| Pecio · `scripts/test_ship_environment.gd` | **2241 PASS / 0 FAIL** | 71,5 s | — |
| Pecio · `scripts/test_pecio_integrity.gd` | **OK (`RC=0`)** | 53,4 s | — |
| Pecio · `sprites/test_npc_regressions.gd` | **110 PASS / 0 FAIL** | 7,9 s | — |
| **Post-integración raíz** · `scripts/start-godot-table.ps1 -ImportOnly` | **OK (`RC=0`)** | — | `runtime/godot-table` ensamblada (`21.826` archivos) y sellada (`77C3C630A1365485…`). |
| **Post-integración mesa** · `table/test_table.gd` (`--table-test --table-test-lan --table-dm-integration`) | **60 PASS / 0 FAIL** | 180,0 s | Puerto `47949`. |
| **Post-integración mesa** · `table/test_start_npcs.gd` (`--table-test --loading-reduced`) | **16 PASS / 0 FAIL** | 51,0 s | Selector, búsqueda y colocación DM sobre Retiro. |
| **Post-integración mesa** · `table/test_diorama_menu.gd` | **PASS (`RC=0`)** | 5,0 s | Menú P1, 3 caminantes, `F5` y `Esc`. |
| **Post-integración raíz** · `test_retreat_layout.gd` + `test_retreat_aquatic.gd` | **152/0** + **36/0** | 63,8 s + 55,1 s | Verificada la convivencia con `build_lagoon_outlet_crossing` y `WaterKit.create_plunge_foam_material()`. |

## 3. Comparativa de rendimiento (NVIDIA GeForce MX350 · `1440×810` Forward+)

Medición consecutiva en igualdad de condiciones conectada a corriente eléctrica (`BatteryStatus = 2`, 40 % cargando, vista panorámica inicial `pos=(60.84, 67.59, 339.61)`, tras 45 fotogramas de calentamiento, media de 30 fotogramas con VSync a 60 Hz):

| Métrica | Referencia raíz (`8e4ea836`, incluye Pass 2 + `EXP01-R3`) | Candidata Pass 4 (`1002755d`, 4 objetivos AAA) | Diferencia |
| --- | ---: | ---: | ---: |
| Frametime medio (`wall`) | `16,54 ms` (`60,5 fps`) | `16,67 ms` (`60,0 fps`) | `+0,13 ms` (limitado por VSync 60 Hz) |
| Tiempo `process` medio | `20,78 ms` | `16,50 ms` | `-4,28 ms` |
| Draw calls / fotograma | `1.598` | `1.541` | **`-57`** |
| Primitivas / fotograma | `945.925` | `951.159` | `+5.234` (`+0,55 %`) |
| Objetos renderizados | `1.955` | `1.897` | **`-58`** |
| Construcción `WALKABLE_GRID` | `931,6 ms` | `936,9 ms` | `+5,3 ms` |

> *Nota metodológica:* Durante las pasadas previas con el portátil desconectado al 12 % de batería (`BatteryStatus = 1`, ahorro de energía activo) las lecturas fueron `94,59 ms` (Pass 3) y `200,30 ms` (Pass 4), y en Pass 2 `337,53 ms` por suspensión nocturna del equipo; dichas mediciones se descartan como referencia de rendimiento por no ser comparables en estado energético.

## 4. Estado separado de madurez

- **Construido:** Sí (4 objetivos completos en código y shaders compartidos).
- **Verificado técnicamente:** Sí (`0` fallos nuevos en `>4.200` comprobaciones entre worktree, compilación Vulkan Forward+, comparativa MX350 en corriente eléctrica y suite post-integración de `runtime/godot-table` en raíz; `8` fallos preexistentes en `test_retreat_residents.gd` por `Featured.HEIGHTS`).
- **Revisado visualmente:** Sí (4 pasadas iterativas Forward+ `1440×810` inspeccionadas; informe interactivo HTML con hashes SHA-256 generado).
- **Aceptación del usuario:** Pendiente de revisión del informe y del juego por parte del usuario.
- **Prueba física en mesa / proyector / LAN:** Pendiente.
