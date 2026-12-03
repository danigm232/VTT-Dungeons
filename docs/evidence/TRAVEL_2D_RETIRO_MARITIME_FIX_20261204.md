# Evidencia — Corrección focalizada: Retiro del Dragón (Vista Marítima `P3.1 / R1.1`)

- **Fecha:** 2026-12-04
- **Rama / Worktree:** `feat/travel-2d-v3-1` (`tmp/travel-2d-v3-1`, aislado respecto a worktrees paralelos)
- **Alcance estricto:** únicamente **Retiro del Dragón — Vista Marítima (`P3.1 / R1.1`)** en `prototypes/godot-travel/`, manteniendo el runtime **100 % 2D (`0` nodos `Node3D`)** y sin modificar ninguna otra localización ni ruta (`P1`, `P2`, `Pecio`, `Pleamar`, `Aguas Termales`, Entrega 2).
- **Referencias obligatorias:**
  - **Imagen A (Antes 2D):** `tmp/travel-2d-v2/output/travel-2d-v3-b4/qa/b4_retiro_sea_day_nohud.png` (`1920×1080`, SHA-256 `a435980cad92...`)
  - **Imagen B (Escenario 3D real Sur → Norte):** `tmp/travel-2d-v2/output/travel-2d-v3-b4/refs-3d/retiro_3d_ref_maritime.png` (`1600×900`, SHA-256 `e834296e8dd7...`)
  - **Noche Antes 2D:** `tmp/travel-2d-v2/output/travel-2d-v3-b4/qa/b4_retiro_sea_night_nohud.png` (`1920×1080`, SHA-256 `ba0a9c9d5d79...`)
- **Informe HTML interactivo (antes/después clic-superponer + 3D↔2D lado a lado + progresión FASE 1→7 + registro SHA-256):**
  - `output/retiro-maritime-fix/report/index.html` (`12` imágenes verificadas, `32` enlaces relativos, `0` rotos)

---

## 1. Diagnóstico de causa raíz (FASE 0)

| ID | Prioridad | Problema observado en Imagen A | Causa raíz verificada en código |
| --- | --- | --- | --- |
| `P0.1` | P0 | Silueta, acantilado y terrazas del Retiro no coincidían suficientemente con el 3D real | `scripts/travel-3d-to-2d/capture_3d_to_2d.gd` usaba cámara `ORTHO` con `far=212` ocultando la ladera norte (`z < 10.0`), aplanando perspectivas y recortando la colina boscosa (`SAL3__`). |
| `P0.2` | P0 | Grandes marcos laterales inventados con pinos inclinados encajonando la escena | `prototypes/godot-travel/core/travel_environment.gd` añadía `2× v3_cliff_buttress` + `2× pinos` laterales + `3× v3_flora_boulders` para tapar bordes del recorte ortográfico, y `P3.2` colocaba su primer acantilado pegado a `A2`. |
| `P0.3` | P0 | Portal ocre en `Γ` inexistente arriba-centro y rampa gris a la derecha | El recorte `z < 10.0` dejó flotando `RusticStair_ObsCrown` sin ladera trasera (portal `Γ`) y cortó la roca tras `A2` generando la rampa gris. |
| `P0.4` | P0 | Embarcadero desplazado respecto al acantilado, falta de contacto costa-agua y barca alta | El muelle `v4_retiro_pier_3d.png` procedía de otra cámara ortográfica en paralaje `0.72x` (se desplazaba respecto al acantilado `0.50x`), sin espuma costera y con `BOAT_BASE_Y = 650.0`. |
| `P1.1–P1.5` | P1 | Pinos planos verde menta, terrazas poco legibles, franjas cian verticales en el mar, falta de 4 planos y cirro estilizado sobre el templo | `travel_ocean_2d.gdshader` usaba `z_depth = 1.0 / (y * 2.8 + 0.14)` comprimiendo `dz/dy → 0` en primer plano y estirando el ruido en columnas verticales; estilizado sin variación orgánica de pinar y nube cirro sobre `A5`. |

---

## 2. Resumen de cambios implementados (FASE 1 → FASE 7)

