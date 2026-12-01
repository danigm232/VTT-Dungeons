# Travel System 2D V3 — Bloque 1/4: Auditoría, Correcciones Técnicas y Consolidación

- **Fecha:** 2026-12-01
- **Rama / Worktree:** `feat/travel-2d-v3` en `tmp/travel-2d-v2` (ramificada limpiamente desde `feat/travel-2d-v2` `48dca8b4`, preservando `feat/godot-camps-redesign` `491a896d` y `dev/skill-transition` `45eafc1e` intactos).
- **Motor:** Godot `4.7.2-stable` Forward+ (Windows).
- **Alcance:** Exclusivamente Bloque 1/4 (auditoría de V2, correcciones críticas `1.1–1.7`, matriz real de integración Fase 2, preparación artística sin reemplazo masivo Fase 3, benchmark reproducible `1920x1080` Forward+ Fase 4). No activa `Observatorio (O1–O3)` ni `Cementerio (G1)`.

---

## 1. Hallazgos clasificados de la auditoría V2 (P0–P3)

| Severidad | ID | Hallazgo detectado en V2 (`48dca8b4`) | Estado en Bloque 1 |
| --- | --- | --- | --- |
| **P0** | `V3-01` | `travel_encounter.gd:174-180` marcaba los 3 dracos de humo como `cleared` y `drakes_alive = 0` al pulsar «Combatir», cerrando el encuentro sin suspender el viaje ni esperar resultado real. | **Corregido (1.1)** — Máquina de 8 estados (`NONE→DETECTED→ACTIVE→COMBAT_DECISION→SUSPENDED→IN_COMBAT/PENDING_DM→RESOLVED`) y 6 desenlaces explícitos (`victory`, `defeat`, `flee`, `negotiated`, `surrender`, `inconclusive`). |
| **P0** | `V3-02` | `godot-table/lan.gd:126-133` exponía `POST /api/travel/dm` sin autenticación ni validación de esquema: cualquier móvil en LAN podía ejecutar `complete_arrival`, `set_rowboat_location`, etc. | **Corregido (1.7)** — Token criptográfico de sesión DM (`dm_token`), rechazo `403` sin autorización o con token de jugador, whitelist estricta (`400` si malformada), sanitización completa de `/api/travel/state` (sin `dm_notes`, `ambush_stealth_total`, `surprised_actor_ids`, `dc`, `encounter_data`, `pending_combat`) y acción de jugador autenticada en `/control` (`travel_action`) bloqueando `dm_override`. |
| **P0** | `V3-03` | `travel_controller.gd:323` (`swim_athletics`) ejecutaba `tide.set_manual_override("falling")`, alterando la marea global del mundo al intentar vadear/nadar. | **Corregido (1.3)** — Eliminado `set_manual_override` en `swim_athletics`; la marea real permanece intacta. |
| **P0** | `V3-04` | `travel_progress.gd:143-155` y `travel_controller.gd:389-410` permitían saltar encuentros obligatorios, marcha forzada, antorchas, efectos activos y mareas al usar `summarize_segment`, `advance_minutes` o `shelter_ledge`. | **Corregido (1.2)** — Simulación unificada `advance_simulation_minutes()` en pasos `≤5 min` con división exacta en fronteras de segmento; `summarize_segment`, `advance_minutes`, `skip_to_next_event`, `wait_minutes`, `shelter_ledge` y `_process` actualizan reloj, clima, marea, antorchas, efectos, marcha forzada y se detienen en el km/hora exactos de cualquier evento o bloqueo. |
| **P1** | `V3-05` | `travel_rules_5e.gd` y `travel_encounter.gd` usaban modificadores fijos (`+4/+3/+2`, Mike Naturaleza `+4` en lugar de `+3`, Mía sin desventaja de Sigilo por cota de malla, sin selector de personaje, y sin penalización `-5 PP` en oscuridad con Visión en la oscuridad según PHB p.185). | **Corregido (1.4)** — Fichas completas PDF pp.49/53/57 + sincronización viva sin duplicados desde `StormwreckTable`, selector de personaje activo en `TravelUI`, `roll_skill_check()` y `roll_saving_throw()` con competencia, pericia, ventaja/desventaja y cancelación 5e, Afortunada (repite 1 natural), Valiente, Resistencia enana, Afinidad con la roca, Armadura pesada, estados (`exhaustion`, `poisoned`, `frightened`, `blinded`), efectos temporales y luz tenue/oscuridad PHB. |
| **P1** | `V3-06` | Encuentros oficiales (PDF pp.14–15): esporas de viento usaban `randi_range(2, 8)` uniforme en vez de `2d4`; baño curativo y cosecha de hongos eran repetibles infinitamente; silbato del oso lechuza se podía soplar sin haberlo arrebatado; `check_ambush` cerraba el encuentro de kobolds. | **Corregido (1.5)** — `2d4` independientes (`randi_range(1,4)+randi_range(1,4)`), límite 1 baño/día por personaje (`actor@dN`), cosecha única (`fungi_harvested`), bloqueo de `blow_whistle_calm` hasta lograr `grab_whistle`, filtrado dinámico de botones en `TravelUI` y comprobación individual de sorpresa por PJ. |
| **P1** | `V3-07` | `climb_to_p1` teletransportaba por ratio arbitrario y aplicaba agotamiento universal a todo el grupo al fallar. | **Corregido (1.3)** — Tabla geográfica explícita `TravelTypes.P2_TO_P1_LINKS` (`P2.2→P1.2` km `2.8` `+52 m` `20 min`, `P2.3→P1.3` km `5.8` `+60 m` `25 min`, `P2.4→P1.4` km `8.8` `+60 m` `15 min`), sin agotamiento automático universal (marca `needs_dm_consequence` para decisión del DM). |
| **P1** | `V3-08` | `setup_session()` no restauraba encuentros activos, combates pendientes, efectos activos ni `world_state.active_travel` en orden correcto; además `godot-table/table.gd:194` ignoraba `c9_hull_breach` porque `R1` tenía `destination_spawn_id` no vacío (`from_travel_c1`). | **Corregido (1.6 / Fase 2)** — Persistencia v3 (`SCHEMA_VERSION = 3`) con migración retrocompatible, restauración de `active_event`, `pending_combat`, criaturas, semillas, antorchas y `resume_snapshot` tras aplicar `world_state`, y sobrescritura correcta de `from_travel_c9` en `table.gd`. |
| **P2** | `V3-09` | Flotación de personajes sobre el sendero y escaleras `pleamar_stairs_60m.png` meramente decorativas. | **Diagnosticado cuantitativamente (Fase 3)** — Reservado para reconstrucción visual en Bloque 2 (sin reemplazo masivo en Bloque 1). |
| **P2** | `V3-10` | V2 reportó `load_time_ms = 11343 ms` mezclando creación de ventana, 4 frames Forward+ y compilación de shaders sin separar carga en frío de cambio en caliente. | **Corregido y medido (Fase 4)** — Benchmark dedicado `benchmark_travel_v3.gd` con desglose completo. |
| **P3** | `V3-11` | `wildlife_firefly.png` y `wreck_debris_b.png` generados por `build-travel-2d-art.mjs` no están enlazados aún en `travel_environment.gd`; en entorno headless de `runtime/godot-table` aparecen avisos heredados de `.glb` sin importar en `campamentos`/`pecio` (fuera de alcance del sistema de viajes). | **Registrado** — Inventariado para Bloques 2–4 y seguimiento de `godot-table`. |

