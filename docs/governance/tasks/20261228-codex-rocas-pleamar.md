# Rocas exteriores de las Cuevas de Pleamar

- **Identificador de tarea:** PLEAMAR-ROCAS-28
- **Agente responsable:** Codex
- **Rama y worktree:** feat/godot-camps-redesign, raíz. Pruebas independientes en `tmp/rocas28` sobre las fuentes locales sin versionar.
- **Objetivo:** Reducir los patrones repetidos en los farallones, la senda, los flancos de las escaleras y la fachada de B1. Mejorar luz, humedad y musgo.
- **Archivos y sistemas afectados:** [Directorio de Pleamar](../../../prototypes/godot-retiro/scripts/pleamar/). Los archivos de la tabla son relativos a él.
- **Estado:** LISTA PARA REVISIÓN
- **Dependencias:** Fase 2.6 de [Cuevas](20261226-antigravity-cuevas-pleamar.md).
- **Bloqueos:** Ninguno.
- **Último commit:** Pendiente, la base de Cuevas es local.
- **Fecha de actualización:** 2026-12-28
- **Siguiente paso:** [Revisar las seis vistas](../../../output/pleamar-rocas-28/index.html) y probar el recorrido en mesa con proyector.

## Registro de arte y mantenimiento A · +1

P2. El prisma de seis lados se repetía en la orilla, en las paredes y en los islotes. La prueba inicial de los farallones sirvió para ajustar el desgaste y los reflejos antes de extenderlos. Se conserva la dirección vertical del basalto, más visible junto a la escalera oeste. Referentes de composición y profundidad de Octopath Traveler II y de lectura táctica de Triangle Strategy.

| Objeto | Propietario | Base y candidata local | Criterio |
|---|---|---|---|
| MM_ExteriorSeaStacks, MM_ExteriorBasaltCliff, MM_ScenicCoastalContinuations y MM_B1MouthOverhangArch | pleamar_cave_builder.gd y pleamar_basalt_kit.gd | De prismas idénticos a bloques de perfil asimétrico, taludes y repisas. Las agrupaciones usan semillas locales y siguen su capa de corte. | VA-03, VA-07, VA-14. Conservar silueta de la boca, canal y recorte al entrar. |
| MM_ShorePath, MM_ShoreFoot, ExteriorWestCliffStaircase y ExteriorEastCliffStaircase | pleamar_cave_builder.gd y pleamar_basalt_kit.gd | Losas de ancho variable, cantos bajos y flancos de roca bajo el peldaño. Solo cambia la geometría visual. | VA-04, VA-15. Mantener huellas, ruta transitable y colisiones en ambas mareas. |
| mat_basalt_exterior y MM_MossLedges | pleamar_basalt_kit.gd y pleamar_cave_builder.gd | De bandas fijas a vetas, fisuras y manchas de musgo sobre superficies húmedas. Rugosidad de 0,56 a 0,82 en función de la marea. Apoyo de las matas sobre cornisas. | VA-02, VA-07, VA-15. Evitar brillo metálico, parches continuos y plantas suspendidas. |
| DirectionalLight3D y WorldEnvironment | pleamar_main_controller.gd | En exterior, sombras ortográficas hasta 296 m en lugar de 135 m y bruma entre 210 y 292 m para el foco a 240 m. Interior y vista general conservan su ajuste. | VA-11, VA-12. Leer el volumen y distinguir al grupo del fondo. |

ADAPT. Se reutilizan las texturas locales `basalt-coastal-albedo-v1.webp` y `a1-cliff-rugged-v8.jpg`, el generador de basalto y MultiMesh. Sin descargas, dependencias nuevas ni cambios de licencia. No se modifican escenas, UID, guardados, navegación, PNJ ni reglas de juego. Cambios en las fuentes locales de Pleamar, sin incorporar al índice los archivos ajenos que sirven de base.

## Verificación

Godot 4.7.2, Forward+ Vulkan, GeForce MX350, ventana de 1600 × 900. Se compararon seis pares con los mismos parámetros de cámara y marea. El agua, las partículas y los reposos animados pueden variar. El [informe](../../../output/pleamar-rocas-28/index.html) conserva los [hashes de los 12 PNG](../../../output/pleamar-rocas-28/hashes-sha256.json). El navegador de Playwright MCP no alcanzó el servidor temporal. En Chrome con Playwright local se verificaron los doce originales, clic, teclado, ampliación al 125 % y toque en 390 × 844, sin errores de consola.

| Vista fija de la boca, bajamar, 100 fotogramas | [Base](../../../output/pleamar-rocas-28/base/game.log) | [Candidata](../../../output/pleamar-rocas-28/musgo/game.log) |
|---|---:|---:|
| FPS medios | 22,78 | 29,97 |
| p50 / p95 en ms | 43,03 / 51,42 | 33,44 / 34,93 |
| Llamadas de dibujo / primitivas | 208 / 910 970 | 151 / 946 086 |
| VRAM / memoria estática de Godot en MiB | 796,0 / 643,6 | 796,3 / 645,3 |

P2 de rendimiento. La toma no acredita 30 FPS sostenidos ni mide todo el recorrido. Hubo pruebas sin render en paralelo en la tanda final. Se descartó la primera variante costosa del material tras aislar su coste en la GPU. Las lecturas de textura de la versión elegida son independientes y el cálculo de rugosidad usa la altura. La aceptación artística y el ensayo físico siguen pendientes.

La primera ejecución de transiciones detectó que faltaba el directorio compartido de A1 en la copia de prueba. Se añadió a esa copia y se repitió la suite. Los [resultados finales](../../../output/pleamar-rocas-28/tests/) de Godot sin render fueron 111/111 en fase 1, 70/70 en fase 2, 21/21 en escalada, 126/126 en PNJ y entorno y 133/133 en transiciones. Se mantienen 653 casillas en bajamar y 584 en pleamar. Los tres archivos de la candidata coinciden por SHA-256 con los instalados en el prototipo.
