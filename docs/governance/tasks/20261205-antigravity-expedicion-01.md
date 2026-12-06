# Encargo para Antigravity · Expedición 01

- **Identificador de tarea** — `EXP01-R1`
- **Agente responsable** — Antigravity, cuando el usuario solicite ejecutar el encargo.
- **Rama y worktree** — candidata aislada por definir a partir de las fuentes activas de Mesa y Viajes. La raíz auditada era `feat/godot-camps-redesign`.
- **Objetivo** — ida y vuelta manual del muelle del Retiro al Pecio del Rosa de los Vientos, con amarre a estribor, acceso físico a C1 y continuidad visible de la isla desde el puerto.
- **Archivos y sistemas afectados** — Mesa Stormwreck, Retiro Z1/Z2, Viajes 2D R1, barca compartida y accesos del Pecio. Especificación local de la expedición subordinada a [ROADMAP_V1.md](../../../ROADMAP_V1.md).
- **Estado** — PLANIFICADA. Auditoría realizada. Implementación pendiente de la petición expresa del usuario.
- **Dependencias** — Godot 4.7.2 Forward+, ensamblador de Mesa, recursos vecinos de Viajes, geometría y navegación vigentes del Retiro y Pecio.
- **Bloqueos conocidos** — falta validar una instalación del ensamblado nuevo, completar el ensayo físico y certificar al menos 30 FPS por tramo. Los fallos del paquete anterior y del ensayo alternativo a Pleamar se detallan más abajo.
- **Último commit de referencia** — `491a896d` con cambios locales en la raíz y `b6369a55` en la rama de referencia de Viajes V3.1. Revalidar los estados al iniciar.
- **Fecha de actualización** — 2026-12-05.
- **Siguiente paso** — cuando llegue el encargo de ejecución, identificar y arrancar la candidata aislada de la fase 0.

## Peticiones que remiten a esta ficha

«Haz el nuevo recorrido de la expedición 1», «haz el viaje hacia el Pecio» y peticiones equivalentes sobre la travesía desde el Retiro identifican este encargo. Si el usuario pide ejecutarlo, empieza por las fases 0–2 del primer bloque en el orden indicado. Si solo pide revisar, explicar o planificar, usa la ficha como referencia para responder. Las fases posteriores están descritas para preparar su integración y se inician cuando el usuario amplíe el alcance.