---

## 2. Matriz de validación real (separación estricta V5)

### A. Verificado técnicamente (ejecutado en Godot 4.7.2 tras la última edición)

| Categoría | Script | Resultado real | Alcance cubierto |
| --- | --- | --- | --- |
| **Unitaria / contrato V2→V3** | `prototypes/godot-travel/scripts/test_travel_suite.gd` | **40/40 PASS** (`0 FAIL`) | T01–T40 completos (incluyendo T23 actualizado a PHB luz tenue/oscuridad). |
| **Integración motor Travel 2D** | `prototypes/godot-travel/scripts/test_travel_integration_v3.gd` | **6/6 PASS** (`0 FAIL`) | `I01` 8 recorridos completos ida+vuelta (`P1/P2/P3/R1`); `I02` paridad temporal/marcha forzada/antorchas/efectos/parada obligatoria en resumen; `I03` mareas sin mutación global + enlaces `P2.4→P1.4` (`+60 m`, `km 8.8`); `I04` combate 8 estados + 6 desenlaces + distribución `2d4` + 1 baño/día por PJ + bloqueo silbato; `I05` fichas reales, deduplicación, desventaja armadura pesada, Afortunada, Naturaleza `+3`; `I06` roundtrip atómico mid-event + criaturas + Pecio `vanished_forever` + regreso nocturno `P3`. |
| **Integración mesa unificada + LAN HTTP** | `godot-table/test_travel_v3_table.gd` (en `runtime/godot-table`) | **21/21 PASS** (`0 FAIL`) | Retiro 2.5D → Viaje 2D `P1` → LAN `/api/travel/state` sanitizado → `/api/travel/dm` (`403` sin token, `403` escalada móvil, `400` acción inválida, `200` DM autorizado) → `/control travel_action` jugador (`dm_override` bloqueado, acción válida `200`) → desvío a `camp-bosque` y reanudación en `km 2.8` → bote `P3` hasta `pleamar` (`pleamar_b1`) → vuelta a pie `P1` a `retiro` → bloqueo de salida en bote desde Retiro sin override DM → `R1` a `pecio` con entrada exacta `from_travel_c9` + separación CanvasLayer `25` vs `10`. |
| **Regresión LAN mesa** | `runtime/godot-table/table/test_table.gd --table-lan-smoke` | **10/10 PASS** (`0 FAIL`) | Asientos móviles, tokens, epoch, aislamiento entre PJ. |
| **Regresión campamentos** | `prototypes/godot-campamentos/scripts/test_camps_layout.gd` | **297/297 PASS** (`0 FAIL`) | Layout y reglas de los 5 campamentos intactos. |
| **Regresión salidas Retiro/Pleamar/Pecio** | `prototypes/godot-retiro/scripts/test_map_exits.gd` | **128/128 PASS** (`0 FAIL`) | Transiciones 2.5D bidireccionales, letreros, mareas y spawns intactos. |
| **Regresión VTT Pecio** | `prototypes/godot-pecio/scripts/test_vtt_interfaces.gd` | **59/59 PASS** (`0 FAIL`) | Contratos UI/combate/inventario de Pecio intactos. |

