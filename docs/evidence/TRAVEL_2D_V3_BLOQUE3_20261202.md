# Travel System 2D V3 — Bloque 3/4: Iluminación Artística 2D, Integración de Actores, Atmósfera y Mundo Vivo

- **Fecha:** 2026-12-02
- **Rama / Worktree:** `feat/travel-2d-v3` (`c:\Users\User\Desktop\Dungeons\tmp\travel-2d-v2`)
- **Base de partida:** Bloque 2/4 (`6c52f9e7`, arte 100% 2D V3 validado) y Bloque 1/4 (reglas D&D 5e, simulación unificada, combate de 8 estados, mareas de 6 h y seguridad LAN).
- **Principio estricto:** 100% 2D (cero escenas 3D dentro de Viajes), reutilización de recursos de audio/sprites con licencia del propio repositorio (cero activos ni música comerciales), separación estricta entre iluminación artística visual y reglas mecánicas de visión D&D 5e.

---

## 1. Arquitectura y mejoras implementadas (Fases 1–9)

### Fase 1 — Iluminación artística 2D continua (`24 h`)
- **Curva horaria continua (`travel_environment.gd::_compute_phase_lighting`):** transición progresiva por hora decimal (`0.0..24.0`) entre **Amanecer** (`05:00–07:30`, luz rasante cálida desde el este y contraste frío), **Mañana y Mediodía** (`07:30–15:30`, luz natural diferenciada y sombras compactas), **Tarde y Atardecer** (`15:30–20:40`, contraluz dorado/rojizo desde el oeste, reflejos alineados en el océano y sombras alargadas), **Crepúsculo** (`20:40–21:30`) y **Noche auténtica** (`21:30–05:00`, cielo marino profundo, estrellas visibles, luna en encuadre superior derecho, siluetas oscuras en vegetación y **nubes nocturnas oscuras `clear_max=0.29 / storm_max=0.15` — cero nubes blancas brillantes de noche**).
- **Luces reales `PointLight2D` con culling de visibilidad por cámara/energía:** integradas en faroles de sendero, hoguera del Campamento del Bosque (`P1.2` / `P2.2`), farol del embarcadero del Retiro, bioluminiscencia de Aguas Termales (`P2.3`/`P3.3`) y Boca B1 de Pleamar (`P1.4`/`P2.4`/`P3.4`), antorcha de vanguardia (`TravelParty`) y farol de proa del bote (`TravelVehicle`), apagándose automáticamente fuera de rango (`>1350 px`) o con `energy <= 0.02` para ahorrar pasadas de luz 2D en Forward+.
- **Sombreado físico del terreno (`shaders/travel_terrain_2d.gdshader`):** oscurecimiento de roca húmeda, brillo especular mojado, charcos con reflejo del cielo sobre la franja del sendero (`trail_uv_y`), luz rasante cálida en cresta al amanecer/atardecer y destello de relámpago.
- **Sombras proyectadas y zonas de sombra arbórea:** `_shade_zones` y `_trail_shadows` bajo los pinos y paredes de `P1.4` desplazándose y estirándose dinámicamente con el ángulo solar (`light_dir_x`), junto a `sample_shade_factor(x)` y `sample_local_warm_light(x)` consumidos por héroes y criaturas.

### Fase 2 — Integración y animación natural de personajes (`travel_party.gd`, `travel_sprite_adapter.gd`, `travel_actor_integration.gdshader`)
- **Apoyo real multifotograma:** `compute_foot_offset()` audita hasta 8 fotogramas del ciclo para apoyar las suelas sobre `sample_ground_y(world_x)` sin flotación ni hundimiento; sombras de contacto y sombra proyectada inclinadas según la pendiente (`sample_ground_slope`).
- **Movimiento natural bajo compresión temporal:** blend suave `idle ↔ walk` (`_move_blend`), fases desincronizadas por personaje, inclinación biomecánica sutil en subidas/bajadas de `P1.4` sin deformar sprites, y limitación de `speed_scale` (`0.82..1.68`) incluso con compresión `8x`.
- **Iluminación coherente sin halos artificiales:** `rim_strength` direccional aplicado únicamente cuando el sol/luna lo justifica (anulado bajo lluvia/tormenta), atenuación bajo copas de árboles (`shade_factor`), rebote cálido acotado (`warm_total <= 0.72` para evitar sobreexposición junto a hogueras) y reacciones contextuales (`alert`, `caution`, `wonder`, `gust`).