1. **FASE 1 — Fidelidad estructural y eliminación de elementos inventados (`capture_3d_to_2d.gd`, `stylize_3d_to_2d.gd`, `travel_environment.gd`):**
   - Añadido modo focalizado `--target=retiro_maritime` con cámara real Sur → Norte **`PROJECTION_PERSPECTIVE` (`fov=33.5`, `far=700`, `1920×1080`, `pos=(80, 21.6, 266)`, `look=(80, 14.2, 74)`)**, conservando la ladera boscosa real (`SAL3__`) y ocultando únicamente elementos fuera de isla (`SAL4__` meseta oeste lejana, `Surface_IslandPleamarHigh/Low`, `BackdropHill_NW`, `CoastalSunbeams`, `Exit_Pleamar`, pájaros y árboles de la meseta oeste).
   - Eliminados los 4 marcos laterales falsos (`v3_cliff_buttress` ×2, `v3_pine_sweeping`, `v3_pine_windbent`), las `3` rocas clonadas (`v3_flora_boulders`) y el pico lejano trasero (`v3_far_island_peak`).
2. **FASE 2 — Embarcadero `Z1` e integración costa-mar (`capture_3d_to_2d.gd`, `stylize_3d_to_2d.gd`, `travel_shore_foam.gdshader`, `travel_environment.gd`):**
   - Captura aislada de `retiro_pier_3d_raw.png` desde la **misma cámara perspectiva** y generación con rectángulo unión idéntico (`1560×483`) para `v4_retiro_maritime.png`, `v4_retiro_pier_3d.png`, `v4_retiro_maritime_emissive.png` y `v4_retiro_maritime_shore_foam.png`.
   - Colocación en contenedores distintos de plano `1.0x` (`trail_backdrop_container` vs `props_container`): mantiene `B4-04 PASS` con desfase `0.0 px` entre acantilado y muelle.
   - Nuevo shader [`travel_shore_foam.gdshader`](../../prototypes/godot-travel/shaders/travel_shore_foam.gdshader) + textura generada desde el contorno real (`v4_retiro_maritime_shore_foam.png`) con cala suroeste turquesa, sombra/reflejo roto en base de acantilado y espuma blanca animada rodeando acantilado, `WinchSeaRocks` y pilotes `Z1`.
   - Desplazado el primer acantilado de `P3.2` a `start_off = 1040.0` para que `A2` descienda a mar abierto real a la derecha.
3. **FASE 3 y FASE 4 — Barca y rediseño completo del océano (`travel_ocean_2d.gdshader`, `travel_vehicle.gd`, `travel_environment.gd`):**
   - Sustituida la fórmula `1/(y*2.8+0.14)` de [`travel_ocean_2d.gdshader`](../../prototypes/godot-travel/shaders/travel_ocean_2d.gdshader) por perspectiva óptica logarítmica (`row_y = log(1 + y * 28) * 5.8`), oleaje anisotrópico horizontal, manchas de profundidad y reflejos rotos (cero franjas verticales).
   - Ajustada la barca en [`travel_vehicle.gd`](../../prototypes/godot-travel/core/travel_vehicle.gd) a `BOAT_BASE_Y = 688.0`, `VESSEL_SCALE = 0.86` (sin alterar el diseño de `v3_rowboat_hull.png`), añadiendo sombra de contacto bajo la quilla (`KeelWaterContact`) y collar sutil de espuma.
   - Añadidos `2` escollos bajos oscuros en las esquinas inferiores extremas (`HarborForegroundShoalEast`/`West`, `foreground_container`) para reforzar profundidad marina en 4 planos sin encajonar los laterales.
4. **FASE 5 y FASE 6 — Claridad arquitectónica, bosque orgánico y cielo integrado (`stylize_3d_to_2d.gd`, `travel_environment.gd`):**
   - Variación orgánica de escala/tono en pinos (`_filter_west_plateau_multimeshes` + `_stylize_retiro_maritime_hd2d`) eliminando verdes menta lavados; realce controlado de arenisca en `A5`, `A1/A3/A4`, `A2` y escalinatas `Z2`.
   - Ocultado el cirro estilizado (`v3_cloud_cirrus_wisp.png`) sobre el templo en `P3.1`/`R1.1` y suavizado atmosférico de nubes hacia el horizonte costero.