### B. Separación explícita de estado (V5)

- **Construido:** Sí (correcciones `1.1–1.7`, suites Fase 2, herramental comparativo Fase 3, benchmark 1080p Fase 4).
- **Verificado técnicamente:** Sí (suites automatizadas + benchmark Forward+ ejecutados).
- **Revisado visualmente (estándar artístico V3):** **NO** (Bloque 1 no reemplaza arte masivamente; la reconstrucción visual comienza en Bloque 2 sobre `P1`).
- **Aceptado por el usuario:** **PENDIENTE**.
- **Probado físicamente en mesa presencial (proyector secundario + móviles LAN reales + dados físicos):** **PENDIENTE**.

---

## 3. Fase 3 — Preparación artística (sin reemplazo masivo)

### 3.1. Preservación de baseline V2 y comparación reproducible
- Capturas V2 preservadas intactas en `output/travel-2d-v2-baseline/qa/` (copia protegida de `output/travel-2d-v2/`) junto con las 8 referencias 3D originales en `output/travel-2d-v2-baseline/refs-3d/` (`retiro-overview.png`, `retiro-pier-boat.png`, `retiro-pleamar-high.png`, `retiro-pleamar-low.png`, `pleamar-coves-b1.png`, `pecio-compass-rose.png`, `camp-forest-pleamar.png`, `camp-coastal-refuge.png`).
- Creado [`scripts/build-travel-v3-comparison.mjs`](../../scripts/build-travel-v3-comparison.mjs), reutilizando [`scripts/lib/visual-comparison.mjs`](../../scripts/lib/visual-comparison.mjs) para generar `output/travel-2d-v3-b1/comparison_v2_to_v3.html` y `baseline_v2_hashes.json` (17 tomas canónicas registradas con SHA-256).

