# Travel System 2D V3 — Bloque 2/4: Reconstrucción Artística Premium de los Escenarios

- **Fecha:** 2026-12-01 / 2026-12-02
- **Rama / Worktree:** `feat/travel-2d-v3` (`c:\Users\User\Desktop\Dungeons\tmp\travel-2d-v2`)
- **Alcance:** Reconstrucción visual integral 100% 2D sobre la base consolidada de Bloque 1/4, manteniendo intactos el motor de reglas D&D 5e, simulación temporal, combate de 8 estados, mareas de 6 h, seguridad LAN y cero escenas 3D dentro de Viajes.
- **Referentes artísticos y contrato:** [`docs/design/TRAVEL_2D_VISUAL_REFERENCES_20261201.md`](../design/TRAVEL_2D_VISUAL_REFERENCES_20261201.md) y [`docs/design/TRAVEL_2D_V3_ART_CONTRACT.md`](../design/TRAVEL_2D_V3_ART_CONTRACT.md) (*Octopath Traveler II*, *Sea of Stars*, *Kingdom Two Crowns*, *Eastward*, *Triangle Strategy*, *Divinity*, *Pillars of Eternity*).

---

## 1. Arquitectura visual V3 implementada (100% 2D)

### 1.1. Contrato artístico y biblioteca pictórica V3 (`45` PNG transparentes)
- Creada la biblioteca `prototypes/godot-travel/assets/art/v3/` con **45 recursos PNG transparentes de alta resolución** (`TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`), inventariados con dimensiones, procedencia y SHA-256 en [`prototypes/godot-travel/assets/art/v3/SOURCE_MANIFEST_V3.json`](../../prototypes/godot-travel/assets/art/v3/SOURCE_MANIFEST_V3.json) y registrados en [`LICENSES_AND_CREDITS.md`](../../LICENSES_AND_CREDITS.md):
  - **Cielo y horizonte (11):** 8 nubes asimétricas únicas (`v3_cloud_*`) despilled sin halo magenta/lavanda + 3 siluetas de islas/farallones volcánicos lejanos (`v3_far_island_peak`, `v3_far_seastacks`, `v3_far_bluff`).
  - **Geología y terreno continuo (7):** 4 acantilados y arcos basálticos columnares (`v3_cliff_buttress`, `v3_cliff_seastack`, `v3_cliff_stepped`, `v3_cliff_arch`) + 3 franjas horizontales continuas sin costuras `1024×665` (`v3_terrain_basalt`, `v3_terrain_forest`, `v3_terrain_cove`).
  - **Vegetación costera y flora (12):** 6 arquetipos de pino costero y tronco caído (`v3_pine_ancient`, `v3_pine_windbent`, `v3_pine_double`, `v3_pine_sweeping`, `v3_pine_cluster`, `v3_pine_young_snag`, `v3_fallen_log`) + 5 agrupaciones de flora/roca (`v3_flora_fern`, `v3_flora_heather`, `v3_flora_seagrass`, `v3_flora_boulders`, `v3_flora_wildflowers`).
  - **Hitos arquitectónicos, náuticos y props humanos (15):** `v3_retiro_monastery` (claustro de caliza, tejados de terracota y templo A5 de Bahamut en risco), `v3_camp_pleamar` (refugio de lona, hoguera con trípode y caldero, banco de tronco y cajas), `v3_hot_springs_pool` (pozas termales turquesa escalonadas con vapor translúcido y setas bioluminiscentes), `v3_pleamar_b1_cave` (boca marina B1 en basalto con reflejo turquesa y hongos brillantes), `v3_retiro_pier`, `v3_rowboat_hull`, `v3_dragon_bones_reef`, `v3_compass_rose_wreck`, `v3_compass_rose_ghost`, `v3_rail_weathered`, `v3_stone_wall`, `v3_bahamut_cairn`, `v3_trail_lantern`, más señalética reutilizada del proyecto (`v3_sign_dragon_post`, `v3_sign_dragon_plaque`) con rótulos vivos `Metamorphous`.

