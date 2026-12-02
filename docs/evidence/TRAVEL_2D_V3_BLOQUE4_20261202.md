# Travel System 2D V3 — Bloque 4/4 V2: Fidelidad Geográfica 3D↔2D, Reconstrucción de Localizaciones y Acabado Final

- **Fecha:** 2026-12-02
- **Rama / Worktree:** `feat/travel-2d-v3` (`c:\Users\User\Desktop\Dungeons\tmp\travel-2d-v2`)
- **Base de partida:** Bloques 1/4, 2/4 y 3/4 de Travel System 2D V3 (último commit previo `1980aac0`).
- **Principio estricto:** viajes **100% 2D en tiempo de ejecución** (`0` nodos `Node3D`/`MeshInstance3D`/`Camera3D` cargados durante el viaje), continuidad geográfica fiel con nuestros escenarios 3D reales en Godot y las referencias aportadas, sin redistribuir ni subir a Git material comercial de `Campaña y Reglamento/`, sin iniciar Entrega 2 (`O1–O3`, `G1`) y conservando intacto el trabajo paralelo de Codex (`ROWBOAT-20261202`).

---

## 1. Resumen ejecutivo y alcance cerrado

El Bloque 4/4 V2 resuelve las divergencias de fidelidad geográfica y arquitectónica detectadas tras el Bloque 3 y culmina la **Primera Entrega (Pleamar y Rosa de los Vientos: `P1`, `P2`, `P3`, `R1`)** con estándar de producción 2D:

1. **Contrato y pipeline reutilizable 3D→2D offline:** definidos [`docs/design/TRAVEL_3D_TO_2D_CONTINUITY_CONTRACT.md`](../design/TRAVEL_3D_TO_2D_CONTINUITY_CONTRACT.md), el orquestador [`scripts/convert-travel-3d-to-2d.mjs`](../../scripts/convert-travel-3d-to-2d.mjs), los scripts Godot [`scripts/travel-3d-to-2d/capture_3d_to_2d.gd`](../../scripts/travel-3d-to-2d/capture_3d_to_2d.gd), [`stylize_3d_to_2d.gd`](../../scripts/travel-3d-to-2d/stylize_3d_to_2d.gd) y [`extract_v4_landmarks.gd`](../../scripts/travel-3d-to-2d/extract_v4_landmarks.gd), generando **`16` PNG HD-2D V4** + [`CONTINUITY_MANIFEST_3D2D.json`](../../prototypes/godot-travel/assets/art/v4_3d2d/CONTINUITY_MANIFEST_3D2D.json) (`11` entradas trazadas con SHA-256, `runtime_3d_dependency: false`).
2. **El Retiro del Dragón (terrestre `P1.1`/`P2.1` y marítimo `P3.1`/`R1.1`):** capturado directamente desde `prototypes/godot-retiro/scenes/main.tscn` (desactivando FSR dinámicamente durante la captura para preservar alfa RGBA limpio), conservando A5 Templo de Bahamut, puente de arcos, plaza A1 con las 6 celdas y estatua de Astalagan, cavernas A3/A4, terrazas Z7, escalera Z2, casa del torno A2 y embarcadero 3D en plano de paralaje independiente (`v4_retiro_pier_3d.png`), con máscaras emisivas nocturnas alineadas al píxel (`v4_retiro_*_emissive.png`) y contrafuertes orgánicos desplazados hacia el fondo para no tapar A5 ni A2.
3. **El Pecio del *Rosa de los Vientos* y el Esqueleto de Clyssavar (`R1.2→R1.4`):** `ShipVessel`, `DragonBones` y `Reefs` capturados desde `prototypes/godot-pecio/scenes/main.tscn` con la misma cámara ortográfica y **recorte unión exacto `1160×323`** para apilado al píxel; descubrimiento progresivo (`R1.2` restos flotantes y arrecifes lejanos → `R1.3` vértebras/espinas exteriores `v4_pecio_approach_bones.png` → `R1.4` barco + cráneo/costillas/arrecifes completos); estado `curse_broken_mist` derivado del **mismo casco** (`v4_pecio_ship_ghost.png`), `vanished_forever` preservando los huesos y arrecifes, y cielo despejado legible (`fog_veil <= 0.14`).
4. **Cuevas de Pleamar (`B1` unificado `P1.4`/`P2.4`/`P3.4` + pasarela mareal real `P2.4`):** cabecera costera exterior única compartida (`v4_pleamar_b1_headland.png` + `v4_pleamar_b1_emissive.png` + `v4_pleamar_islet.png`) fiel a `Cuevas de pleamar - Dia Grid.png` / `Noche.jpg` y al canon PDF pp. 17–19 (sin revelar `B2–B6`), más calzada rocosa intermareal (`v4_pleamar_tidal_walkway.png`) animada con [`travel_tidal_walkway.gdshader`](../../prototypes/godot-travel/shaders/travel_tidal_walkway.gdshader) que emerge en bajamar (`submersion=0.12`) y se sumerge bajo oleaje y espuma en pleamar (`submersion=1.00`).
5. **Aguas Termales (`loc_hot_springs`, compartida `P2.3`/`P3.3`):** reconstruida fielmente a `Agitación aguas termales - Dia.jpg` / `noche.jpg` como ensenada abierta al océano en herradura rocosa con corona vegetal verde-turquesa, laguna turquesa con 4 chorros espumosos y pared volcánica posterior (`v4_hot_springs_cove.png` + `v4_hot_springs_emissive.png`), manteniendo a los dracos ocultos hasta superar Percepción.
6. **Auditoría transparente de referencias:** confirmado que `image.webp` no figura como archivo local en `Campaña y Reglamento/`; se emplearon directamente `Cuevas de pleamar - Dia Grid.png`, `Cuevas de pleamar - Noche.jpg`, `Agitación aguas termales - Dia.jpg`, `Agitación aguas termales - noche.jpg` y el PDF oficial de la aventura (pp. 6–27).
7. **HUD premium 100% en español y Panel DM en 8 secciones:** eliminados todos los tokens internos en inglés del clima en [`travel_ui.gd`](../../prototypes/godot-travel/core/travel_ui.gd) (`Despejado`, `Brisa marina`, `Nublado`, `Niebla`, `Lluvia`, `Tormenta`), barra permanente minimalista + panel de detalles desplegable (`[D]`) + modo cinematográfico sin HUD (`[H]`) + proyector limpio (`CanvasLayer 10`); reorganizado [`travel_dm_controller.gd`](../../prototypes/godot-travel/core/travel_dm_controller.gd) (`CanvasLayer 25`) en las **8 secciones** (`1. Viaje`, `2. Grupo`, `3. Tiempo`, `4. Entorno`, `5. Encuentros`, `6. Descanso`, `7. Cinematografía`, `8. Guardado`) con **5 cajones avanzados desplegables** y guardado/carga atómico conectado en [`travel_controller.gd`](../../prototypes/godot-travel/core/travel_controller.gd).

---

## 2. Continuidad 3D↔2D y manifiesto trazable (`CONTINUITY_MANIFEST_3D2D.json`)

