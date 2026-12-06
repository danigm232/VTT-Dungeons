# Sprites del Retiro del Dragón · 4 de diciembre de 2026

[Comparativas de Godot y reproducción de los sprites](../../output/retiro-sprites-20261204/index.html)

## Hallazgos corregidos

| Prioridad | Objeto | Recurso anterior | Candidata activa en Retiro | Aceptación técnica |
|---|---|---|---|---|
| P2 | Mike · marcha | Filas `wizard-walk` del atlas reducido | Cinco ciclos dibujados, con tres rumbos reflejados, seis fases por rumbo y el retrato original como referencia | Los ocho rumbos conservan el apoyo. La altura media de cada ciclo queda dentro del 3,5 % de la estatura registrada. VA-01, VA-03, VA-07 |
| P2 | Trinity · reposo | `sw-maria-idle8` reutilizaba el cuchillo | Seis fases de reposo al sureste y siete poses sostenidas, todas con las manos libres | Reposo, postura de combate y ataque se resuelven por separado. VA-01, VA-03 |
| P2 | `zombie`, `zombie-2`, `zombie-3` · playa | Atlas de reacciones y poses pequeñas; en suelo se apreciaban pérdida de definición y bordes de recorte | Reposo y estado de combate en ocho rumbos de presentación, seis fases de caída por variante, pose de derribo con apoyo y pose final de derrota | El final de la caída es el mismo fotograma que la pose de derrota. Se conservan recuperación y reglas de colisión. VA-01, VA-03, VA-07, VA-17 |

El catálogo de la candidata es `prototypes/godot-retiro/characters/scopes/retreat-sprite-detail.candidate.json`. Cada definición `sw-retreat-*` registra el aspecto original, la lámina generada y su SHA-256, el recorte, su pivote y la altura de referencia. Se conservan 13 láminas originales de ImageGen, guiadas por las referencias propias de campaña, en `campaigns/stormwreck-isle/public/art/characters/retreat-detail-v1/originals/`. Los 76 PNG derivados suman 12.683.695 bytes y se cargan a resolución nativa, con mipmaps. Los reflejos y la pose de derrota reutilizan los PNG registrados.

## Verificación y alcance

- El validador de la biblioteca terminó con 0 errores. Sus 40 avisos se refieren a los cuerpos heredados y sus anclas.
- La escena del Retiro y el Taller de personajes en Godot 4.7.2 Forward+ superaron 75 comprobaciones. Se verificaron selección de vistas, apoyo, escala, combate de Trinity y caída y recuperación de los marineros.
- Las suites de PNJ y regresiones pasaron 445 y 99 comprobaciones respectivamente. Incluyen PNJ fuera de los tres redibujados, estados de combate y recuperación.
- Cuatro comparativas antes/después de 1280 × 720 con cámara fija por par. Los originales y sus hashes figuran en `output/retiro-sprites-20261204/capturas.json`. Los cambios de agua y vegetación entre tomas pertenecen al ambiente de la escena.
- Mantenimiento Nivel A con revisión del diff, inventario de arte, búsqueda de duplicados y pruebas de regresión. El plan general de limpieza de Nivel B quedó sin ejecutar porque Windows denegó el acceso a CIM en la consulta de procesos.
- Revisión visual local del Retiro y el Taller completada. Quedan la aceptación del usuario, la prueba física en mesa y el arranque en la distribución ya abierta. Pecio y Campamentos quedan fuera de esta candidata.