### Fases 3 y 4 — Meteorología cinematográfica y VFX por bioma/hora/clima (`travel_weather.gd`, `travel_environment.gd`, `travel_sky.gdshader`, `travel_atmosphere_grade.gdshader`, `travel_foliage_sway.gdshader`)
- **Clima completo y creíble:** brisa, ráfagas de viento ondulantes (`gust_strength` flexionando copas de pinos), **manto nuboso tormentoso oscuro (`storm_deck` FBM 3 octavas)** que sustituye las nubes claras en tormenta, lluvia oblicua alineada al viento en **2 planos de profundidad** (`RainParticles` + `RainFarParticles`) + **salpicaduras en suelo** (`RainSplashParticles`), **8 bancos de niebla multicapa** en 3 planos de paralaje (`L3`/`L5`/`L7`), relámpagos infrecuentes retroiluminando fisuras nubosas con señal `thunder_triggered` diferida físicamente y arcoíris óptico post-lluvia (`rainbow_strength`).
- **VFX específicos con texturas propias no cuadradas (activados estrictamente por bioma/hora/clima):** hojas/acículas arrastradas en pinares con viento (`LeafParticles`), motas de polen en claros soleados (`PollenParticles`), espuma/spray marino en acantilados y bote (`SeaSprayParticles`), luciérnagas doradas en bosque nocturno y esporas cian-turquesa en Aguas Termales y Pleamar B1 (`SporeFireflyParticles`), además de rayos crepusculares direccionales alineados a `cel_uv.x`.
- **Modo `Efectos reducidos` (`reduced_effects`):** conmutador accesible desde Panel DM y API LAN que atenúa flashes y partículas secundarias para sesiones largas en proyector de mesa.

### Fase 5 — Cámara cinematográfica y las 7 secuencias específicas de `P1` (`travel_presentation.gd`, `travel_types.gd`, `travel_controller.gd`)
- **Cámara flexible no rígida:** seguimiento amortiguado (`smooth_cam_x` / `smooth_base_y`), anticipación direccional (`±115 px`), respiración automática de zoom por POI (`0.95` panorámico en `P1.3`/`R1.4`, `1.03` íntimo en `P1.2`, sesgo vertical en escaleras `P1.4`) y límites suaves de mundo.
- **7 secuencias dedicadas para `P1` (14 totales en catálogo):** `cin_retiro_departure`, `cin_forest_entry`, `cin_forest_clearing`, `cin_cliffs_vista`, `cin_pleamar_cliff_descent`, `cin_pleamar_b1_arrival` y `cin_retiro_homecoming` — todas pausables, saltables, disparables por DM y **no repetitivas** en recorridos posteriores (degradan a un pulso suave de cámara sin bloquear con letterbox).

### Fases 6 y 7 — Mundo vivo y puesta en escena de encuentros sin spoilers (`travel_living_world.gd`, `travel_encounter.gd`, `travel_dm_controller.gd`)
- **`TravelLivingWorld`:** mariposas diurnas, gaviotas con aleteo animado (ocultas de noche/tormenta), cangrejos costeros, cascada brillante en `P2.2`, columnas de vapor geotérmico en `P2.3`/`P3.3` y **7 micro-acontecimientos ambientales contemplativos no bloqueantes** (`micro_bird_flock`, `micro_wind_gust`, `micro_sea_creature`, `micro_pebble_fall`, `micro_shy_critter`, `micro_mist_parting`, `micro_rainbow`), claramente diferenciados de peligros y encuentros jugables.
- **Encuentros enriquecidos y sin spoilers:** dracos de humo ocultos inicialmente bajo el vapor (`alpha = 0.14`, excluidos de `get_focus_world_x()`) hasta superar Percepción CD 10, revelándose con animación y encuadre compartido + sombreado idéntico al de los héroes (`apply_environment_visuals`); eventos propios enlazados a micro-eventos ambientales y reacciones del grupo; y opción explícita **`Resolución abierta (DM)`** en el panel de encuentro.

