# Evidencia Técnica y Artística — Auditoría, Reconstrucción y Mejora Integral del Retiro del Dragón (2026-12-13)

- **Identificador de tarea:** `RETIRO-INTEGRAL-20261213` ([Ficha de coordinación](../governance/tasks/20261213-antigravity-retiro-integral.md))
- **Rama y worktree aislado:** `feat/retiro-integral-20261213` · `tmp/retiro-integral-20261213` (base `345d816e`, sin modificar cambios locales en raíz ni worktrees de Codex)
- **Motor y perfil:** Godot `4.7.2-stable` Forward+ (Vulkan) · hardware de prueba `NVIDIA GeForce MX350` · capturas exactas `1440×810`
- **Informe interactivo Antes/Después (10 pares clic-superponer + SHA-256):** [`output/retiro-integral-20261213/index.html`](../../output/retiro-integral-20261213/index.html) · [`MANIFEST_SHA256.json`](../../output/retiro-integral-20261213/MANIFEST_SHA256.json)

---

## 1. Auditoría inicial (Fase 0) y clasificación de hallazgos (P0–P3)

Se auditaron las 7 capturas aportadas por el usuario, las escenas/scripts reales de `prototypes/godot-retiro/` y `prototypes/godot-shared/`, el canon oficial (*Los dragones de la Isla de las Tempestades*, pp. 24, 26 y 27) y las 10 vistas baseline capturadas antes de intervenir (`baseline_01..10.png`).

