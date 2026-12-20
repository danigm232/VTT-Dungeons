# EXP01-R3 — Auditoría Visual cada 500 m y Acabado HD-2D AAA (Ruta Marítima R1)

- **Fecha:** 2026-12-20
- **Alcance:** Ruta marítima `R1` (*Retiro del Dragón ↔ Pecio del Rosa de los Vientos en bote*, `4.0 km`, `1440 px/km`, 10 estaciones exactas de `-0.25 km` a `4.00 km` cada 500 m, día/niebla/noche y 3 aproximaciones a 90°).
- **Motor y restricción:** Godot `4.7.2-stable Forward+`, **0 `Node3D`** en runtime de `godot-travel`, preservando Corrección 01, 02, 02b y Corrección 03 Pass 1–4.

## 1. Hallazgos auditados por tramo cada 500 m y resolución (`P0–P3`)

| Prioridad | Estación / Alcance | Hallazgo (Micro / Macro) | Resolución implementada | Archivo propietario |
| --- | --- | --- | --- | --- |
| **P0** | Macro (`km 0.74 → 0.76`) | Salto brusco en 1 fotograma de cielo, nubes, agua y niebla al cruzar `R1.1 → R1.2` (`BIOME_GRADIENTS` + `harbor_sky_soften` discreto). | `_sample_continuous_biome_atmosphere()` interpolando gradiente, `seg_mist`, `open_sea_exposure`, `cool_maritime_mix` y suavizado continuo de nubes/cirros por distancia `km`. | `prototypes/godot-travel/core/travel_environment.gd`, `shaders/travel_cloud_soft.gdshader`, `shaders/travel_ocean_2d.gdshader` |
| **P0** | Macro + Micro (`km 2.00–4.00`) | Reflejos doble-invertidos y flotantes («manchas submarinas» 35–130 px por debajo de la línea de agua) en Campamento Playa, islotes `R1.3` y Pecio, y pérdida de coherencia nocturna. | `spawn_anchored_water_reflection()` con `scale.y > 0`, `offset = (0, H/2)` y `waterline_uv = wl_px / H` exacto por textura (`340`, `428`, `432`, `356`, `384`, `378`) + `v_modulate`, `darkness` y ruptura orgánica por ondas (`rip_mask`) en `travel_water_reflection.gdshader`. | `prototypes/godot-travel/shaders/travel_water_reflection.gdshader`, `core/travel_environment.gd` |
| **P0** | Micro (`km 2.00`) | Hueco artificial en «U» en la cordillera trasera detrás de Campamento Playa + domos de roca carbón lisos sin facetas volcánicas. | Elevación continua de `CoastalBackRidgeMesh` (`+66 px` sobre la cala) y `CoastalBackRidgePines` continuos; shader `travel_camp_cove_integration.gdshader` esculpiendo estratos de basalto y musgo oliva en los domos superiores manteniendo `alpha = 1.0`. | `prototypes/godot-travel/core/travel_coastal_strip.gd`, `shaders/travel_camp_cove_integration.gdshader` |
| **P0** | Micro (`km 3.35`) | `PecioApproachDragonBones` parecía un hueso amarillento flotante sin base ni espuma. | Arraigo sobre arrecife de basalto armonizado (`PecioApproachReefBase`, `v3_cliff_stepped.png`) + `travel_pecio_hd2d.gdshader` (marfil calcificado unificado) + espuma y reflejos anclados. | `prototypes/godot-travel/core/travel_environment.gd`, `shaders/travel_pecio_hd2d.gdshader` |
| **P0** | Micro (`km 3.50–4.00`) | Arrecifes del Pecio empastados en negro puro (`luma < 0.10`) y espuma de flotación oculta en `z = 1` tras el casco y las costillas. | `travel_pecio_hd2d.gdshader` (`layer_role` 0=arrecifes volcánicos húmedos, 1=casco de roble salitroso, 2=cráneo y costillas en marfil calcificado) + `PecioFrontWaterlineFoam` en `z = 8` bloqueado al píxel + `PecioReefMistLow` en `z = 6`. | `prototypes/godot-travel/shaders/travel_pecio_hd2d.gdshader`, `core/travel_environment.gd` |
| **P1** | Macro (`km 2.50–2.74`) | Cuña gris plana sobresaliendo `+120 px` del cabo norte (`CoastalBackRidgeMesh`). | Cierre de `CoastalBackRidgeMesh` en `_cape_end_x - 140.0` (taper natural antes de la punta del cabo). | `prototypes/godot-travel/core/travel_coastal_strip.gd` |
| **P1** | Micro (`km 1.00–3.25`) | Rocas cartoon oscuras (`v3_flora_boulders.png`) y desajuste de color cálido/verde tropical en rocas costeras e islotes `R1.3`. | Retirada de `v3_flora_boulders.png` costeros; creación de `travel_coastal_rock_prop.gdshader` (basalto azul-pizarra + matorral oliva + salpicadura húmeda + espuma animada) aplicado a acantilados, arco, hombros de Playa e islotes `R1.3` diversificados; reflejos anclados y arroyo de escorrentía en `km ~0.98`. | `prototypes/godot-travel/shaders/travel_coastal_rock_prop.gdshader`, `core/travel_coastal_strip.gd`, `shaders/travel_coastal_strip_2d.gdshader`, `core/travel_environment.gd` |
| **P1** | Macro (`km 0.00–2.00`) | `StormwreckRemoteNEIslet` superpuesto sobre la silueta de Retiro D1 y `StormwreckIsletChain_01` asomando detrás de Campamento Playa; nubes de mediodía con tinte melocotón. | Reposicionamiento de `StormwreckRemoteNEIslet` a `(1280, 4)` (`0.24×0.18`), `StormwreckIsletChain_01` a `(2060, 462)` (`0.24×0.19`), rango ampliado de nubes (`-1350..+2550`) y `cool_maritime_mix` en `travel_cloud_soft.gdshader`. | `prototypes/godot-travel/core/travel_environment.gd`, `shaders/travel_cloud_soft.gdshader` |
| **P1** | Micro (`km 1.55–3.55`) | Canal marítimo intermedio hacia el pecio sin rastros de naufragio coherentes en HD-2D. | 6 maderas/vergas de roble desgastadas generadas proceduralmente en estilo HD-2D (`_get_hd2d_floating_timber_tex`) con balanceo y anillo de espuma (evitando sprites V1 heredados). | `prototypes/godot-travel/core/travel_environment.gd` |
| **P2** | Micro (HUD aproximaciones) | Botón de interacción truncaba `"Campamento Play..."` a mitad de palabra (`left(24)`). | Etiquetas limpias (`"Desvío a Campamento Playa"`) y truncado seguro por palabra hasta 48 caracteres. | `prototypes/godot-travel/core/travel_controller.gd`, `core/travel_ui.gd` |
| **P2** | Técnico (`stderr`) | Aviso `Condition "p_name.is_empty()"` al restaurar `orig_name` de islas lejanas. | Asignación explícita `FarSkylineIsland_%d` antes de guardar metadatos. | `prototypes/godot-travel/core/travel_environment.gd` |