**Herramienta y modo.** Google Antigravity IDE/App en el proyecto local Dungeons, modo agente con una sesión de implementación aislada y verificación en Godot. Modelo recomendado **Gemini 4 Neon**, razonamiento **High**, si aparece en el selector. Alternativa **Gemini 4 Hydrogen**, también **High**, si está disponible. El primer modelo encaja en el cruce entre análisis visual y coordinación de código. La alternativa permite mantener el mismo alcance y criterios cuando disponibilidad o cuota condicionen la elección. Registrar la opción realmente usada y conservar la selección del usuario. [Modelos y niveles de Antigravity](https://antigravity.google/docs/models)

## Qué construir primero

`Muelle del Retiro → embarque → R1 manual → aproximación y amarre a estribor → subida por la jarcia a C1 → regreso a la barca → R1 manual de vuelta → mismo muelle.`

La Mesa conserva la autoridad sobre el estado de campaña, el grupo, los roles, los cambios de escena y el bote. Viajes 2D aporta la representación y el movimiento del tramo marítimo mediante sus cuatro segmentos existentes. El paso 2D↔3D debe reconocer el mismo punto de llegada, puerto, embarcación y tripulación. Se mantienen los otros usos de Viajes, incluidas las rutas de Pleamar. Limitar cualquier desactivación de automatismos a la modalidad de expedición.

Se conserva el trazado del Retiro y del Pecio. En el encuadre marítimo, el Retiro debe leerse como un enclave en la costa de una isla mayor. Se propone prolongar el sendero existente hacia una curva tras un espolón y extender la silueta de la costa a ambos lados con profundidad asimétrica. La prolongación detrás del cabrestante es escénica. Los metros jugables se deciden según el acceso existente y las pruebas de apoyo.

## Base de auditoría y decisiones de canon

- [Ficha de auditoría](20261205-codex-expedicion-01-auditoria.md) e [informe interactivo local](../../../output/expedicion-01-audit-20261205/index.html) con 86 capturas reales, 9 comparativas superpuestas y perfiles de diagnóstico de 5 escenarios. [Manifiesto de capturas](../../../output/expedicion-01-audit-20261205/capturas/manifest.json) · [Metodología](../../../output/expedicion-01-audit-20261205/evidencia/metodologia.md). Los archivos de `output/` son locales e ignorados por Git. En otro checkout, usar esta síntesis y solicitar la evidencia local que haga falta para un contraste exacto.
- La [toma de R1.1 en barca](../../../output/expedicion-01-audit-20261205/capturas/r1-local/r1-01-ida-dia.png) y la [vista baja 3D del muelle](../../../output/expedicion-01-audit-20261205/capturas/retiro-costa-limpia/muelle-day.png) motivan la muestra de costa. En la primera, el acantilado se interrumpe de golpe detrás del cabrestante. En la segunda, se aprecia un borde recto al fondo. En el código del Retiro el sendero bajo `pleamar-low` ya continúa más allá de su punto de transición. Contrastar ambos lados desde la cámara real antes de decidir cuánta costa añadir.
- **Canon oficial**, PDF original de *Los Dragones de la Isla de las Tempestades*, páginas impresas 5, 6–15 y 22–27. El puerto está en la costa norte. El pecio se sitúa aproximadamente al noroeste, al extremo de una sucesión de rocas y huesos, a casi 4 km y unos 100 minutos de remo. El acceso principal es por el estribor sur y la jarcia de C1. La brecha de popa sumergida lleva a C9. Mantener proa, popa y estribor coherentes entre viaje y escena. Pleamar queda al SO regional y el Observatorio al SE. Los lados del encuadre dependen de la cámara.
- **Adaptaciones aprobadas del Retiro.** Conservar orientación arquitectónica vigente, muelle, templo, celdas, cotas, navegación y composición aprobada. El banco de arena con muelle del Arrecife y la playa de campamento son aportaciones del VTT. Su relación física con R1 sigue siendo una decisión de diseño. Mantener los minutos de ficción diferenciados de la duración interactiva que se decida para la mesa. [Ficha técnica del Retiro](../../audits/RETREAT_TECHNICAL_ROADMAP_20261023.md) · [Informe del Pecio](../../evidence/PECIO_GODOT_LAYERS_20261114.md)

| Comprobación del 05/12/2026 | Resultado observado y límite |
| --- | --- |
| R1 en el prototipo local | **9/9.** Se comprobó avance, retroceso, detención y caducidad de entrada, selección de destinos y autoavance por defecto en el modo habitual. Una toma visual estacionaria no acredita el recorrido físico. |
| Copia del ensamblado existente de Mesa | **11/11** para ida a C1 y vuelta al muelle mediante confirmación DM, con puerto del bote y mochila conservados. **26/26** en Viajes/Mesa sobre loopback, incluida llegada C9 y separación de roles. Hubo errores y avisos en la retícula del Retiro por ausencia de `assets/data/retreat-terrain-v2.json` en esa copia. |
| Ensamblado nuevo de la auditoría | 18.634 archivos, **14/14** rutas de paquete comprobadas y 13 superficies leídas en el JSON del Retiro. Se detuvo la reimportación completa. Falta ejecutar la integración sobre esa candidata o su sucesora. |
| Regresiones y rendimiento | Salidas del Retiro **125/130**, con tiempos de transición y fallos en la alternativa marítima hacia Pleamar. Layout del Retiro **152/152**, Campamentos **297/297**, movimiento de barca del Pecio **512/512**. Cinco perfiles cortos. Pecio en Forward+ D3D12 tras pérdidas de dispositivo con Vulkan. Pendientes el recorrido sostenido, proyector y dispositivos físicos. |

### Prioridades de la implementación

- **P0.** No se confirmó un P0 en la auditoría. Bloquear la promoción ante pérdida de partida, corte que impida completar o volver del recorrido, duplicación de estado duradero o exposición de datos privados del DM.
- **P1.** Validar el paquete ejecutable y su retícula. Convertir la llegada directa por `spawn` en una aproximación y un acceso jugables. Asegurar el control manual de R1 y el retorno sin perder ni duplicar bote, tripulación o progreso. Verificar el presupuesto de rendimiento.
- **P2.** Corregir el corte de silueta, continuidad del acceso y lectura del costado. Verificar superficies y colisiones en los puntos de contacto, gestión de foco y entrada al cambiar de escena. Acotar con una nueva ejecución cualquier fallo de P3 que afecte al código compartido.
- **P3.** Revisar textos de ruta y claridad visual en los límites implicados, dentro del alcance del bloque.

## Archivos de partida y reutilización

| Área | Puntos de partida |
| --- | --- |
| Mesa y distribución | `godot-table/table.gd`, `lan.gd`, `mobile_bridge.gd`, `dm_bridge.gd`, `scripts/build-godot-table.mjs`, `test_table.gd` y `test_travel_v3_table.gd`. Reutilizar el catálogo de mapas, las órdenes DM válidas, los cambios de escena y el estado de mapa guardado por la Mesa. |
| Retiro | `prototypes/godot-retiro/scenes/main.tscn`, `scripts/retreat_layout_builder.gd`, `scripts/map_transition_manager.gd` y `assets/data/retreat-terrain-v2.json`. Identificar `Z1_Rowboat_Pier`, `Exit_Boat_Pecio`, `Spawn_from_retreat_boat` y la salida `pleamar-low`. |
| Viajes y representación marítima | `prototypes/godot-travel/campaigns/stormwreck/stormwreck_routes.gd` y `core/{travel_controller,travel_route,travel_progress,travel_environment,travel_vehicle,travel_party,travel_persistence}.gd`. Consultar `assets/art/v4_3d2d/CONTINUITY_MANIFEST_3D2D.json` para el origen del muelle y costa marítima. Contrastar las mejoras v3.1 con la barca local antes de incorporar cambios. |
| Bote y Pecio | `prototypes/godot-shared/rowboat/`, `prototypes/godot-pecio/scenes/main.tscn` y `scripts/{rowboat_controller,wreck_structure,reef_builder,map_transition_manager}.gd` del Pecio. Reutilizar asiento, boga, desembarque e interacción existentes. La Mesa ya conoce `from_travel_c1`, `from_travel_c9`, `retiro_pier` y `pecio_south`. En R1, la ruta normal lleva a las inmediaciones del estribor y deja subir a C1 mediante la interacción física. El identificador de llegada se conserva donde corresponda a llamadas existentes. |
| Desvíos y campamentos posteriores | `prototypes/godot-retiro/scenes/pecio_cove_arrival.tscn`, `prototypes/godot-campamentos/scenes/camp_wreck_beach.tscn`, `camp_scene_controller.gd` y el mecanismo de desvío y retorno de la Mesa. Usar la Playa como candidata para la cala lateral y conservar el selector DM. |

**Lecturas obligatorias según el bloque.** [V5 y procedimiento multi-IA](../DUNGEONS_INSTRUCTIONS.md) · [Coordinación activa](../COORDINATION_AND_MAINTENANCE.md) · [Arquitectura](../../../ARCHITECTURE_DECISIONS.md) · [Mesa unificada](../../evidence/GODOT_UNIFIED_TABLE_20261128.md) · [Viajes en la Mesa](20261202-codex-travel-table.md) · [Barca de Viajes](../../evidence/STORMWRECK_ROWBOAT_TRAVEL_20261204.md) · [Dirección artística](../../design/VISUAL_ART_DIRECTION.md) · [Roadmap visual](../../VISUAL_ROADMAP.md) · [Referencias visuales](../../design/VISUAL_REFERENCE_LIBRARY.md) · [VA-01–VA-18](../../audits/VISUAL_GAP_AUDIT_20261101.md).

## Fase 0 · Candidata reproducible

1. Releer [ROADMAP_V1.md](../../../ROADMAP_V1.md) y [PROJECT_STATE.md](../../../PROJECT_STATE.md). Comprobar `git status -sb`, `git worktree list`, `git log -10 --oneline` y las fichas activas. La auditoría observó `feat/godot-camps-redesign` en `491a896d`, `feat/travel-2d-v3` en `14c856e7` con cambios locales y `feat/travel-2d-v3-1` en `b6369a55`. Documentar la base elegida y el conjunto de cambios locales que se vaya a incorporar. Un checkout limpio puede carecer del prototipo Viajes local que entró en la auditoría.
2. Preparar la candidata en un checkout o copia reproducible aislados. El ensamblador usa el inventario de Git y admite determinados recursos locales. Comprobar que entran los proyectos previstos, sus definiciones de personajes y los recursos de render de los que dependen. Usar perfil de Godot separado, datos sintéticos y un puerto de prueba libre en loopback. Mantener la Mesa habitual, los puertos 3000/47930 y los guardados reales fuera de las pruebas.
3. Ensamblar, importar y arrancar. Comprobar que el JSON de terreno está incluido y que `TacticalGridOverlay` lo lee de verdad. Revisar apoyos del grupo y de PNJ, salidas del Retiro, tramo marítimo y acceso al Pecio. Registrar errores de importación y ejecución aunque el proceso devuelva 0. Si falta un recurso, localizar su propietario y su ruta de ensamblado antes de corregir la candidata.
4. Capturar la línea base de cámara en muelle y barca antes de tocar la costa. Ejecutar las regresiones de salida, ida y vuelta y barca sobre esta candidata, contrastando y separando los resultados nuevos de los de la auditoría.

**Salida comprobable.** Registrar referencia Git, archivos locales incorporados, versión y controlador de Godot, perfil aislado, manifiesto del ensamblado, carga del Retiro con retícula, pruebas fallidas y pasos exactos para repetirlas.

## Fase 1 · Ida y vuelta manual por C1

1. Reutilizar el embarque desde el muelle y las zonas existentes del bote. Validar reserva del puerto, ocupación, cancelación y separación de participantes. Aplicar una política de piloto explícita y compatible con el control de la Mesa. Conservar una barca autoritativa al cruzar el límite 3D↔2D.
2. Adaptar R1.1–R1.4 al modo manual. El grupo arranca detenido. La barca responde al control, se detiene al soltarlo o al caducar la entrada y puede girar y retroceder. Las cinemáticas preservan la posición. Evitar la activación automática de progreso por inicio, pausa, reconexión u orden DM habitual. Los límites de navegación se leen en la costa, los bajíos y los escollos. La escala narrativa se conserva en los datos.
3. Encadenar la aproximación con un punto de amarre válido en el sector de estribor. Reutilizar el Pecio y sus colisiones y jarcia. El viajero llega al agua o a la barca en un punto seguro y elige cuándo desembarcar y subir a C1. Mantener permisos, orientación y apoyo entre superficies. La confirmación del DM y sus herramientas de prueba quedan disponibles según sus contratos. El acceso normal debe poder completarse con las acciones de juego.
4. Habilitar la vuelta desde el amarre de estribor. Probar regresar al muelle, bajar del bote y volver a embarcar. Restaurar puerto y posición de retorno cuando se cancela una salida o se rechaza una carga. Si se requiere un estado de transición persistente, reutilizar la fuente de verdad de Mesa y evitar una segunda copia autoritativa de la barca o del inventario.
5. Ensayar el recorrido en una sesión del DM y las vistas de jugador/proyector. Para el primer bloque, mantener los encuentros significativos bajo activación explícita del DM. Comprobar que el regreso funciona después de una pausa y que los secretos de campaña no aparecen en la información pública.

**Salida comprobable.** Un registro de ida y vuelta por la entrada habitual, desde el primer embarque hasta el regreso, con paradas y marcha atrás en ambos sentidos. El resultado debe mostrar el amarre, el acceso físico a C1 y la persistencia de puerto, tripulación, mochila, PG, reloj, clima, marea y progreso relevante. Las órdenes de salto de QA únicamente sirven para pruebas parciales.

## Fase 2 · Muestra de continuidad de costa

1. Usar las vistas reales de referencia. Hacia la izquierda del encuadre de R1.1, mostrar algo más del sendero costero existente hasta que se pierda tras una curva y un espolón de basalto. Prolongar por detrás la costa y la vegetación hacia planos más distantes. Mantener los apoyos y el acceso de Pleamar.
2. En la derecha de esa toma, detrás del cabrestante, preparar un promontorio bajo que retroceda hacia el fondo y rompa el corte abrupto. Usar roca y vegetación existentes con menor contraste a distancia. Mantener el frente marítimo abierto, el templo legible, la playa y el muelle en sus emplazamientos vigentes.
3. Tomar la costa 3D como fuente de la proyección 2D o documentar una proyección derivada consistente. Revisar bordes, transparencia, coincidencia de muelle, espuma, reflejo y rumbo de la barca. Usar primero basalto, materiales costeros, árboles, props, perfiles de luz y sprites ya integrados. Conservar originales y las referencias aprobadas. Registrar cualquier derivado por ID, propietario, propiedades anteriores y nuevas y VA afectado. Aplicar el pipeline de personajes si cambia un sprite.
4. Capturar desde el muelle a pie y desde la barca al zarpar. Usar vistas bajas y, como apoyo, vista elevada/cartográfica. Revisar día, ocaso y noche en la misma candidata. Para cada antes/después mantener resolución, cámara, rumbo y estado equivalentes. Registrar SHA-256 de los originales y aplicar la superposición con [visual-comparison.mjs](../../../scripts/lib/visual-comparison.mjs). Mantener las comparaciones de perspectivas distintas en paralelo.

**Salida comprobable.** La costa se percibe conectada en ambas vistas, el sendero se entiende hasta su curva, cabrestante y templo siguen siendo hitos, y los márgenes de roca/agua no muestran cortes artificiales visibles. Demostrar que el muelle, el paso a Z2 y las salidas existentes siguen siendo transitables. Presentar la muestra al usuario para aceptación artística antes de extenderla al resto de la travesía.

## Fases posteriores

| Fase | Entrega acotada y decisión pendiente |
| --- | --- |
| 3 · Acceso alternativo C9 | Nadar a la brecha sumergida de popa y volver al amarre. Validar ubicación del grupo separado, oscuridad, colisiones y los estados de agua del interior. Confirmar cómo se gestiona el bote cuando solo parte del grupo entra. |
| 4 · Cala y campamentos | Probar la Playa como cala lateral conectada y opcional, con atraque, descanso y retorno al punto exacto. Contrastar si el Arrecife representa esa costa, un desvío distinto o una muestra prescindible. Reutilizar campamentos y el selector manual del DM. Los campamentos dinámicos quedan para superficies aptas, definidas y comprobadas. |
| 5 · Encuentros y mapa | Comprobar pausas por encuentro iniciado por DM y reanudación. Decidir número de bifurcaciones, duración jugable, reglas de separación y si se ofrece viaje rápido opcional por mapa entre puntos descubiertos. Mantener la escala de recorrido semilineal. |

## Matriz de pruebas y cierre

| Prueba | Cómo ejecutarla y qué debe quedar registrado |
| --- | --- |
| Construcción y redistribución | En la copia aislada, usar `node scripts/build-godot-table.mjs` con `DUNGEONS_TABLE_ADDRESS=127.0.0.1` y `DUNGEONS_TABLE_PORT` de prueba. Importar con Godot 4.7.2 `--headless --editor --import --path <mesa_aislada> -- --table-test --loading-review`. Guardar salida, versión, rutas necesarias y evidencia de carga 3D. Si falta la GPU o un recurso, consignar exactamente qué prueba queda pendiente. |
| Integración de Mesa | En el ensamblado aislado, ejecutar `res://table/test_table.gd` y `res://table/test_travel_v3_table.gd` con `--headless --path <mesa_aislada> --script <suite> -- --table-test --loading-review`. Para la variante LAN añadir `--table-test-lan --table-test-port=<puerto_de_prueba>`. Conservar resultados, errores y advertencias. La suite existente incluye saltos DM. Completarla con el recorrido manual y retorno de la fase 1. |
| Regresión de prototipos | Con `--headless --path <prototipo_aislado> --script <suite>`, ejecutar Retiro `res://scripts/test_map_exits.gd`, `res://loading/test_map_roundtrip.gd` y pruebas de layout/cámara cuando se toquen. Viajes dispone de `test_travel_core.gd`, `test_travel_boat_visuals.gd`, `test_travel_boat_lantern.gd` y `test_travel_integration_v3.gd` en `scripts/`. Pecio dispone de `test_rowboat_motion.gd`, `test_pecio_integrity.gd` y pruebas de cámara. Añadir la suite de Campamentos si se toca su integración. |
| Entrada, reversión y navegación | Por juego normal, cancelar en el muelle, repetir embarque, alterar sentido en distintos tramos, soltar salida de entrada y llegar por estribor. Probar bordes visibles, apoyos y orientación al salir y volver. Registrar posición, puerto, estado de transición y cámara antes/después. |
| Persistencia y fallo de carga | Con partida sintética, conservar PG, mochila, selección, reloj, clima, estado de escenario y localización de la barca tras un retorno, un fallo recuperable y un reinicio de la candidata. Verificar que repetir la acción o reconectar mantiene una única embarcación y una sola autoridad sobre la posición. |
| Roles y proyección | Verificar DM, jugador y proyector en escritorio y, para aceptación física, mando real en la Wi-Fi de la mesa. Probar pérdida y recuperación de entrada, foco durante la transición, recepción pública y exclusión de datos reservados al DM. |
| Rendimiento | Medir sobre calidad acordada en Forward+, con hardware, resolución, controlador, estado de caché, prueba de escritorio y de proyector registrados. Medir carga fría y caliente, FPS por tramo, peor segundo e intervalos sobre 33,33 ms, p95/p99, CPU/GPU, memoria/VRAM y draw calls cuando se puedan instrumentar. El criterio es al menos 30 FPS sostenidos durante el recorrido, incluidos los cambios de escena. Identificar dónde se incumple y cuáles resultados son diagnósticos. |

**Entrega de cada fase.** Dejar candidata jugable, un registro fechado en `docs/evidence/` con comandos, resultados, cambios por propietario y P0–P3, y sus capturas y hashes en `output/`. Indicar los reprocesos y los avisos pendientes. Ejecutar mantenimiento Nivel A por bloque y Nivel B cuando corresponda según coordinación. Actualizar la ficha, [PROJECT_STATE.md](../../../PROJECT_STATE.md) y [COORDINATION_AND_MAINTENANCE.md](../COORDINATION_AND_MAINTENANCE.md) al cierre según el procedimiento compartido. Añadir al roadmap maestro un enlace breve cuando corresponda.

**Criterio final.** Dejar registrado por separado qué quedó construido, qué pasó las pruebas técnicas, qué se revisó visualmente, qué aceptó el usuario y qué se probó físicamente. El cierre de este encargo no cierra por sí mismo Q1, M5 o M7. Proteger recursos, `.uid`, guardados y trabajo paralelo, y conservar originales de toda evidencia. Los PDF comerciales, datos de partida, notas privadas y credenciales permanecen en local. Commit, fusión, publicación o promoción a la Mesa habitual requieren autorización que los cubra.