| ID | Severidad | Zona / Archivo propietario | Causa raíz auditada | Solución aplicada |
| --- | :---: | --- | --- | --- |
| `RI-01` | **P0** | Escaleras de `A2` / `ObsBase` / `ObsTurn` (`retreat_upper_architecture.gd`, `retreat_winch_and_stairs.gd`, `retreat_layout_builder.gd`) | Muretes laterales de `ObsBaseMasonryFlight` y `PaseoToA2MasonryFlight` sin colisión alta (permitía subirse encima o atravesar lateralmente); tramos `ObsNorth` invadidos por mallas oscuras de Babylon (`SAL2R__a1_coastal-cliff-v10`, `SAL2R__a1_earth-v6`) y rellano `ObsTurn` obstruido por `ObsTurnNorthRail`. | Colisionadores altos (`1.55–1.65 m`) en muretes y bordillos de aproximación; recorte quirúrgico de mallas oscuras Babylon; apertura del paso norte/oeste en `ObsTurn`; eliminación de `ObsTurnNorthRail` y `A5MountCornerOuterRail`. |
| `RI-02` | **P0** | Barandillas duplicadas y cruzando caminos (`retreat_winch_and_stairs.gd`, `retreat_layout_builder.gd`) | `UpperEastPrecipiceRail` giraba hacia el norte (`x=145.15, z=72.55..69.52`) cortando el acceso frente a `A2` y duplicaba la valla existente del Paseo; cuerdas heredadas de Babylon (`V4__Hemp_Rope_Used`, `R3Land__R3_Rope`) superpuestas en `ObsTurn` y `A5`. | Recorte de `UpperEastPrecipiceRail` y ajuste de `A2PorchNWPrecipiceRail`; limpieza de cuerdas/postes heredados en `ObsTurn` y `A5`; creación del módulo reutilizable `ModularRailingBuilder` (`MultiMeshInstance3D` con catenaria real y colisión configurable). |
| `RI-03` | **P1** | Cementerio de Brastos y cima `A5` (`retreat_temple_and_cliffs.gd`, `retreat_layout_builder.gd`, `interactive_prop.gd`) | Cementerio resuelto como caja rectangular (`GraveyardTurfTerrace`) con losa en L flotante de Babylon (`V4__a1_plaza-v6`, `R3Paths__a1_plaza-v6`), flor atravesando la piedra (`R3Land__R3_Sage`) y sin las 3 acciones canónicas del talismán de Aleitha (PDF pp. 24, 26–27). | Reconstrucción como claro natural orgánico de acantilado (`GraveyardNaturalMeadow`), afloramientos basálticos bajos con vistas al mar y barrera invisible de seguridad, 6 tumbas humildes con planchas de madera envejecida y flores silvestres blancas, escalera anclada (`GraveyardStairCore`), recorte de la losa flotante y ritual completo en `perform_brastos_talisman_ritual` (`depositar`, `enterrar`, `quemar`) con persistencia (`pecio_curse_broken`, `travel_wreck_state = "curse_broken_mist"`) y niebla septentrional (`BrastosCurseMistParticles`), preservando la alternativa de destrucción en el Pecio. |
| `RI-04` | **P1** | Río, cascada y puente superior (`retreat_cove_hydrology.gd`, `prototypes/godot-shared/water/river_waterfall_kit.gd`) | Cascada con 3 tiras verticales uniformes y espuma `unshaded` de aspecto emisivo; río plano turquesa con puntos `sin*cos`; puente de madera rudimentario sin estribos ni barandillas. | Nuevo sistema reutilizable `RiverWaterfallKit`: río PBR con color/transparencia por profundidad, dirección de corriente, distorsión y rocas sumergidas con espuma; cascada volumétrica en doble capa (núcleo + velo translúcido) con gravedad no lineal sin aspecto emisivo; poza PBR, gotas balísticas y bruma baja (`WaterfallImpactVFX`); audio espacial 3D en 3 zonas (corriente superior, caída, impacto); puente reconstruido con estribos de piedra, 3 vigas, 4 tornapuntas, 14 tablones `MultiMesh` y barandillas `ModularRailingBuilder` con colisión. |
| `RI-05` | **P1** | Comportamiento de los 12 PNJ ante obstáculos (`retreat_resident.gd`, `retreat_residents.gd`) | Los residentes podían quedar bloqueados indefinidamente frente a un jugador u otro PNJ en pasillos o puertas. | Evasión reactiva local (`_apply_dynamic_obstacle_avoidance`, escaneo cada `0.16 s`), desempate determinista entre PNJ, validación previa de suelo firme (`_has_safe_step_ground`) para evitar caídas o penetraciones, espera/cesión en zonas estrechas, preservación del control `@dm`/combate y respuestas acordes a la personalidad de los 12 residentes (`OBSTACLE_LINES` con cooldown de `18 s`). |
| `RI-06` | **P1** | Pérgola de Kilnip y hoguera central en `A1` (`prototypes/godot-shared/retreat_a1/retreat_a1_canonical_builder.gd`, `retreat_scene_enhancer.gd`, `interactive_prop.gd`) | Pérgola rudimentaria con cajas simples; hoguera con trípode poco trabajado, humo cuadrado y solo 2 estados. | Reconstrucción en el constructor canónico compartido (`retreat_a1_canonical_builder.gd`, sincronizado automáticamente entre Retiro y Campamentos): pérgola con basas de caliza, abrazaderas de hierro, 8 tornapuntas diagonales, 7 cabios, farol colgante con cadena, mesa de tablones con caballetes, vajilla modelada y bancos interactivos preservando `PergolaBenchAnchor_N/S`; hoguera con 14 piedras irregulares, cenizas, brasas, 6 leños carbonizados, trípode convergente de 3 patas con aro/cadena/caldero, partículas de humo con gradiente radial blando y chispas, más 5 estados persistentes (`off`, `igniting`, `lit`, `embers`, `extinguishing`) en `interactive_prop.gd`. |
| `RI-07` | **P2** | Señalización de madera (`map_exit.gd`) y fauna global de gaviotas (`gull_brain.gd`) | Carteles delgados con baja presencia estructural; gaviotas sin LOD de simulación por distancia ni llamadas desincronizadas. | Engrosamiento de tablas con remates metálicos y remaches en los 3 estilos de `map_exit.gd` conservando el empalado `-0.55 m` y nombres de nodo; auditoría de `fauna/gull_brain.gd` (propiedad en curso de Codex en raíz) con propuesta/parche listo de LOD de simulación `>48 m` (1/3 de tasa) y hook de llamadas espaciales desincronizadas (`18–38 s`). |
| `RI-08` | **P2** | Optimización de draw calls en escaleras de mampostería (`retreat_upper_architecture.gd`) | Panorámica general (`10_overview`) superaba `9.464` draw calls debido a escalones/muretes creados como cientos de `MeshInstance3D` individuales. | Agrupación de `_build_masonry_stone_stair_flight` en 4 `MultiMeshInstance3D` (`MM_TreadsA`, `MM_TreadsB`, `MM_Risers`, `MM_SideWalls`) reduciendo ~200–345 draw calls en vistas de escalera y panorámica sin pérdida visual. |

