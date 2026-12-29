# Del Retiro a Pleamar · 27/12/2026

[Ficha](../governance/tasks/20261226-codex-review.md) · [Procedencia](../../LICENSES_AND_CREDITS.md)

## Alcance y estado

Se corrigieron 20 notas del Retiro, 12 de viaje y una de Acrobacias. Los seis P1 afectaban al paso o la colisión del personaje. Los otros 27 eran P2. Las 33 están **Para validar**. Se respetaron las cinco que ya esperaban validación, las siete aprobadas y el borrador. Ninguna aprobación automática.

Se contrastaron originales, anotaciones, candidatos de las marcas y estado de carga. Para la marcha se comprobó también el clip con FFmpeg. Las proyecciones sobre el plano de referencia de la cámara no bastaban para identificar roca, vegetación o altura del suelo. Se reprodujeron los encuadres con los actores guardados y se comprobaron físicamente los cruces. En Acrobacias la figura en preparación era Trinity, independientemente de la selección del mapa.

El informe privado en `tmp/rev26-check/index.html` alterna 33 pares renderizados desde las mismas cámaras. El antes corresponde a las fuentes locales previas al cambio. Las dos vistas adicionales del poste y las termas tienen otro encuadre y se muestran por separado. El manifiesto local registra los SHA-256 de originales, anotaciones y renders. No se incluyen adjuntos ni contenido privado en Git. La posición histórica dentro de la jardinera se conserva para comparar, y la prueba de colisión se hace entrando desde fuera. El alcance se recreó con 1,5 y 4,5 m.

## Cambios por sistema

Rutas desde `prototypes/`. Criterios de la [auditoría visual](../audits/VISUAL_GAP_AUDIT_20261101.md). Referencias de lectura y profundidad de *Triangle Strategy* y *Octopath Traveler II*, y de alcance táctico de *Baldur’s Gate 3*. El 27/12/2026 el usuario aceptó el conjunto como base para modificaciones posteriores. La decisión en conversación se registra separada del estado individual de las fichas.

| Objeto y propietario | Situación anterior y cambio comprobado | Criterio |
| --- | --- | --- |
| `Safe_Ramp_Obs_Spur`, `Safe_Ramp_Obs_Ledge`, torno y cumbre en `godot-retiro/scripts/retreat_{layout_builder,winch_and_stairs,upper_architecture}.gd` | Encuentros bloqueados o sin continuidad. Nuevos apoyos entre x 146,60 y 161,45 en z 33,80, remates de rampas y huecos en los pasamanos. Límite físico de la jardinera. | VA-07, VA-14 |
| `pleamar-high`, laderas y vegetación en `retreat_layout_builder.gd` | La salida pasa de (4,30, 20,95, 40,65) a (−4,60, 18,52, 32,12) siguiendo el trazado. Poste visible, talud bajo la prolongación y retirada de salientes y piedras suspendidas. | VA-07, VA-09, VA-13 |
| `NW_BrastosCliffGraveyard`, `BrastosGrave` en `retreat_temple_and_cliffs.gd` | Lápida de madera biselada con nombre. Hierba fuera de la escalera, juntas y pretil cerrados. Mariposas durante 10 s de cada 28. | VA-05, VA-07, VA-08, VA-16 |
| `mat_chair_black` y moldura en `godot-shared/retreat_a1/retreat_a1_canonical_builder.gd` | Con textura, multiplicadores de #24282c a #484e57 y de #343a40 a #69717b. Se distingue el relieve de la piedra negra. Sin textura se conservan los tonos originales. | VA-05, VA-06 |
| `RiverCarp0` y cauce en `retreat_layout_builder.gd`, `retreat_cove_hydrology.gd` y `water/river_waterfall_kit.gd` | Apoyo de la ribera y unión gradual entre río y cascada. Dos carpas ascienden cada 38 s. | VA-07, VA-15, VA-16 |
| `TacticalGridOverlay` y `player/walkable_grid.gdshader` compartido, Retiro, Pecio y Campamentos | Arena occidental incorporada mediante colisiones del mundo. Rangos delimitados por lados de casilla. Se mantienen los límites de desnivel y la variante del casco del Pecio. | VA-12, VA-14 |
| P1 en `godot-travel/core/travel_{party,controller,environment}.gd` y `shaders/travel_foliage_sway.gdshader` | Fase de marcha según distancia y carrera individual a 1,75×. Se conservan las filas originales de animación. Brisa con frecuencia estable y claro sin tiendas al pasar. | VA-09, VA-10, VA-16 |
| `PleamarCoastalStrip` y `HotSpringsSharedCove` en `travel_environment.gd`, `travel_coastal_strip.gd`, `travel_thermal_cove.gd` y sus shaders | Se sustituyen islas sueltas en P3 por dos perfiles continuos, reflejos, fracturas de basalto y pinos tras la cresta. Se suaviza el color por distancia. Ensenada de dos mallas, cuatro chorros y vapor. La vista terrestre de P2 queda fuera de este cambio. | VA-02, VA-09, VA-13, VA-15 |
| `wildlife_gull_sheet.png` y `campaigns/stormwreck/pleamar/littoral.gdshader` | Planeo y giros con la hoja existente. Se conserva la ilustración del acantilado y se animan agua y rompientes por separado. | VA-15, VA-16 |
| `ACROBATICS_POST` y `_draw_styled_rope` en `godot-retiro/loading/loading_stage.gd` | Postes renderizados con herrajes y cáñamo, trenza adaptada a la flecha de la cuerda, sombras sobre repisas y partículas que respetan la opción de movimiento reducido. | VA-07, VA-11, VA-16 |

