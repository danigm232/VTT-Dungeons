# Trinity · repertorio de combate de nivel 1 · 17/12/2026

Rama `codex/combate-20261215` · base `4662e350` · implementación `e22aa6a9`. Amplía el [laboratorio táctico](COMBATE_20261215.md). Candidata verificada en Godot, pendiente de aceptación artística y partida física.

## Cómo revisarlo

Abre el laboratorio desde `PROBAR-COMBATE.cmd`. En **Dirección de juego → Gestos**, el bloque superior declara maniobras. En el visor privado inferior puedes elegir una de las 43 entradas, cambiar el rumbo, pausar, arrastrar el deslizador, avanzar un fotograma y ajustar la velocidad. El visor conserva la selección al actualizar el turno y no modifica la partida ni aparece en la proyección.

Para ver el lanzamiento en juego, en el turno de Trinity elige **Lanzar daga**, marca un marinero a alcance y confirma. Comprueba la salida al abrir la mano. Prueba después el ataque de la daga restante. Para comparar con el ataque de dos armas, reinicia y usa la primera daga en cuerpo a cuerpo. En una maniobra guiada el DM decide el resultado y aplica el efecto pertinente.

## Qué cubren las 43 entradas

| Grupo | Entradas del visor |
| --- | --- |
| Ataques (6) | Segunda daga, daga restante, daga y oportunidad, arco corto, lanzamiento, golpe sin armas |
| Furtivo (5) | Daga, arco, lanzamiento, segunda daga y daga restante |
| Posición y desplazamiento (9) | Guardia, preparar, marcha, carrera y retirada, sigilo, arrastre, trepa, salto y nado |
| Maniobras (4) | Esquiva, destrabarse, agarre y empuje |
| Impactos y estados (8) | Físico, fuego, magia, caída, derribada, inconsciente, muerte e incorporación |
| Apoyo e interacción (11) | Poción, estabilizar, ayudar, buscar, estudiar, usar objeto, influir, herramientas, desarmar trampa, antorcha y sentarse |

La ficha usa la clave interna `maria`. El perfil de [movimiento](../../godot-table/combat_motion.gd) combina arte de la biblioteca y diez secuencias nuevas. La carrera usa los ocho rumbos existentes. Los furtivos enlazan sigilo con el golpe del arma. Oportunidad reutiliza el ataque correspondiente. Tras lanzar una daga el segundo ataque usa la ilustración de una sola hoja. Desarmar trampa cambia el orden y ritmo de las herramientas. Los gestos de tres cuartos se reflejan cuando falta el ángulo opuesto. Varias entradas comparten dibujos.

## Arte y procedencia

Fuente directa del proyecto `campaigns/stormwreck-isle/public/art/m3/trinity/maria_combate_idle_01.png`. Se usó ImageGen para las [hojas y sus instrucciones](../../prototypes/godot-shared/characters/sources/trinity-combat/). Propietario de cada secuencia en `prototypes/godot-shared/characters/definitions/animations/sw-maria-combat-<ID>.json`. Cada ID corresponde a una hoja transparente de 1536 × 1024, cuatro columnas y dos filas. [Extracción](../../scripts/extract-trinity-combat.gd), comprobación RGBA, validación modular, inspección nativa e importación acotada a `trinity-combat`. Se conservaron los originales y se descartaron pruebas con fondo residual. Sin superposición de equipo.

| ID | Necesidad en la base | Candidata de ocho dibujos |
| --- | --- | --- |
| offhand | Distinguir las dos armas | Corte con la segunda daga |
| throw | Separar amago y salida en el lanzamiento | Preparación, mano abierta en el quinto dibujo y recuperación |
| unarmed | Evitar mostrar un arma al golpear sin ella | Puñetazo |
| disengage | Diferenciar la ruptura de contacto | Paso defensivo |
| dodge | Sustituir poses compartidas | Descenso, desplazamiento lateral y vuelta a guardia |
| grapple | Mostrar el intento de presa | Extensión y cierre de brazos |
| shove | Distinguir el empuje del agarre | Impulso con ambas manos |
| potion | Mostrar el consumible | Sacar, beber y guardar |
| stabilize | Distinguir la asistencia a un caído | Arrodillarse y atender |
| tools | Dar un gesto específico a la cerradura | Manipular el mecanismo |