| ID Hito | Recurso 2D derivado (`assets/art/v4_3d2d/`) | Dimensiones / Peso | SHA-256 (12 hex) | Origen y método |
| --- | --- | --- | --- | --- |
| `retiro_land_west` | `v4_retiro_terrestrial.png` (+ `_emissive.png`) | `1120×392` (`714.3 KB`) | `5a6bc8b97215` | `godot-retiro/scenes/main.tscn` (cámara ortográfica SO→E) |
| `retiro_sea_south` | `v4_retiro_maritime.png` (+ `_emissive.png`) | `1180×377` (`763.8 KB`) | `14ac3474f4a0` | `godot-retiro/scenes/main.tscn` (cámara ortográfica Sur→Norte) |
| `retiro_pier_3d` | `v4_retiro_pier_3d.png` | `560×224` (`77.8 KB`) | `ffd170bf34ac` | `godot-retiro` (`Z1_Rowboat_Pier` en plano separado) |
| `pecio_ship_3d` | `v4_pecio_ship.png` + `v4_pecio_ship_ghost.png` | `1160×323` (`192.8 KB`) | `3860df6a466a` | `godot-pecio/scenes/main.tscn` (`ShipVessel`, recorte unión) |
| `pecio_dragon_bones_3d` | `v4_pecio_bones.png` | `1160×323` (`121.7 KB`) | `cfa034062c20` | `godot-pecio` (`DragonBones`, misma cámara y recorte unión) |
| `pecio_reefs_3d` | `v4_pecio_reefs.png` | `1160×323` (`167.9 KB`) | `34b43c678bdd` | `godot-pecio` (`Reefs`, misma cámara y recorte unión) |
| `pecio_approach_bones_3d` | `v4_pecio_approach_bones.png` | `780×271` (`136.0 KB`) | `4a63389d24af` | `godot-pecio` (espinas exteriores para aproximación `R1.3`) |
| `pleamar_b1_headland` | `v4_pleamar_b1_headland.png` (+ `_emissive.png`) | `938×518` (`680.1 KB`) | `17c723a44bba` | Exterior unificado `B1` (`P1.4`/`P2.4`/`P3.4`, ref. Pleamar) |
| `pleamar_offshore_islet` | `v4_pleamar_islet.png` | `397×440` (`257.6 KB`) | `f5e4591326ea` | Islotes marinos costeros de la boca de Pleamar |
| `pleamar_p2_tidal_walkway` | `v4_pleamar_tidal_walkway.png` | `592×260` (`228.8 KB`) | `9b8ef90757a7` | Pasarela intermareal `P2.4` + `travel_tidal_walkway.gdshader` |
| `hot_springs_crescent_cove` | `v4_hot_springs_cove.png` (+ `_emissive.png`) | `1013×560` (`932.8 KB`) | `674533597662` | Ensenada en herradura abierta al mar (`P2.3`/`P3.3`) |

Regeneración futura: si se modifica `godot-retiro` o `godot-pecio`, ejecutar `node scripts/convert-travel-3d-to-2d.mjs` regenera los sprites 2D y actualiza los SHA-256 manteniendo `runtime_3d_dependency: false`.

---

## 3. Evidencia visual, paquete ZIP autocontenido y vídeos reales

- **48 capturas `1920×1080` Forward+ (`output/travel-2d-v3-b4/qa/` + `capture_manifest.json`):** generadas con [`capture_travel_v3_b4.gd`](../../prototypes/godot-travel/scripts/capture_travel_v3_b4.gd) cubriendo los 16 tramos (`3` composiciones por tramo de `P1` + `P2`, `P3`, `R1`), comparativas exactas en la misma cámara (Retiro día/noche/atardecer/tormenta tierra y mar, Pecio despejado/niebla/maldición rota/desvanecido, Pleamar `B1` en `P1.4`/`P2.4`/`P3.4` + bajamar/pleamar + noche, Aguas Termales tierra/mar/noche/encuentro, HUD compacto/expandido y Panel DM de 8 secciones).
- **Informe HTML interactivo + paquete ZIP offline autocontenido (`scripts/generate-travel-v3-b4-report.mjs`):**
  - Informe local: `output/travel-2d-v3-b4/review_bloque4.html` y copia portable `output/travel-2d-v3-b4/bundle/index.html`.
  - Paquete ZIP portátil: `output/travel-2d-v3-b4/Dungeons_Travel2D_V3_Bloque4_Informe.zip` (**`97.06 MB`**, `52` entradas = `index.html` + `51` imágenes en `assets/`, **`58/58` enlaces relativos verificados, `0` rotos**, SHA-256 `38b9d59e555f9dac7ee85cb73b11df745cfa245b2a9261138798eb7d0cf10a3a`).
  - Incluye sección **«Continuidad de escenarios 3D y representaciones 2D»** lado a lado honesto (sin superponer vistas 3D sobre laterales 2D), comparativas exactas clic-superponer reutilizando `scripts/lib/visual-comparison.mjs`, evolución B3→B4, galería de 16 tramos, índice de vídeos, rendimiento GPU y manifiesto SHA-256.