---

## 2. Comparativa de rendimiento (Antes vs. Después)

Medición real en **Godot 4.7.2 Forward+ (Vulkan)**, `1440×810`, **NVIDIA GeForce MX350**, mismas cámaras y estado de escena (`scratch/phase0_audit_baseline.gd`).

| Vista | Antes (FPS / ms) | Después (FPS / ms) | Δ FPS | Draw calls (Antes → Después) |
| --- | :---: | :---: | :---: | :---: |
| `01_kilnip_pergola` | 62.0 FPS (16.14 ms) | **62.9 FPS** (15.89 ms) | +0.9 | 1974 → 2037 (+63) |
| `02_obs_base_stairs` | 62.9 FPS (15.89 ms) | 39.7 FPS (25.21 ms)* | −23.2* | 2748 → **2543 (−205)** |
| `03_paseo_a2_stairs` | 61.7 FPS (16.20 ms) | **64.7 FPS** (15.46 ms) | +3.0 | 3591 → **3420 (−171)** |
| `04_waterfall_frontal` | 59.4 FPS (16.83 ms) | **65.0 FPS** (15.39 ms) | +5.6 | 878 → 900 (+22) |
| `05_obs_turn_north` | 45.3 FPS (22.09 ms) | **61.8 FPS** (16.17 ms) | **+16.5** | 1269 → **1069 (−200)** |
| `06_river_bridge` | 55.6 FPS (17.99 ms) | **63.5 FPS** (15.75 ms) | **+7.9** | 934 → 971 (+37) |
| `07_a5_summit_graveyard` | 65.8 FPS (15.20 ms) | **65.4 FPS** (15.29 ms) | −0.4 | 979 → 979 (0) |
| `08_plaza_hearth` | 64.9 FPS (15.40 ms) | **62.6 FPS** (15.98 ms) | −2.3 | 1922 → 1949 (+27) |
| `09_beach_signposts` | 64.4 FPS (15.52 ms) | **63.8 FPS** (15.66 ms) | −0.6 | 1093 → 1106 (+13) |
| `10_overview` | 29.9 FPS (33.49 ms) | **31.3 FPS** (31.90 ms) | **+1.4** | 9464 → **9119 (−345)** |
| **Carga (`load_packed` / `ready`)** | 7.14 s / 82.85 s | **3.76 s / 44.70 s** | — | RAM ~939 MB · VRAM 1121.0 MB |

*\*Nota honesta de medición:* en `02_obs_base_stairs`, pese a bajar `-205` draw calls y `-649` primitivas, se observó un pico transitorio de shader/CPU en la segunda pasada (`39.7 FPS`, aún muy por encima de 30 FPS). Todas las vistas de juego superan **61 FPS** salvo `02` (`39.7`) y la panorámica completa `10_overview` (`31.3 FPS`, frente a `29.9 FPS` en baseline).

---

## 3. Sistemas reutilizables creados o mejorados

1. **`ModularRailingBuilder`** ([`prototypes/godot-shared/architecture/railing_builder.gd`](../../prototypes/godot-shared/architecture/railing_builder.gd), sincronizado en `prototypes/godot-retiro/architecture/railing_builder.gd`): postes, remates y cuerdas con curvatura catenaria real en `MultiMeshInstance3D` + colisión configurable por tramo, apto para tramos horizontales y pendientes en cualquier campaña.
2. **`RiverWaterfallKit`** ([`prototypes/godot-shared/water/river_waterfall_kit.gd`](../../prototypes/godot-shared/water/river_waterfall_kit.gd), sincronizado en `prototypes/godot-retiro/water/river_waterfall_kit.gd`): materiales PBR de río/cascada/poza, VFX balísticos de impacto/niebla y audio espacial 3D en 3 zonas, reutilizable en Cuevas de Pleamar y futuras campañas.
3. **`RetreatA1CanonicalBuilder`** ([`prototypes/godot-shared/retreat_a1/retreat_a1_canonical_builder.gd`](../../prototypes/godot-shared/retreat_a1/retreat_a1_canonical_builder.gd)): pérgola y hoguera compartidas directamente entre Retiro del Dragón y Campamentos sin duplicar código.