Referencias VA-01, VA-03, VA-07, VA-17 y VA-18. Se revisaron silueta, continuidad del traje, escala, apoyo y lectura con el original de Trinity como referencia principal. La aceptación del usuario sigue pendiente para las diez filas.

[Plancha de Godot](trinity-combat-20261217/poses.png) · [Informe del taller](trinity-combat-20261217/native.json) · [Revisión](trinity-combat-20261217/review.json). La entrega local incluye `Trinity.html` para reproducción sin conexión y `Comparativa-Trinity.html` con el control común de superposición. La comparación se limita al lanzamiento y la esquiva, filas 3 y 4 del mismo panel de 1280 × 720, a la misma escala. Las secuencias inéditas aparecen en la plancha.

| Original | SHA-256 |
| --- | --- |
| Panel previo, Despues.png | `eb20622b43f9828ba6598d720e54a59d041b0a748562ac8d39c47d95407986fb` |
| Panel actual, Trinity-ahora.png | `fc6575f5a1752e50626f464251d1a20794083593aadf51a9c1a66eb4137ca890` |
| Plancha de 80 dibujos | `dc588d82a1e656de7ca9102ff95c9405f547a96daa4976ecde42e413865d811a` |

## Integración y verificación

- El laboratorio y el móvil admiten once declaraciones guiadas. Preparar conserva el arma para la reacción. El arrastre cuesta el doble de movimiento e incorporarse cuesta media velocidad. El mapa unificado instala el perfil en el controlador de campaña y conserva la dirección nativa del DM. Se actualizaron los controladores de Retiro, Pecio y Campamentos preservando las particularidades del Pecio.
- Validación del alcance modular con cero errores y una advertencia por ropa y armas pintadas. El taller y `test_trinity_motion.gd` pasaron 527 comprobaciones de secuencias, texturas, apoyos, márgenes y orientaciones. La revisión identifica la misma versión que el informe nativo.
- `test_tactical.gd` pasó 105 comprobaciones y `test_tactical_lan.gd` pasó 27 en local. `test_tactical_sprites.gd` pasó con cinco actores y ocho rumbos. `test_combat_lab.gd` verificó 43 entradas privadas, menú, 15 combinaciones de cámara, proyección, disparo, deshacer, reinicio y regreso. Muestra local de 120 fotogramas en MX350, 60,39 FPS de media y 592,28 MiB de memoria gráfica medida en el laboratorio.
- `test_tactical_map.gd` pasó con la versión final en Retiro. Comprobó el panel del DM, la suspensión y el retorno, tres marineros, proyección sobre el suelo, 1.138 casillas y los ocho dibujos de beber la poción en campaña. Al salir del mapa Godot avisó de nueve instancias pendientes en ObjectDB, también observado en la prueba anterior.
- La galería local se probó en Chrome con teclado y ancho de 390 píxeles. La prueba de escritorio simula ese tamaño.
- Nivel A · revisión de cambios y recursos, rutas públicas, pruebas, memoria y recuento. Las copias de fuente y de importación pertenecen al flujo de personajes. El montaje de la mesa reutiliza los 80 dibujos entre campaña y laboratorio. Se usó el proyecto preparado con la caché existente.

## Límites

- **P1** · El DM arbitra la presa, el empuje, el consumo y curación de la poción, la estabilización, las pruebas y efectos contextuales. Ayudar o estabilizar a otro PJ requiere un aliado en el mapa. El laboratorio inicial tiene un solo PJ. Trepar, saltar o nadar requieren terreno adecuado. Las entradas del visor incluyen estas situaciones aunque el turno actual no permita ejecutarlas.
- **P2** · Pendientes la aceptación artística, el ensayo con móvil y proyector físicos, la revisión de escenas de Pecio y Campamentos en vivo y una importación completa sin caché. Los límites de la [candidata anterior](COMBATE_20261215.md) siguen vigentes salvo las mejoras de movimientos aquí verificadas.