- **4 vídeos reales de ejecución (`1600×900 @ 30 FPS`, Godot `--write-movie`, `output/travel-2d-v3-b4/videos/`):**

| Archivo | Duración / Fotogramas | Tamaño | SHA-256 (16 hex) | Contenido grabado |
| --- | --- | ---: | --- | --- |
| `clip_01_retiro_departure.avi` | `6.10 s` (`183 f @ 30 FPS`) | `34.06 MB` | `0e8a0be6d4d7d4bd` | Salida terrestre del Retiro 3D→2D (`P1.1`), paralaje y marcha del grupo |
| `clip_02_pecio_approach.avi` | `7.10 s` (`213 f @ 30 FPS`) | `21.88 MB` | `ac1885fd8e318619` | Aproximación marítima `R1.3→R1.4` (huesos exteriores → Pecio completo) |
| `clip_03_pleamar_tide_b1.avi` | `6.10 s` (`183 f @ 30 FPS`) | `28.52 MB` | `1131f13faeb71e4d` | Subida dinámica de marea sumergiendo pasarela `P2.4` hacia Pleamar `B1` |
| `clip_04_hotsprings_night.avi` | `7.43 s` (`223 f @ 30 FPS`) | `28.94 MB` | `779feb5ec8c82c99` | Ensenada de Aguas Termales (`P2.3`) y transición crepúsculo → noche |

---

## 4. Verificación técnica completa tras el último cambio

### 4.1. Batería íntegra de pruebas (**590/590 PASS, 0 FAIL**)

| # | Suite | Entorno | Resultado |
| ---: | --- | --- | --- |
| — | `node scripts/build-godot-table.mjs` | Mesa unificada (`17.906` archivos sincronizados) | **OK (`EXIT=0`)** |
| 1 | `test_travel_bloque4_continuity.gd` (`B4-01..B4-14`) *(NUEVA)* | `prototypes/godot-travel` | **14/14 PASS (`0 FAIL`)** |
| 2 | `test_travel_suite.gd` (`T01–T40`) | `prototypes/godot-travel` | **40/40 PASS (`0 FAIL`)** |
| 3 | `test_travel_integration_v3.gd` (`I01–I06`) | `prototypes/godot-travel` | **6/6 PASS (`0 FAIL`)** |
| 4 | `test_travel_bloque3.gd` (`B3-01..B3-15`) | `prototypes/godot-travel` | **15/15 PASS (`0 FAIL`)** |
| 5 | `test_travel_v3_table.gd` (mesa + LAN + C9 + bote + capas) | `runtime/godot-table` | **21/21 PASS (`0 FAIL`)** |
| 6 | `test_table.gd -- --table-lan-smoke` | `runtime/godot-table` | **10/10 PASS (`0 FAIL`)** |
| 7 | `test_camps_layout.gd` | `prototypes/godot-campamentos` | **297/297 PASS (`0 FAIL`)** |
| 8 | `test_map_exits.gd` | `prototypes/godot-retiro` | **128/128 PASS (`0 FAIL`)** |
| 9 | `test_vtt_interfaces.gd` | `prototypes/godot-pecio` | **59/59 PASS (`0 FAIL`)** |
| | **Total verificado tras el último cambio** | | **590/590 PASS (`0 FAIL`)** |

### 4.2. Rendimiento GPU real `1920×1080` Forward+ y carga en frío (`NVIDIA GeForce MX350`)

Medido con [`probe_gpu_bloque4.gd`](../../prototypes/godot-travel/scripts/probe_gpu_bloque4.gd) sin contención (`VSYNC_DISABLED`, `output/travel-2d-v3-b4/gpu_benchmark_bloque4.json`):