### 3.2. Diagnóstico cuantitativo de flotación de personajes y escaleras
Análisis directo de los PNG reales y del código de `travel_environment.gd` y `travel_party.gd`:

1. **Causa raíz de la flotación sobre el camino (`18.6 px` a `~24 px` de desfase vertical):**
   - `path_dirt_cliff.png`, `path_rock_ledge.png` y `path_sand_cove.png` (`512×128 px`) tienen sus 12 filas superiores transparentes (`topSolidY = 12`, `botSolidY = 127`).
   - `travel_environment.gd:358-359` los coloca en `y = PATH_Y - 26.0 = 629.0` con `scale.y = 2.55`, por lo que el **borde sólido visual superior del camino comienza en `y = 629.0 + 12 × 2.55 = 659.6 px`**.
   - Sin embargo, `TravelParty.layout_formation()` (`travel_party.gd:135-146`) posiciona al grupo en `PATH_Y + [-14, +4, +20]` = **`y = [641.0, 659.0, 675.0]`**.
   - Consecuencia directa: el héroe en **vanguardia (`y = 641.0 px`) queda `18.6 px` por encima del borde superior del terreno**, visualmente flotando sobre el mar/horizonte.
   - Agravante: los atlas de héroes en `frames.json` incluyen un margen inferior transparente (`clearance.bottom = 6 px` sobre celdas de `192–208 px`) y `travel_party.gd:87,199` aplica `spr.offset = Vector2(0, -0.48 * frame_h)` sobre la altura total del frame en lugar de anclar a los píxeles reales de los pies (`botSolidY`), sumando otros `~4–7 px` de levitación sobre la sombra de contacto (`shadow.position = Vector2(0, -3)`).
2. **Diagnóstico de las escaleras de Pleamar (`pleamar_stairs_60m.png`):**
   - `pleamar_stairs_60m.png` (`320×260 px`, `topSolidY = 33`, `botSolidY = 256`) se instancia en `travel_environment.gd:446` como un `Sprite2D` plano (`z_index = -2`, `position = Vector2(x1 - 240.0, 566.0)`, `scale = 1.50`).
   - **No es transitable ni tiene curva de elevación:** ni `TravelEnvironment` expone `get_ground_y(world_x)` ni `TravelParty` ajusta su `Y` siguiendo la pendiente de la escalera, por lo que los personajes atraviesan horizontalmente el dibujo sin descender/ascender peldaños.
3. **Arquitectura recomendada para Bloques 2–4 (sin reescribir `TravelController`):**
   - Añadir a `TravelEnvironment` un perfil de suelo continuo `sample_ground_y(world_x) -> float` (con rampas y tramos escalonados reales en `P1.4` y desniveles suaves en cornisas/calas) y un borde superior de camino garantizado `≤ min_band_y - 24 px`.
   - Calibrar el pivote de pies de cada sprite mediante `used_rect.end.y` real de cada animación en `TravelSpriteAdapter`, fijando la sombra de contacto en `(0, 0)` exacto del suelo `sample_ground_y(x) + band_y`.
   - Introducir capas de profundidad real (siluetas intermedias atmosféricas, primer plano con desenfoque/oscurecimiento de encuadre, transiciones de bioma con máscaras y sprites compuestos de mayor resolución artística sin tocar el controlador lógico).

### 3.3. Auditoría de `scripts/build-travel-2d-art.mjs` e inventario de los 36 PNG

`build-travel-2d-art.mjs` es un generador procedural determinista con ruido fBM + dithering Bayer 4×4; útil como bloqueo funcional V2, pero insuficiente en volumen, silueta, sombreado pictórico y riqueza de materiales para el estándar HD-2D / 2D premium de V3.

