# Guardia, reposo y combate en grupo · 18–19/12/2026

En la mesa local preparada, abre el laboratorio. El botón **Encuentro → Añadir a Mike y Mía** inicia un encuentro con los tres PJ. Úsalo antes de registrar iniciativas. Al cambiar de modalidad se reinicia el encuentro. La partida de campaña y sus guardados quedan separados. En un combate de grupo, cada persona elige su propia ficha en el mando.

## Arte

En [el generador de Godot](../../scripts/bake-idle-hd.gd), la malla de cada cuerpo usa el arte original del proyecto y articulaciones con profundidad. La postura transfiere el peso entre caderas, hombros, codos, manos y cuello. Los pies permanecen anclados. La proyección genera sprites WebP transparentes de 416 píxeles de alto con escala común por ciclo. Las texturas en juego usan mipmaps y se comparten por apariencia. VA-01, VA-03, VA-07, VA-10, VA-17 y VA-18.

| Definición sw-hd-… | Original en campaigns/stormwreck-isle/public/art/m3 | Antes | Candidata |
| --- | --- | --- | --- |
| maria-guard | trinity/maria_combate_idle_01.png | 3 a 4 fps | 48 a 18 fps, puño y daga |
| maria-rest | trinity/maria_idle_01.png | reposo direccional de la biblioteca | 48 a 14 fps, brazos bajos |
| zombie | zombie/zombie1_base.png | 8 a 4 fps | 48 a 14 fps, balanceo y mandíbula |
| zombie-2 | zombie/zombie2_base.png | 8 a 4 fps | 48 a 16 fps, tirón del cuello |
| zombie-3 | zombie/zombie3_base.png | 8 a 4 fps | 48 a 12,5 fps, mano y pañuelo |
| zombie-4 | zombie/zombie4_base.png | 8 a 4 fps | 48 a 13,5 fps, inclinación tardía |

Las seis [definiciones](../../prototypes/godot-shared/characters/definitions/animations/) conservan la ruta y SHA-256 de cada original. Para reproducir los fotogramas, ejecutar el generador desde un proyecto vacío de Godot 4.7.2 dos niveles bajo la raíz del repositorio. Validar de nuevo el alcance antes de importar cualquier variante. La biblioteca conserva la fuente y la copia exacta obligatoria del importador. El juego monta una sola copia de 288 fotogramas, 12.056.704 bytes. Guardias en tres cuartos reflejadas hacia el lado opuesto. En exploración se actualizan S, SE y SO y se conservan los demás ángulos. El Retiro espera a que el mapa cargue a los PNJ ocultos.

[Revisión](idle-hd-20261218/review.json) · [Taller](idle-hd-20261218/idle-workshop.png) · [Muestra](idle-hd-20261218/idle-hd.png). El informe local Comparar-reposo.html usa el componente común, panel de Godot 1280 × 720 con la misma escala, punto temporal y cinco actores. La nueva orientación de las figuras es parte del cambio. SHA-256 de los originales locales

- reposo-before.png · `df010ecaf6236a173ba54f780c93e54887c6ddf209ec47364d999d239c50a79d`
- reposo-after.png · `b8cc23bfd0e0268fd702cf9031cc104395c9bfa9ad7584f1cc9d79b5303d8b56`

## Primera prueba de grupo y efectos

- [Secuencias](../../godot-table/party_motion.gd) de Mike y Mía con sus originales registrados sw-mike-idle8 y sw-mia-idle8 y los atlas existentes de wizard y cleric. Ambos conservan ocho fases de reposo y ocho de ataque por rumbo. Los conjuros combinan dos fases de anticipación, ocho de hechizo y dos de recuperación. Las reacciones de ambos reutilizan agacharse y arrastrarse. Las transiciones de Trinity añaden poses a arco, segunda hoja, impactos, caída, incorporación y gestos breves. Los estados inmóviles como muerte conservan una pose. No se han dibujado doce imágenes independientes para cada acción.
- El laboratorio usa la ficha y las acciones con resolución disponible. Mike dispone de espada corta, Rayo de escarcha y Misil mágico. Mía tiene maza, hacha, hacha arrojadiza, Llama sagrada y Palabra de curación. Se mantienen los dos espacios de nivel 1 de cada lanzador. Los conjuros con adjudicación guiada de la campaña quedan fuera del selector del laboratorio. El visor privado de Gestos sigue centrado en Trinity.
- [Efectos](../../godot-table/tactical_performance.gd) sincronizados con el contacto. La estela de los proyectiles mágicos sigue el vuelo del proyectil, sin resolver daño adicional. Arcos rotados, destello, partículas y anillo de impacto. La curación usa un pulso ascendente verde y un número positivo.

## Pruebas de la primera versión