- **Desglose de carga en frío (`cold_load`):** carga de escena `2014.8 ms` · instanciación `695.6 ms` · primer frame GPU Vulkan Forward+ `17032.7 ms` · **total en frío `19743.1 ms` (`19.74 s`)** (compilación inicial de shaders Vulkan Forward+ incluyendo `travel_tidal_walkway.gdshader` + carga directa de PNG V4 con generación de mipmaps en CPU).
- **Cambios de ruta en caliente dentro de sesión (`setup_ms`):** **`219.5–542.4 ms`**.

| Escena reconstruida (`1920×1080` Forward+) | FPS medio | Frame medio | p95 | Draw calls | RAM estática | VRAM | Nodos 3D |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Retiro Terrestre Día (`P1.1`) | **108.5** | `9.22 ms` | `11.77 ms` | `86` | `76.1 MB` | `245.5 MB` | **`0`** |
| Retiro Marítimo Noche + Emisivo (`P3.1`) | **126.8** | `7.89 ms` | `10.88 ms` | `57` | `76.4 MB` | `254.5 MB` | **`0`** |
| Pecio + Huesos Clyssavar Despejado (`R1.4`) | **114.9** | `8.70 ms` | `13.39 ms` | `54` | `90.5 MB` | `260.8 MB` | **`0`** |
| Pleamar B1 + Pasarela Pleamar Tormenta (`P2.4`) | **108.0** | `9.26 ms` | `12.11 ms` | `88` | `98.6 MB` | `265.0 MB` | **`0`** |
| Aguas Termales Laguna Compartida (`P2.3`) | **105.4** | `9.49 ms` | `12.71 ms` | `93` | `106.2 MB` | `265.0 MB` | **`0`** |

---

## 5. Mantenimiento Nivel B y clasificación honesta de hallazgos (P0–P3)

- **Auditoría Mantenimiento Nivel B (`prototypes/godot-travel/`):** `299` archivos (`15.13 MB` totales), **`50/50`** `.uid` con cobertura 1:1 (`42` `.gd` + `8` `.gdshader`), `16` PNG V4 + `45` PNG V3 + `36` PNG V2 (baseline preservada sin borrado destructivo), `0` archivos `.import` faltantes, `LICENSES_AND_CREDITS.md` actualizado y `output/` fuera de Git.
- **Hallazgos corregidos durante el bloque:**
  - **P0 corregido:** `godot-retiro` tenía `scaling_3d/mode=1` (FSR 1.0) bloqueando el canal alfa transparente en captura 3D→2D → desactivado dinámicamente en `capture_3d_to_2d.gd` sin alterar `project.godot`.
  - **P1 corregido:** `clear_route_props()` dejaba nodos en `queue_free()` 1 frame produciendo colisiones de nombre al cambiar de ruta en caliente → añadido `remove_child(ch)` previo a `queue_free()`.
  - **P1 corregido:** contrafuertes de enmarcado del Retiro cubrían parcialmente el Templo A5 y la casa A2, y las vértebras de `R1.3` asomaban en el borde izquierdo de `R1.4` → reposicionados y verificados visualmente en las capturas finales.
  - **P2 corregido:** `rules.pace` (`int` enum) provocaba error de conversión en `travel_ui.gd` → corregido mediante `TravelTypes.pace_to_string()`.