| Clasificación | Cantidad | Activos PNG (`prototypes/godot-travel/assets/art/`) | Acción prevista en Bloques 2–4 |
| --- | ---: | --- | --- |
| **Definitivo** | **0** | *(ninguno)* | Ningún PNG procedural de V2 alcanza aún estándar final de producción V3. |
| **Reutilizable (ajustable)** | **8** | `clouds_strip.png` (640×128), `distant_archipelago.png` (640×160), `island_ridge_far.png` (640×180), `rowboat_lantern.png` (28×38), `rowboat_wake.png` (148×40), `wildlife_gull.png` (44×32), `wildlife_crab.png` (28×20), `wildlife_firefly.png` (16×16, enlazar en código) | Mantener como base secundaria o refinar paleta/suavizado/silueta con menor prioridad. |
| **Provisional (mejorar)** | **12** | `rail_wooden.png` (180×64), `retiro_waypost.png` (76×100), `camp_canvas_props.png` (200×150), `fern_cluster.png` (88×56), `coastal_shrub.png` (92×64), `reeds_tuft.png` (64×68), `rowboat_oar.png` (68×24), `wreck_debris_a.png` (128×64), `wreck_debris_b.png` (128×64, enlazar), `cliff_waterfall.png` (110×240), `sea_arch.png` (260×180), `retiro_pier.png` (300×140) | Repintar / aumentar definición, sombreado direccional y anclaje al terreno/agua. |
| **Reemplazar (prioritario)** | **16** | `path_dirt_cliff.png` (512×128), `path_rock_ledge.png` (512×128), `path_sand_cove.png` (512×128), `pine_tree_0.png`, `pine_tree_1.png`, `pine_tree_2.png`, `pine_tree_3.png` (144×216), `basalt_cliff_tall.png` (220×260), `retiro_cloister.png` (360×220), `pleamar_stairs_60m.png` (320×260), `pleamar_b1_cave.png` (340×240), `hot_springs_pool.png` (280×160), `rowboat_hull.png` (176×78), `dragon_bones_reef.png` (320×190), `compass_rose_wreck.png` (440×280), `compass_rose_ghost_mist.png` (440×280) | Reconstrucción artística prioritaria empezando por los suelos, pinos, acantilados, claustro y escaleras transitables de **P1 en Bloque 2**, luego P2/P3/R1 en Bloques 3–4. |

---

## 4. Fase 4 — Benchmark reproducible Forward+ (`1920×1080`)

Ejecutado mediante `prototypes/godot-travel/scripts/benchmark_travel_v3.gd` en ventana real `1920×1080` Vulkan Forward+ (sin `--headless`), guardado en `output/travel-2d-v3-b1/benchmark_1080p.json`.

- **Hardware:** `Intel(R) Core(TM) i7-10510U CPU @ 1.80GHz` (8 hilos) · `NVIDIA GeForce MX350` (Vulkan 1.1.119 Forward+)
- **Configuración:** `1920×1080`, `VSync = 1` (activo a 60 Hz), `Engine.max_fps = 0`, 12 frames de calentamiento + **120 muestras reales (`~2.0 s`) por escenario** (960 frames totales medidos).

### 4.1. Carga en frío vs cambio de ruta en caliente (explicación de los `11.34 s` de V2)