## Integración y regresiones

La mesa unificada podía sobrescribir el desembarco al volver a un mapa por otro acceso. La prueba directa dio 128 aciertos y dos fallos con las entradas de mar y collado. Los tres puntos por separado daban un error de posición de como máximo 0,10 m tras 60 pasos de física. `map_transition_manager.gd` ahora marca los actores que han recibido una posición de llegada y `godot-table/table.gd` consume esa marca antes de restaurar posiciones anteriores. Se mantiene la restauración de los demás datos. El ensayo 3D separa explícitamente el viaje interactivo intermedio, que se prueba con sus controles propios. La partida normal mantiene ese viaje.

`scripts/build-godot-table.mjs` prepara también los scripts locales de Cuevas, los dos recursos propios y los shaders en la actualización parcial. Sin cambios en los constructores ni la escena de Cuevas. Montaje en copia aislada con `--table-test --table-local-only`, datos de prueba y salida independiente. Sin desplegar en la mesa viva.

| Prueba de Godot 4.7.2 | Comprobaciones correctas |
| --- | ---: |
| `test_retreat_layout.gd` | 152 |
| `test_retreat_crossings.gd`, ambos sentidos, jardinera y fauna | 37 |
| `test_retreat_walkable.gd` | 22 |
| `test_map_exits.gd`, tres entradas, marea, bloqueo y retorno | 133 |
| `test_exploration_controls.gd`, Vulkan, marcha, giro, parada y llegada única | 25 |
| `test_loading.gd` | 187 |

El validador de personajes dio cero errores y 40 avisos heredados. Sin atlas nuevos. Comprobados los adjuntos y sus huellas con Node. Comparador probado en Chrome con Playwright, clic, teclado, ampliación al 300 %, desplazamiento conservado y ventana de 390 px. Pendientes prueba física con proyector y mando, y una sesión seguida de extremo a extremo.

## Coste observado en MX350 · VA-17

Vulkan Forward+, límite de 60 FPS, sin sincronización vertical, 1920 × 991 y carga a 1600 × 900. Muestras cortas de 30 intervalos de proceso por cámara. Las cifras de memoria proceden del motor. El percentil 95 es sensible a la carga y al calentamiento. No permiten inferir una tasa sostenida.

| Vista | Mediana antes → después (ms) | P95 antes → después (ms) | Llamadas de dibujo antes → después | RAM / VRAM después (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Cementerio | 20,07 → 22,40 | 94,13 → 42,03 | 411 → 403 | 960 / 1199 |
| Ramal del Observatorio | 52,35 → 18,41 | 345,02 → 27,19 | 441 → 519 | 963 / 1199 |
| Escalera de la cumbre | 20,34 → 25,45 | 193,86 → 37,53 | 489 → 485 | 964 / 1199 |
| Río | 18,26 → 16,65 | 22,30 → 22,47 | 504 → 503 | 964 / 1199 |
| Costa | 15,90 → 15,82 | 30,67 → 29,80 | 115 → 143 | 169 / 683 |
| Bosque | 16,00 → 15,52 | 90,34 → 44,81 | 287 → 272 | 167 / 682 |
| Rompiente | 16,21 → 15,80 | 78,64 → 30,07 | 107 → 131 | 170 / 683 |
| Acrobacias | 16,27 → 15,80 | 23,63 → 30,14 | 36 → 76 | 98 / 213 |

**P2 pendiente.** La cumbre y el cementerio aumentan su mediana y varias vistas superan 16,67 ms. La cuadrícula pasó de 1187 a 1339 casillas comprobadas y de 976 a 1374 ms en la pareja de capturas. Repetir el perfil con alimentación estable antes de fijar presupuesto. El inventario de mantenimiento se ejecutó sin borrado. Sigue pendiente la auditoría global de distribución.

## Regeneración del atrezo

Ejecutar [model.py](../../scripts/retreat-props/model.py) en Blender 4.5.10 con `--background --factory-startup --python-exit-code 1 --python scripts/retreat-props/model.py -- <salida>`. En un proyecto temporal vacío ejecutar [pack.gd](../../scripts/retreat-props/pack.gd) con Godot 4.7.2 pasando la ruta absoluta de salida tras `--`. Se generan `brastos-plank.tres` y `acrobatics-post.res`. La repetición mantuvo los 312 vértices antes de indexar y los 96 × 320 píxeles del poste. El orden de triangulación y la serialización pueden variar. Los recursos integrados corresponden a los renders revisados.