5. **FASE 7 — Auditoría de 16 puntos y 4 correcciones extra:**
   - **Hallazgo 1 (P1 — Borde izquierdo visible en vuelta nocturna):** ampliado encuadre a `pos=(80, 21.6, 266)` + desvanecimiento suave de 24 px en margen izquierdo + `retiro_x = 312.0, scale = 1.00`.
   - **Hallazgo 2 (P1 — Emisivos nocturnos grandes y verdosos bajo tinte azul):** reducidas esferas emisivas (`0.54..0.96`), añadido bloom radial cálido en 2 pasadas (`_extract_emissive_mask_soft`) y modulación compensada `Color(3.15, 1.32, 0.28, 1.0)`.
   - **Hallazgo 3 (P2 — Foco del muelle sobreiluminando la playa SW de noche):** acotado `PointLight2D` del embarcadero (`texture_scale = 0.92`, `energy = 0.42`) y hoguera (`2.4 / 0.56`).
   - **Hallazgo 4 (P2 — Contacto del escollo inferior derecho con el agua):** añadido reflejo/sombra de contacto bajo `HarborForegroundShoalEast`.

---

## 3. Validación técnica y rendimiento tras el último cambio

| Prueba / Benchmark | Resultado | Detalle |
| --- | --- | --- |
| `test_travel_bloque4_continuity.gd` | **14 / 14 PASS** | `B4-01` manifiesto SHA-256 válido (`11` entradas), `B4-02` `0` nodos 3D, `B4-04` Retiro + muelle en capas separadas + emisivo, `B4-11` cero espejado. |
| `test_travel_v3_1.gd` | **12 / 12 PASS** | `V31-04` `0` rígidos con shader de viento (`158` auditados), `V31-06` deriva rígida `0.0000 px`, `V31-11` bote compartido `P3/R1`. |
| `test_travel_suite.gd` (`T01–T40`) | **40 / 40 PASS** | Reglas 5e, rutas, mareas, bote singleton, guardado atómico y UI intactos. |
| `test_travel_integration_v3.gd` (`I01–I06`) | **6 / 6 PASS** | Las 8 travesías completas (`P1`/`P2`/`P3`/`R1` ida y vuelta) sin regresiones. |
| `test_travel_bloque3.gd` (`B3-01..B3-15`) | **15 / 15 PASS** | Iluminación 24 h, luces `PointLight2D`, clima, audio y bote nocturno. |
| **Total suites Godot Travel** | **87 / 87 PASS (`0 FAIL`)** | Ejecutadas tras el último cambio de FASE 7. |
| **GPU Forward+ `1920×1080` (`NVIDIA GeForce MX350`)** | **`183.4 FPS` en `P3.1` Noche + Emisivo** | `5.45 ms` media, `6.05 ms` p95, `52` draw calls, `80.0 MB` RAM, `265.8 MB` VRAM, **`0` `Node3D`** (`162.0–305.8 FPS` en los 6 escenarios; carga fría `6.37 s`). |

---

## 4. Separación explícita de estado (V5)

- **Construido:** Sí — pipeline focalizado `3D→2D` en perspectiva, 4 PNG actualizados/generados + `CONTINUITY_MANIFEST_3D2D.json`, nuevo shader `travel_shore_foam.gdshader`, océano logarítmico `travel_ocean_2d.gdshader`, ajustes en `travel_environment.gd` y `travel_vehicle.gd`, e informe HTML interactivo.
- **Verificado técnicamente:** Sí — `87/87 PASS` en las 5 suites de `prototypes/godot-travel` + benchmark GPU real Forward+ `1920×1080` (`183.4 FPS` en `P3.1`, `0` nodos 3D) + `32/32` enlaces del informe HTML sin roturas.
- **Inspeccionado visualmente:** Sí — inspección directa de todas las fases `FASE 1` → `FASE 7` (día y noche) y comparación frente a Imagen A (`a435980cad`) e Imagen B (`e834296e8d`).
- **Aceptado por el usuario:** **Pendiente** de revisión y aprobación del usuario.
- **Probado físicamente (mesa / proyector):** **Pendiente** de prueba presencial en proyector.