## 2. Validación ejecutada

- **Herramienta reproducible de auditoría cada 500 m:** `scripts/capture-exp01-r3/audit_r1_every_500m.gd` (10 estaciones día, 5 niebla, 5 noche, chequeo `km 0.74 vs 0.76`, mosaico macro `2×5`, mosaico micro 1:1 `3×3`, tira HUD y 3 aproximaciones a 90°).
- **Suites automatizadas (9/9 PASS, 0 FAIL, 0 errores stderr):**
  - `test_travel_core.gd` (`9/9`)
  - `test_travel_suite.gd` (`40/40`)
  - `test_travel_integration_v3.gd` (`6/6`)
  - `test_travel_v3_1.gd` (`12/12`)
  - `test_travel_bloque3.gd` (`15/15`)
  - `test_travel_bloque4_continuity.gd` (`14/14`)
  - `test_travel_boat_lantern.gd` (`21/21`)
  - `test_travel_boat_visuals.gd` (`486/486`)
  - `test_exp01_r3_navigation_25d.gd` (`53/53`, incluyendo nuevas regresiones `R3-11a..d`)
  - **Total:** `656/656 PASS`, `0 FAIL`.
- **Benchmark aislado en hardware real (`NVIDIA GeForce MX350`, `1280×720`, D3D12 Forward+, 180 fotogramas recorriendo `0.0 → 4.0 km`):**
  - `travel_2d_r1_normal`: **57.8 FPS** (`17.3 ms` media, `22.0 ms` p95).
  - `travel_2d_r1_projector_clean`: **60.1 FPS** (`16.6 ms` media, `17.6 ms` p95).

## 3. Separación de estado (Política V5)

- **Construido:** Todos los shaders HD-2D, reflejos anclados, geometría costera continua, maderas flotantes, HUD limpio y herramienta de auditoría cada 500 m.
- **Verificado técnicamente:** 9/9 suites (`656/656 PASS`), benchmark MX350 (`57.8 / 60.1 FPS`), cero `Node3D`, despliegue en `runtime/godot-table` y arranque real Vulkan Forward+.
- **Revisado visualmente:** Todas las capturas macro/micro cada 500 m, panorámica completa, día/niebla/noche, `km 0.74 vs 0.76` y las 3 aproximaciones a 90° revisadas y comparadas antes/después en el informe HTML interactivo.
- **Pendiente de aceptación del usuario:** Revisión final en juego jugable por el usuario.
- **Pendiente de prueba física en mesa:** Prueba presencial en mesa/proyector real con los jugadores.