| Fase medida | Tiempo real (ms) | Notas |
| --- | ---: | --- |
| `ResourceLoader.load("travel_stage.tscn")` | **1.76 ms** | Carga del PackedScene en memoria. |
| `instantiate() + add_child() + _ready()` | **199.78 ms** | Construcción de nodos, carga de arte base y setup inicial. |
| Primer frame Forward+ renderizado | **5116.76 ms** | Compilación inicial de pipelines Vulkan/shaders + subida inicial de atlas de personajes. |
| Escena fría estabilizada (4 frames) | **5325.88 ms** | **Por qué V2 midió `11343 ms`:** `capture_travel_qa.gd:10-18` cronometraba en un único bloque el arranque en frío sin caché previa + creación de ventana 1080p + compilación inicial de shaders + 4 frames completos (y el script posterior sumaba 26 guardados PNG y generación HTML). |
| Cambio en caliente → `P1` | **11.00 ms** | Con recursos ya residentes. |
| Cambio en caliente → `P2` | **39.44 ms** | Reconstrucción de calas, cascada y arcos. |
| Cambio en caliente → `P3` | **48.56 ms** | Reconstrucción de puerto, bote y mar. |
| Cambio en caliente → `R1` | **15.52 ms** | Reconstrucción de arrecife y pecio. |

### 4.2. Métricas por escenario (`1920×1080` Forward+, VSync ON)

| Escenario | FPS avg | FPS 1% low | FPS min | Frame avg / p95 / p99 (ms) | Draw calls máx | Objetos máx | RAM estática pico | VRAM pico |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| `S1_P1_normal_day` | 60.0 | 54.4 | 52.0 | 16.68 / 18.06 / 18.36 | 46 | 288 | 72.8 MB | 207.2 MB |
| `S2_P2_tide_rising_mist` | 60.0 | 54.2 | 53.0 | 16.66 / 17.78 / 18.42 | 49 | 567 | 74.8 MB | 208.8 MB |
| `S3_P3_boat_calm` | 60.2 | 55.4 | 55.2 | 16.64 / 17.62 / 18.08 | 35 | 257 | 74.6 MB | 208.8 MB |
| `S4_R1_storm_night` | 60.0 | 54.0 | 51.8 | 16.64 / 17.58 / 18.52 | 38 | 265 | 83.2 MB | 208.8 MB |
| `S5_encounter_hot_springs_hud` | 60.0 | 48.6 | 39.6 | 16.66 / 18.96 / 20.58 | 71 | 719 | 91.0 MB | 215.0 MB |
| `S6_segment_transition_cinematic` | 60.0 | 49.2 | 36.4 | 16.66 / 17.54 / 20.32 | 56 | 398 | 91.0 MB | 215.0 MB |
| `S7_dm_panel_open` | 60.0 | 55.4 | 53.2 | 16.66 / 17.50 / 18.06 | **158** | 1057 | 91.6 MB | 219.4 MB |
| `S8_dual_projector_viewport` | 60.0 | **44.6** | **33.4** | 16.66 / 18.74 / 22.42 | 72 | 346 | 91.6 MB | 227.8 MB |

---

## 5. Riesgos abiertos y seguimiento para Bloques 2–4

1. **Integración táctica 3D directa desde viaje (P2):** Actualmente `combat_pause_requested` suspende el viaje en el km exacto, registra `pending_combat_handoff` en `StormwreckTable` y exige resolución explícita del DM (`resolve_combat` con 6 desenlaces), sin destruir criaturas automáticamente. La transición automática a un tablero táctico de encuentro de camino dedicado (más allá de la resolución DM/mesa física) queda lista para conectarse cuando existan escenarios de escaramuza de ruta.
2. **Margen de rendimiento en proyector dual + panel DM (P2):** En `NVIDIA MX350` con doble viewport `1920×1080` (`S8`) el `1% low` bajó a `44.6 FPS` (`p99 22.42 ms`), y `S7` alcanza `158` draw calls por botones UI. En Bloques 2–4 convendrá vigilar presupuestos de overdraw y shaders de paralaje para mantener `≥55 FPS` estables en MX350.
3. **Advertencias previas de GLB en `runtime/godot-table` headless (P3):** En pruebas headless sobre `camp-bosque` y `pecio` aparecen recursos `.glb` sin `.scn` preimportado en `.godot/imported/` (ajeno al sistema de viajes 2D); en ejecución gráfica normal con importación previa de Godot no bloquea, pero conviene tenerlo registrado.
4. **Pendiente de validación física:** Sesión presencial real en proyector externo + dispositivos móviles LAN + dados físicos.