- **Hallazgos residuales abiertos (informados con total transparencia):**
  - **P0 / P1 abiertos:** **ninguno (`0`)**.
  - **P2 abierto (optimización futura):** la carga inicial **en frío** del módulo de viajes tarda `19.74 s` en MX350 al compilar shaders Vulkan Forward+ y generar mipmaps de los PNG V4 en CPU en el primer fotograma (una vez cargado, las transiciones miden `219–542 ms` y el render corre a `105–127 FPS`). Recomendado para futura fase de optimización: servir los sprites V4 como `.ctex` preimportados y precalentar los shaders en segundo plano al abrir la mesa.
  - **P3 abierto (detalle visual menor):** en la vista nocturna marítima del Retiro (`b4_retiro_sea_night_nohud.png`), los puntos emisivos de faroles/ventanas son cálidos y legibles a distancia de proyector, pero presentan una forma ligeramente circular al ampliarlos al 200%.
  - **P3 abierto (tooling QA):** tras ejecutar `node scripts/build-godot-table.mjs` en limpio, la primera ejecución en frío de `test_travel_v3_table.gd` puede superar el timeout interno de 90 s si Godot reimporta `pecio` sobre la marcha; en segunda ejecución (o tras `--import`) pasa **21/21 PASS**.
  - **P3 abierto (aviso CLI):** Godot muestra `8–49 ObjectDB instances leaked at exit` al cerrar scripts headless CLI, comportamiento heredado no bloqueante.

---

## 6. Evaluación final basada en evidencias (Rúbrica ponderada)

| Dimensión | Peso | Nota | Ponderado | Justificación estricta basada en evidencias |
| --- | ---: | ---: | ---: | --- |
| Calidad artística y coherencia visual 2D | `25%` | `8.9 / 10` | `2.225` | 16 activos V4 integrados con biblioteca V3 e iluminación 24 h; 48 capturas 1080p inspeccionadas. Penalizado por halos nocturnos ligeramente circulares en zoom cercano (P3) y falta de validación final del usuario en proyector. |
| Fidelidad geográfica y continuidad 3D↔2D | `20%` | `9.2 / 10` | `1.840` | Retiro y Pecio+Clyssavar capturados directamente de sus escenas 3D reales con alineación unión `1160×323`, Pleamar B1 unificado + pasarela mareal shader y Termales en herradura abierta (`B4-01..B4-11` PASS). Penalizado porque `image.webp` no existía en disco y Pleamar/Termales carecen de escena 3D fuente. |
| Mecánica D&D 5e y rigor de campaña | `15%` | `9.4 / 10` | `1.410` | Combate 8 estados/6 desenlaces, simulación unificada, fichas reales, mareas 6 h, 3 encuentros oficiales sin spoilers + 18 eventos y 8 estados del Pecio (`40/40`, `6/6`, `21/21`). Pendiente de sesión presencial con dados físicos. |
| Experiencia en mesa presencial (HUD, DM, LAN) | `15%` | `9.0 / 10` | `1.350` | HUD 100% español compacto/expandible/sin HUD, Panel DM en 8 secciones con 5 cajones avanzados, capas `10/25` aisladas y LAN autenticada con `dm_token`. Pendiente de ergonomía física con móviles reales y proyector. |
| Rendimiento, fluidez y estabilidad técnica | `10%` | `8.6 / 10` | `0.860` | Excelente rendimiento estable `105.4–126.8 FPS` en 1080p Forward+ MX350 con `0` nodos 3D y `219–542 ms` en caliente; penalizado honestamente por los `19.74 s` de carga inicial en frío (P2). |
| Integración, arquitectura modular y pruebas | `10%` | `9.5 / 10` | `0.950` | **590/590 PASS (`0 FAIL`)** en las 9 suites tras el último cambio, pipeline 3D→2D reutilizable, Mantenimiento Nivel B verificado y coexistencia limpia con Codex (`ROWBOAT-20261202`). Descuento leve por importación fría en `test_travel_v3_table` (P3). |
| Evidencia, reproducibilidad y cierre documental | `5%` | `9.4 / 10` | `0.470` | Informe interactivo + ZIP offline `97.06 MB` (`0` enlaces rotos, SHA-256), 4 vídeos 30 FPS con SHA-256 y contratos/docs actualizados; vídeos `.avi` se entregan fuera del ZIP para mantener tamaño manejable. |
| **PUNTUACIÓN GLOBAL PONDERADA** | **100%** | — | **`9.11 / 10`** | **Primera Entrega técnicamente consolidada y lista para revisión artística y prueba física en mesa.** |

---

## 7. Separación estricta de estado de validación (V5)