### Fases 8 y 9 — Audio con crossfade doble y extensión marítima (`travel_audio.gd`, `travel_resource_resolver.gd`, `travel_vehicle.gd`)
- **Audio reutilizando activos con licencia del repo (0 música comercial):** crossfade doble suave (`primary_a/b`, `1.8 s`), capa ambiental secundaria (`secondary_audio_id`), overlay meteorológico, pool SFX de 3 canales con pisadas reales por superficie (`pixabay-footsteps-gravel.mp3`, `pixabay-footsteps-stone.mp3`, `pixabay-footsteps-wood.mp3`), crujido rítmico de bote (`d8-night-sfx-world-boat-creak-02.ogg`), trueno diferido (`stormwreck-sfx-heavy-thunder.mp3`) conectado a `weather.thunder_triggered`, cama musical diferenciada (`music-tempest.wav` en `R1`), pausas de silencio contemplativo y **recuperación progresiva del tema del santuario del Retiro** al volver (`homecoming_blend`).
- **Extensión a `P1`, `P2`, `P3` y `R1`:** en `P3`/`R1`, bote canónico `retiro_rowboat_01` con `PointLight2D` funcional en el farol de proa, partículas de salpicadura al remar (`OarSplashParticles`), estela, reflejo, amortiguación de oleaje en embarque/desembarque (`dock_calm_factor`) y contraste cromático/sonoro entre Pleamar y la tensión del Pecio.

---

## 2. Evidencia visual (variables aisladas) y vídeos reales de ejecución

- **32 capturas `1920×1080` Forward+ (`output/travel-2d-v3-b3/qa/`):**
  - **Matriz A — Hora aislada (misma cámara exacta `5802.0, 386.8`, `P1.3 km 6.0`, clima despejado):** `b3_time_dawn.png` (`sky_luma=0.464`), `b3_time_morning.png` (`0.647`), `b3_time_noon.png` (`0.636`), `b3_time_afternoon.png` (`0.637`), `b3_time_sunset.png` (`0.396`), `b3_time_night_no_torch.png` (`0.149`), `b3_time_night_torch.png` (`0.152`).
  - **Matriz B — Clima aislado (misma cámara exacta `5802.0, 386.8`, `P1.3 km 6.0`, `13:00`):** `b3_wx_clear.png` (`0.636`), `b3_wx_breeze.png` (`0.564`), `b3_wx_mist.png` (`0.389`), `b3_wx_rain.png` (`0.343`), `b3_wx_storm.png` (`0.299`), `b3_wx_storm_lightning.png` (`0.490`), `b3_wx_postrain_rainbow.png` (`0.628`), más `b3_night_storm_p1_3.png` (`0.095`).
  - **Matriz C y D — Iluminación nocturna, mundo vivo, encuentros y comparativas exactas B2→B3:** campamento nocturno con hoguera/luciérnagas (`b3_night_camp_p1_2.png`), Pleamar B1 bioluminiscente (`b3_night_pleamar_b1_p1_4.png`), bandada de aves (`b3_living_bird_flock_p1_3.png`), dracos ocultos vs avistados (`b3_enc_drakes_hidden.png` / `b3_enc_drakes_spotted.png`), bote nocturno con farol regresando al Retiro (`qa_p3_boat_night_lantern.png`), regreso a pie (`qa_p1_return_homecoming.png`) y pares exactos `qa_seg_P1_1..P1_4`, `qa_seg_P2_3`, `qa_seg_P3_2`, `qa_seg_R1_4`.