### 1.2. Shaders, parallax, terreno real y apoyo de personajes
- **Cielo y atmósfera (`travel_sky.gdshader`, `travel_atmosphere_grade.gdshader`):** gradiente Rayleigh de 3 paradas (`zenith`/`mid_sky`/`horizon`), sol/luna circulares corregidos por relación de aspecto, estrellas finas puntuales, dither anti-banding, 3 capas de nubes con deriva diferenciada (`0.04` / `0.09` / `0.15`) y velado atmosférico anclado dinámicamente a `horizon_uv_y`.
- **Océano pictórico (`travel_ocean_2d.gdshader`):** oleaje FBM en perspectiva óptica (3 octavas optimizadas), gradiente de profundidad (`deep` → `mid` → `shallow`), corrientes, reflejo roto de sol/luna, espuma horizontal regulada por `shore_foam_amount` (`0.0` en mar abierto para evitar estrías verticales), iridiscencia de Pleamar y neblina de horizonte.
- **Terreno curvo real (`sample_ground_y(world_x)` + `ArrayMesh`):** perfil de altura continuo con interpolación Hermite suave por ruta (`P1`: terraza Retiro → bosque ondulado → cresta basáltica elevada de `P1.3` → descenso tallado de 60 m en `P1.4`; `P2`: bajada a calas intermareales). Mallas `MeshInstance2D` con UV continuo y transición alfa solapada entre biomas (0 costuras verticales, 0 ruido repetitivo plano) y seguimiento vertical suave de `Camera2D` en `travel_presentation.gd`.
- **Registro exacto de Parallax2D y apoyo real de actores (`travel_sprite_adapter.gd`, `travel_party.gd`, `travel_encounter.gd`, `travel_vehicle.gd`):** corrección de la fórmula de registro `Parallax2D` (`world_x * sx + VIEWPORT_W * 0.5 * (1.0 - sx)`), `compute_foot_offset()` por `used_rect.end.y` cacheado (0 flotación en Mía, Mike, Trinity y criaturas de encuentro) y tripulación sentada encajada dentro del casco `v3_rowboat_hull.png` con volteo correcto del bote en vuelta Oeste.
- **Iluminación unificada por profundidad y partículas suaves:** tinte atmosférico coherente en las 12 capas para las 7 fases del día y todos los climas, halos cálidos en faroles/hogueras al anochecer, lluvia en trazos diagonales (`_rain_streak_tex`), niebla/esporas radiales blandas (0 partículas cuadradas) y ocultación nocturna/tormenta de gaviotas.

---

## 2. Puerta piloto `P1.3` y reconstrucción por tramos

1. **Escena piloto `P1.3` (Gran mirador y cresta basáltica):** validada primero mediante `capture_pilot_p1_3.gd` en `1920×1080` Forward+ (día, sin HUD, arco/farol, amanecer y noche+tormenta). La inspección visual permitió corregir antes de escalar al resto de tramos: (a) bordes rectos de `v3_fg_canopy_frame` sustituidos por helechos/gramíneas orgánicas en borde inferior, (b) registro de `Parallax2D` para abrir completamente el panorama marino tras los héroes, (c) despill del borde de nubes, (d) textura de lluvia/niebla suave, y (e) centrado tipográfico de carteles de dragón.
2. **`P1.1` (Salida del Retiro):** monasterio reconocible del Retiro del Dragón con claustro de caliza y templo A5 de Bahamut al fondo, muretes de sillería con hiedra, farol, hito de Bahamut, cartel `"Pleamar · Acantilados →"` despejado y transición de santuario a pinar costero.
3. **`P1.2` (Pinar costero del viento y claro del campamento):** bosque de pinos multicapa con 6 arquetipos diferenciados, atisbos del océano entre troncos, troncos caídos musgosos, claro luminoso del Campamento del Bosque con toldo, hoguera con trípode y caldero, banco y cartel `"Campamento del Bosque"`. Corregidos los fragmentos flotantes detectados en revisión (`v3_pine_grove_mid.png` retirado y sustituido por arquetipos limpios).
4. **`P1.4` (Escaleras de 60 m hacia Pleamar — ida y vuelta):** acantilado basáltico variado (sin siluetas clonadas), tramos escalonados tallados siguiendo la pendiente real descendente (`582 → 792`), barandillas, hito, faroles de rellano, helechos húmedos y llegada directa a la boca marina bioluminiscente B1 de Pleamar. En vuelta Oeste (`qa_dir_p1_return_stairs.png`), los héroes ascienden por la misma pendiente sin espejar el mapa.
5. **Extensión coherente a `P2`, `P3` y `R1`:** calas arenosas con charcas turquesa, Refugio Costero, arcos marinos y Aguas Termales humeantes con dracos de humo en `P2`; embarcadero del Retiro, monasterio en risco y bote de roble canónico hacia Pleamar en `P3`; mar norte brumoso, Arrecife de Huesos del Dragón y pecio del *Rosa de los Vientos* (estado intacto y bruma espectral de maldición disipada, preservando `CompassRoseWreckSprite` y los 8 estados narrativos) en `R1`.

---

## 3. Evidencia visual y comparativa reproducible V2 → V3

- **Galería completa V3 (`35` capturas `1920×1080` Forward+):** `output/travel-2d-v3-b2/qa/` (los 16 tramos `qa_seg_P1_1..R1_4`, 8 tomas interiores y sin HUD de `P1.1–P1.4`, amanecer, noche+tormenta, vuelta escaleras `P1.4`, pleamar `P2.4`, 3 encuentros oficiales, proyector limpio vs panel DM, bruma del pecio y regreso nocturno al Retiro).
- **Comparativa interactiva Antes/Después (clic para superponer + teclado + lupa + registro SHA-256):** `output/travel-2d-v3-b2/comparison_v2_to_v3.html` (`23` pares exactos `1920×1080`, `46` hashes SHA-256 comparando `output/travel-2d-v2-baseline/qa/` frente a `output/travel-2d-v3-b2/qa/`, generada por [`scripts/build-travel-v3-comparison.mjs`](../../scripts/build-travel-v3-comparison.mjs) reutilizando [`scripts/lib/visual-comparison.mjs`](../../scripts/lib/visual-comparison.mjs)).