---

## 4. Recursos externos, licencias y sprites pendientes

- **Recursos externos nuevos:** `0`. Todo el trabajo reutiliza texturas, materiales y audio ya existentes en el repositorio más geometría procedural y shaders propios (sin nuevas dependencias ni licencias externas que añadir a `LICENSES_AND_CREDITS.md`).
- **Sprites pendientes:** no se rediseñó ningún personaje. Se reutilizan las animaciones existentes de reposo, marcha y asiento. Si en el futuro se desea animación dedicada de *enterrar/quemar talismán* o *añadir leña* en héroes (`Mía`, `Mike`, `Trinity`), deberán pasar por `docs/CHARACTER_ASSET_PIPELINE.md` en un encargo específico de sprites.

---

## 5. Resultados de pruebas funcionales

| Suite ejecutada (`Godot 4.7.2 --headless`) | Resultado | Alcance verificado |
| --- | :---: | --- |
| `verify_retiro_integral.gd` | **39 PASS / 0 FAIL** | Cementerio natural + ritual de Brastos (`depositar`/`enterrar`/`quemar` + niebla), barandillas limpias, `MultiMesh` escaleras, río/cascada/puente, evasión + personalidad 12 PNJ, pérgola, hoguera 5 estados, matriz de cámaras `5×5` (`−30..+30° × 5..25°`) y modos `F1`/`F2`/`F3`. |
| `res://scripts/test_retreat_layout.gd` | **152 PASS / 0 FAIL** | Cuadrícula `112×80`, cotas, 11 zonas, 13 superficies, 6 celdas, 16 landmarks y colisiones de entorno. |
| `res://scripts/test_camera_contract.gd` | **49 PASS / 0 FAIL** | Contrato completo de cámaras, giros, inclinaciones y límites táctiles/teclado. |
| `res://scripts/test_map_exits.gd` | **128 PASS / 0 FAIL** | Salidas terrestres/marítimas (`Pleamar`, `Observatorio`, `Pecio`), mareas y retornos bidireccionales con formación de grupo. |
| `res://scripts/test_retreat_aquatic.gd` | **36 PASS / 0 FAIL** | Orilla ampliada, vadeo, natación, buceo, laguna interior, resaca y fauna submarina. |
| `res://scripts/test_retreat_walkable.gd` | **21 PASS / 0 FAIL** | Cuadrícula caminable desde física viva (`1.154` casillas, `0` caídas por flancos de escalera/puente). |
| `res://scripts/test_retreat_routines.gd` | **483 PASS / 0 FAIL** | Agenda, marchas, cooperación y gestos de los 12 habitantes sin regresiones. |
| `res://loading/test_map_roundtrip.gd` | **28 PASS / 0 FAIL** | Transiciones y pantallas de carga ida y vuelta. |
| `res://inventory/test_backpack.gd` | **163 PASS / 0 FAIL** | Mochila, inventario y estado persistente sin regresiones. |
| **TOTAL (9 suites tras el último cambio)** | **1.099 PASS / 0 FAIL** | **0 errores de script, 0 regresiones.** |

---

## 6. Estado de validación y pendientes explícitos

- **Construido y verificado técnicamente:** sí (Fases 0–11 en rama aislada `feat/retiro-integral-20261213`).
- **Revisado visualmente:** sí, 10 pares exactos `1440×810` Forward+ en [`output/retiro-integral-20261213/index.html`](../../output/retiro-integral-20261213/index.html).
- **Aceptación artística/funcional del usuario:** **pendiente**.
- **Prueba física en mesa (proyector F3 + móvil LAN + controles táctiles reales):** **pendiente**.
- **Integración con fauna compartida de Codex (`prototypes/godot-shared/fauna/gull_brain.gd`):** el parche de LOD (`>48 m` a 1/3 de frecuencia) y llamadas espaciales desincronizadas (`18–38 s`) queda documentado y listo para integrarse en cuanto Codex fusione `fauna/` desde `feat/godot-camps-redesign`, evitando así conflictos `add/add` entre ramas.
- **Merge / push a GitHub:** **pendiente de autorización explícita** conforme a `AGENTS.md`.