- **Informe interactivo clic-superponer + SHA-256 (`scripts/lib/visual-comparison.mjs`):** `output/travel-2d-v3-b3/review_bloque3.html` (`20` comparativas exactas `1920×1080` + registro `hashes_b3.json`, generada por [`scripts/generate-travel-v3-b3-report.mjs`](../../scripts/generate-travel-v3-b3-report.mjs)).
- **4 vídeos reales grabados desde Godot 4.7.2 Forward+ (`--write-movie --fixed-fps 30`, `1600×900`, `output/travel-2d-v3-b3/videos/`):**
  | Archivo | Duración / Fotogramas | Tamaño | SHA-256 (16 hex) | Contenido verificado en movimiento |
  | --- | --- | ---: | --- | --- |
  | `clip_01_walk_slopes_living.avi` | `6.07 s` (`182 f @ 30 FPS`) | `35.3 MB` | `d8bea653dafe86f0` | Marcha activa en pendiente/escaleras `P1.3→P1.4`, cámara flexible, ráfaga y bandada de aves |
  | `clip_02_lighting_cycle_24h.avi` | `6.77 s` (`203 f @ 30 FPS`) | `34.5 MB` | `1cb622b6b8534ec3` | Ciclo continuo `05:24 → 22:48` (amanecer, día, atardecer, noche con luna, estrellas y encendido de antorcha) |
  | `clip_03_weather_rain_storm.avi` | `6.07 s` (`182 f @ 30 FPS`) | `34.5 MB` | `acf2ab0cef08ba2b` | Transición Brisa → Lluvia con charcos → Tormenta + relámpago + cinemática `cin_forest_clearing` → arcoíris |
  | `clip_04_boat_p3_r1_maritime.avi` | `6.07 s` (`182 f @ 30 FPS`) | `15.2 MB` | `2ae17468e649fc0b` | Bote remando de noche en `P3` con remos, salpicaduras, estela, farol `PointLight2D` y criatura marina |

---

## 3. Verificación técnica y rendimiento (`1920×1080` Forward+ · `NVIDIA GeForce MX350`)

### 3.1. Batería completa de regresión tras el último cambio (**576/576 PASS, 0 FAIL**)
| Suite | Entorno | Resultado |
| --- | --- | --- |
| `node scripts/build-godot-table.mjs` | Mesa unificada (`17.884` archivos sincronizados incl. `travel_living_world.gd` y `travel_terrain_2d.gdshader`) | **OK (`EXIT=0`)** |
| `test_travel_suite.gd` (`T01–T40`) | `prototypes/godot-travel` | **40/40 PASS (`0 FAIL`)** |
| `test_travel_integration_v3.gd` (`I01–I06`) | `prototypes/godot-travel` | **6/6 PASS (`0 FAIL`)** |
| `test_travel_bloque3.gd` (`B3-01..B3-15`) *(NUEVA)* | `prototypes/godot-travel` | **15/15 PASS (`0 FAIL`)** |
| `test_travel_v3_table.gd` | `runtime/godot-table` (mesa + LAN + C9 + seguridad) | **21/21 PASS (`0 FAIL`)** |
| `test_table.gd -- --table-lan-smoke` | `runtime/godot-table` | **10/10 PASS (`0 FAIL`)** |
| `test_camps_layout.gd` | `prototypes/godot-campamentos` | **297/297 PASS (`0 FAIL`)** |
| `test_map_exits.gd` | `prototypes/godot-retiro` | **128/128 PASS (`0 FAIL`)** |
| `test_vtt_interfaces.gd` | `prototypes/godot-pecio` | **59/59 PASS (`0 FAIL`)** |
| **Total verificado** | | **576/576 PASS (`0 FAIL`)** |

### 3.2. Rendimiento GPU real (`1920×1080` Forward+, `VSYNC_DISABLED`, `NVIDIA GeForce MX350`)
Medido con `prototypes/godot-travel/scripts/probe_gpu_bloque3.gd` tras aplicar el culling de visibilidad a `PointLight2D` inactivos/fuera de cámara y bancos de niebla transparentes (`output/travel-2d-v3-b3/gpu_probe_b3.json`):

| Escenario (`1920×1080` Forward+) | FPS medio | FPS p95 | Frametime medio | Frametime p95 | Draw calls máx. | RAM estática | VRAM |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `P1.2` Bosque + Campamento (día) | **79.4** | 51.9 | 12.60 ms | 19.25 ms | 96 | 72.2 MB | 237.5 MB |
| `P1.3` Gran mirador (día) | **85.7** | 59.5 | 11.65 ms | 16.80 ms | 90 | 73.1 MB | 237.5 MB |
| `P1.3` Noche + Tormenta + Antorcha | **75.9** | 53.7 | 13.15 ms | 18.65 ms | 88 | 80.5 MB | 237.5 MB |
| `P2.3` Aguas Termales + Vapor | **83.1** | 55.6 | 12.05 ms | 18.00 ms | 68 | 87.8 MB | 241.5 MB |
| `P3.1` Bote nocturno + Farol + Retiro | **97.8** | 63.7 | 10.25 ms | 15.70 ms | 60 | 87.6 MB | 242.2 MB |
| `R1.4` Pecio noche + tormenta | **100.8** | 56.5 | 9.90 ms | 17.70 ms | 53 | 101.7 MB | 244.4 MB |