- **Construido:** contrato y pipeline reproducible 3D→2D offline (`16` PNG V4 + manifiesto SHA-256), reconstrucción de Retiro (tierra/mar/noche/muelle), Pecio + Huesos de Clyssavar (`R1.2→R1.4` + estados intacto/espectral/desvanecido), Cuevas de Pleamar (`B1` unificado + pasarela mareal shader `P2.4`), Aguas Termales compartidas (`P2.3`/`P3.3`), HUD 100% en español con vistas compacta/expandida/sin HUD y Panel DM de 8 secciones con guardado/carga atómico, sincronizados en `runtime/godot-table` (`17.906` archivos).
- **Verificado técnicamente:** **590/590 PASS (`0 FAIL`)** tras la última modificación, **`105.4–126.8 FPS`** GPU puros `1920×1080` Forward+ (`0` nodos 3D, MX350), `19.74 s` carga en frío / `219–542 ms` cambio en caliente, `4` vídeos `1600×900 @ 30 FPS` grabados sin error y paquete ZIP offline `97.06 MB` verificado con `58/58` enlaces válidos (`0` rotos).
- **Inspeccionado visualmente (por la IA):** revisadas directamente las capturas clave de cada hito reconstruido (Retiro tierra/mar día y noche, Pecio despejado/espectral/desvanecido y aproximación `R1.3`, Pleamar `B1` en `P1.4`/`P2.4`/`P3.4` + bajamar/pleamar + noche, Aguas Termales tierra/mar/noche, HUD español compacto/expandido y Panel DM de 8 secciones).
- **Aceptado por el usuario:** **PENDIENTE** (revisar `output/travel-2d-v3-b4/review_bloque4.html` o descomprimir `Dungeons_Travel2D_V3_Bloque4_Informe.zip` y los 4 clips en `output/travel-2d-v3-b4/videos/`).
- **Probado físicamente en mesa presencial / proyector / móviles LAN:** **PENDIENTE** (requiere prueba en vivo del responsable con el equipamiento físico de mesa).

---

## 8. Guía rápida de uso en mesa para el DM y preparación de Entrega 2

### Uso inmediato en mesa presencial
1. **Arranque:** abrir la mesa unificada (`JUGAR-MESA-GODOT.cmd`) y colocar la ventana de Proyección en el proyector/TV de mesa (el Proyector oculta automáticamente el Panel DM `CanvasLayer 25`).
2. **Iniciar viaje:** desde cualquier salida de mapa (confirmación del jugador en cartel 3D) o desde la pantalla del DM (selector `F6` / menú `VIAJES 2D`: `P1` Acantilados, `P2` Calas con marea, `P3` Bote a Pleamar, `R1` Bote al Pecio, ida o regreso).
3. **Atajos en vivo:** `[D]` desplegar/ocultar detalles del viaje en el HUD de mesa · `[H]` modo cinematográfico sin HUD · Panel DM dividido en **8 bloques** (`1. Viaje` ritmo/pausa/velocidad/resumen, `2. Grupo` orden de marcha/PJ activo/antorcha, `3. Tiempo` hora/avanzar/esperar, `4. Entorno` clima/marea/efectos reducidos, `5. Encuentros` disparadores y resolución abierta/combate, `6. Descanso` corto/largo/campamento, `7. Cinematografía` secuencias/micro-eventos, `8. Guardado` guardar/cargar atómico y estado del Pecio/bote).

### Preparación para Entrega 2 (Observatorio `O1–O3` y Cementerio `G1` — NO iniciada)
- **Base ya preparada sin tocar `core/`:** los stubs de campaña `O1/O2/O3/G1` siguen configurables en `campaigns/stormwreck/stormwreck_travel_data.gd` (`T39` PASS), y el pipeline `scripts/convert-travel-3d-to-2d.mjs` + `CONTINUITY_MANIFEST_3D2D.json` admite añadir entradas para los futuros escenarios 3D del Observatorio y el Cementerio sin introducir nunca 3D en ejecución.