---

## 4. Verificación técnica y rendimiento (`1920×1080` Forward+ · `NVIDIA GeForce MX350`)

### 4.1. Batería de regresión tras el último cambio (**561/561 PASS, 0 FAIL**)
| Suite | Entorno | Resultado |
| --- | --- | --- |
| `node scripts/build-godot-table.mjs` | Mesa unificada (`17.831` archivos sincronizados) | **OK (`EXIT=0`)** |
| `test_travel_suite.gd` (`T01–T40`) | `prototypes/godot-travel` | **40/40 PASS (`0 FAIL`)** |
| `test_travel_integration_v3.gd` (`I01–I06`) | `prototypes/godot-travel` | **6/6 PASS (`0 FAIL`)** |
| `test_travel_v3_table.gd` | `runtime/godot-table` (mesa + LAN + C9) | **21/21 PASS (`0 FAIL`)** |
| `test_table.gd -- --table-lan-smoke` | `runtime/godot-table` | **10/10 PASS (`0 FAIL`)** |
| `test_camps_layout.gd` | `prototypes/godot-campamentos` | **297/297 PASS (`0 FAIL`)** |
| `test_map_exits.gd` | `prototypes/godot-retiro` | **128/128 PASS (`0 FAIL`)** |
| `test_vtt_interfaces.gd` | `prototypes/godot-pecio` | **59/59 PASS (`0 FAIL`)** |
| **Total verificado** | | **561/561 PASS (`0 FAIL`)** |

### 4.2. Rendimiento GPU real (`1920×1080` Forward+, `NVIDIA GeForce MX350`)
Medición GPU pura sin limitador de suspensión (`VSYNC_DISABLED`, 90 frames por escena tras calentamiento, tras la última micro-optimización):

| Escenario (`1920×1080` Forward+) | FPS medio | FPS p95 | Frametime medio | Frametime p95 | Draw calls máx. | RAM estática | VRAM |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `P1.2` Bosque + Campamento | **280.6** | 170.1 | 3.55 ms | 5.90 ms | 73 | 62.2 MB | 235.5 MB |
| `P1.3` Gran mirador (día) | **295.7** | 184.2 | 3.40 ms | 5.45 ms | 72 | 62.2 MB | 235.5 MB |
| `P2.3` Aguas Termales | **257.9** | 153.3 | 3.90 ms | 6.50 ms | 54 | 69.5 MB | 239.4 MB |
| `P3.1` Bote + Embarcadero + Retiro | **296.8** | 177.2 | 3.35 ms | 5.65 ms | 52 | 80.8 MB | 240.1 MB |
| `R1.4` Pecio noche + tormenta | **230.2** | 143.9 | 4.35 ms | 6.95 ms | 44 | 89.4 MB | 242.3 MB |

*(Nota metodológica honesta: la corrida previa con `benchmark_travel_v3.gd` en `vsync_mode = 1` durante reposo de pantalla de Windows registró `draw_calls = 43–186`, `RAM = 74.4–93.4 MB`, `VRAM = 242.4–261.6 MB` y `frametime_min = 3.38–4.64 ms`, con `p95 = 265 ms` atribuible al recorte de presentación en segundo plano de Windows; la sonda GPU directa `VSYNC_DISABLED` confirma `3.35–4.35 ms/frame` reales.)*

---

## 5. Estado de validación y separación obligatoria

- **Construido:** contrato artístico V3, 45 PNG pictóricos transparentes con manifiesto SHA-256, motor parallax/spline/shaders V3 y reconstrucción de los 16 tramos (`P1`, `P2`, `P3`, `R1`) sincronizados en `runtime/godot-table`.
- **Verificado técnicamente:** **561/561 PASS (`0 FAIL`)** + métricas reales `1920×1080` Forward+ (`230–297 FPS` GPU puros, `44–73` draw calls, `<243 MB` VRAM).
- **Revisado visualmente (por la IA):** inspeccionadas directamente mediante lectura de imagen la puerta piloto `P1.3` (5 planos + re-captura), los 11 hitos/props recién recortados, `v3_pleamar_b1_cave.png` y 16 capturas clave de la galería final de 35 planos (`P1.1–P1.4`, vuelta `P1.4`, `P2.2–P2.4`, `P3.1`, `R1.3–R1.4`, `qa_tide_p2_b1_high`, `qa_enc_fume_drakes`, `qa_pecio_curse_mist`, `qa_retiro_night_homecoming`).
- **Aceptado por el usuario:** **PENDIENTE** (revisar `output/travel-2d-v3-b2/comparison_v2_to_v3.html`).
- **Probado físicamente en mesa/proyector/móviles LAN:** **PENDIENTE** (Bloques 3–4 y prueba presencial).