---

## 4. Hallazgos detectados y corregidos durante la verificación

- **P0 corregido — `build-godot-table.mjs` omite archivos sin `git add`:** la primera prueba en `runtime/godot-table` detectó un error de parseo porque `travel_living_world.gd` y `travel_terrain_2d.gdshader` aún no estaban añadidos al índice de Git (`git ls-files`). Corregido al registrarlos, reensamblar la mesa (`17.884` archivos) y pasar `test_travel_v3_table.gd` **21/21 PASS**.
- **P1 corregido — Luna y estrellas cortadas por el borde superior del encuadre nocturno:** detectado en la primera inspección visual; ajustada la banda estelar (`v < 0.90`) en `travel_sky.gdshader` y `cel_uv = Vector2(0.74, 0.59)` en `travel_environment.gd`, dejando luna y estrellas limpiamente visibles en encuadre.
- **P1 corregido — Sobreexposición en vanguardia junto a hoguera con antorcha activa:** detectado al inspeccionar `b3_night_camp_p1_2.png`; limitado `warm_total <= 0.72` en `travel_actor_integration.gdshader` y suavizado el rango de `PartyTorchLight2D`, validado de nuevo en `frame_clip_03_storm_flash.png`.
- **P2 corregido — Coste de `PointLight2D` inactivos/fuera de cámara en Forward+:** el primer perfilado en `P1.3` día registró `66.4 FPS` por luces apagadas o lejanas aún visibles; el culling de visibilidad (`energy > 0.02 && dist_x < 1350`) elevó `P1.3` a `85.7 FPS` (`p95 = 59.5`) y `P1.3` noche+tormenta a `75.9 FPS`.
- **P3 corregido — Tipado estricto en ternario de `TravelAudio` y normalización de `get_wave_choppiness()`:** resueltos antes de las capturas finales (`T01–T40` **40/40 PASS**).

---

## 5. Estado de validación y separación obligatoria

- **Construido:** iluminación artística 2D continua (`24 h`) con luces `PointLight2D` y shader de terreno húmedo/charcos, integración avanzada de actores con apoyo multifotograma y velocidad acotada, meteorología cinematográfica con manto tormentoso, lluvia 2 planos, bancos de niebla multicapa, modo `Efectos reducidos`, VFX específicos por bioma, 7 secuencias cinematográficas de `P1`, `TravelLivingWorld` con 7 micro-eventos contemplativos, encuentros sin spoilers + `Resolución abierta (DM)`, audio con crossfade doble y extensión marítima `P3`/`R1`, todo sincronizado en `runtime/godot-table`.
- **Verificado técnicamente:** **576/576 PASS (`0 FAIL`)** incluyendo los 15 tests específicos de Bloque 3 (`B3-01..B3-15`), `1920×1080` Forward+ `75.9–100.8 FPS` en MX350 y `4` vídeos reales a `30 FPS` fijos (`0` errores de ejecución).
- **Revisado visualmente (por la IA):** inspeccionadas directamente mediante lectura de imagen 14 capturas `1920×1080` (`b3_time_dawn`, `b3_time_sunset`, `b3_time_night_torch`, `b3_wx_rain`, `b3_wx_storm`, `b3_wx_storm_lightning`, `b3_wx_postrain_rainbow`, `b3_night_camp_p1_2`, `b3_night_pleamar_b1_p1_4`, `b3_living_bird_flock_p1_3`, `b3_enc_drakes_hidden`, `b3_enc_drakes_spotted`, `qa_p3_boat_night_lantern`) más 3 fotogramas clave de los vídeos grabados (`frame_clip_01_walk_slopes`, `frame_clip_03_storm_flash`, `frame_clip_04_boat_night`).
- **Aceptado por el usuario:** **PENDIENTE** (revisar `output/travel-2d-v3-b3/review_bloque3.html` y los 4 vídeos en `output/travel-2d-v3-b3/videos/`).
- **Probado físicamente en mesa/proyector/móviles LAN:** **PENDIENTE** (Bloque 4/4 — pulido final, integración UI/UX y validación presencial).