- Taller de Godot, 2.028 comprobaciones sin errores. Alcance idle-hd con 11 definiciones y cinco advertencias sobre equipo pintado. La revisión técnica no certifica equipo modular sobre esas capas. La aceptación artística del usuario está pendiente.
- Reglas 105/105. Laboratorio con 44 opciones del visor, 15 cámaras, proyección, disparo, deshacer, reinicio y vuelta. Prueba de sprites de cinco perfiles en ocho rumbos. En 120 fotogramas de la prueba aislada con la MX350, media de 61,54 FPS y 797,30 MiB de memoria gráfica. Con varias pruebas simultáneas se observaron 27,89 FPS. La muestra aislada corresponde al encuentro de Trinity y tres enemigos.
- Grupo 138/138, con prueba de curación, turnos, tiradas, reacciones gráficas, escarcha, Llama sagrada y tres dardos con un espacio. Red local 35/35, incluida la separación de fichas. Se probó la galería en Chrome y se inspeccionaron capturas del laboratorio.
- Retiro real probado en Godot con 1.138 casillas, revelado de tres marineros, 48 fases en guardia y reposo frontal, puntería y ocho fases de poción. P2 · Se repite el aviso previo de nueve objetos al cerrar el mapa. Sin partida física ni medición sostenida en el proyector. Nivel A con revisión de cambios, duplicados, coste, perfil compartido y caché. La auditoría global de distribución sigue pendiente.

## Mike y Mía · segunda revisión del 19/12

La [biblioteca revisada](idle-hd-20261219/review.json) contiene 528 fotogramas. Se han cotejado los 24.480.766 bytes entre el horneado, la importación y la mesa preparada. Sustituye la primera revisión de 288 imágenes y la prueba inicial de grupo. [Mía y guardia de Mike](idle-hd-20261219/idle-hd.png) · [Mike y marineros](idle-hd-20261219/idle-hd-2.png) · [Taller](idle-hd-20261219/idle-workshop.png).

Las ocho nuevas definiciones sw-hd-mia-* y sw-hd-mike-* usan directamente los PNG de cada personaje en campaigns/stormwreck-isle/public/art/characters/base-v1/{mia,mike}. La ruta, el autor del recurso original según el catálogo, sus condiciones y el equipo pintado se conservan. Cada definición incluye el SHA-256 del original. Rig y render en [bake-idle-hd.gd](../../scripts/bake-idle-hd.gd), selección en [idle_motion.gd](../../godot-table/idle_motion.gd) y [party_motion.gd](../../godot-table/party_motion.gd). VA-01, VA-03, VA-07, VA-10, VA-17 y VA-18. Referencia de lectura a distancia y separación de siluetas de Triangle Strategy.

| Sufijo | Original de cada PJ | Antes | Nueva secuencia por PJ |
| --- | --- | --- | --- |
| rest | idle-01.png | 8 a 4 fps | 48 a 14 fps |
| guard | idle-05.png | mismo ciclo de reposo | 48 a 18 fps |
| spell | idle-05.png | 2 + 8 + 2 poses de dos secuencias | 12 a 14 fps, impulso al centro de la acción |
| hit | idle-05.png | agacharse y volver | 12, duración ajustada al impacto |

Son fotogramas obtenidos por articulación de las ilustraciones. El desplazamiento de escudo, maza, libro y túnica se limita para conservar la silueta. Se conservan las ocho fases de ataque físico por rumbo y los demás ángulos de exploración. El visor privado de Gestos añade cinco opciones de cada lanzador en el encuentro de grupo. Los ciclos nuevos están disponibles en vista frontal de tres cuartos y reflejada.

La [geometría de efectos](../../prototypes/godot-shared/combat/combat_cues.gd) se comparte con los tres mapas. Rayo de escarcha emite un haz y un cristal hexagonal, Misil mágico traza un arco violeta por dardo, Llama sagrada cae sobre el objetivo y Palabra de curación asciende en tres espirales. El avance de cada estela se calcula en el material de una sola malla. El modo de movimiento reducido de la campaña omite estos trazos. Los efectos se crean a partir de acciones resueltas.

### Comprobaciones finales

- Taller de Godot 4.7.2 Forward+ en MX350, [3.725 comprobaciones](idle-hd-20261219/idle-native.json) sin errores, incluidos contorno, apoyo, 48 o 12 imágenes distintas por clip y reflejo. 21 definiciones en el alcance. Siete advertencias sobre equipo pintado. Aceptación artística pendiente.
- Grupo 167/167, con las 54 entradas del visor y la revisión de las diez nuevas, gesto de magia, consumo de un espacio para tres dardos, un contacto por lanzamiento, limpieza y movimiento reducido. LAN aislada 35/35, reglas 105/105, cinco perfiles en ocho rumbos, 44 opciones en solitario, 15 cámaras, proyección, deshacer y reinicio. Laboratorio en solitario, 120 fotogramas, 60,94 FPS de media y 797,30 MiB de memoria gráfica. La muestra no permite estimar el rendimiento sostenido de una partida en grupo.
- Retiro, 1.138 casillas. Verificados reposo y guardia de los tres héroes y tres marineros, impactos y conjuros de Mike y Mía, suspensión y vuelta, proyección y poción. P1 resuelto en la copia local al incluir la rutina de zombis si existe durante la preparación. El trabajo paralelo de esas rutinas queda fuera del commit. P2 pendiente al cerrar el mapa, el mismo aviso previo de nueve objetos. Sin mesa física.
- Comparar-grupo.html usa el panel común a 1280 × 720, a los 0,75 s y con una misma escala por personaje. La muestra anterior se reconstruye con las fases de idle8 utilizadas por la primera versión de grupo. SHA-256 locales del antes `7d546f9af9859794d5fc1a9ac40ddeac05328ed9fe5608606c78d03dd2b1d72e` y del después `e7022c09bf441c9c3e6d403c799b0684aeea06b3323dceb6ffc11192f60106c5`. Mike-Mia-HD.html reúne los 240 fotogramas de ambos PJ y capturas locales de los cuatro conjuros.
