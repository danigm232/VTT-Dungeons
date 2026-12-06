# Barca de la expedición de Stormwreck

## Auditoría e implementación

| Prioridad | Hallazgo | Corrección |
|---|---|---|
| P1 | El Pecio colocaba al personaje directamente en una plaza y el Retiro iniciaba la transición desde el suelo. | Embarque por fases desde la posición real. Desde el agua, nado, ascenso por la borda y asiento. Desde tierra o muelle, aproximación, paso alto sobre la borda y asiento. |
| P1 | El casco del Pecio, el del Retiro y el de las escalas eran geometrías diferentes. | Casco de roble de 4,60 m, plazas, toletes, remos y farol con una fuente común y el ID `retiro_rowboat_01`. El estado de puerto condiciona la aparición en una travesía. |
| P2 | En 3D se movían los remos mientras la tripulación mantenía la pose fija. En 2D los dos remos se desplazaban sobre el casco y todos miraban hacia proa. | El remero ocupa la bancada central y mira hacia popa. Recuperación, palada e inclinación usan la misma fase. El resto de plazas permanecen estables. El remo alejado se dibuja detrás del casco 2D. |

El casco se deriva del modelo procedural de Retiro `CoastalRowboat` y se instala en Retiro, Pecio y sus escalas. La travesía 2D conserva el dibujo de roble V3 y el mismo identificador de embarcación. La barca varada de Campamentos es un elemento decorativo de ese mapa.

El movimiento usa el registro de dibujos direccionales de Mía, Mike y Trinity. Se reutilizan marcha, nado, salto, gesto de interacción y asiento con pivote de pelvis. La parte de boga se anima proceduralmente sobre esos dibujos. Queda pendiente un ciclo dibujado de contacto de manos con los mangos.

El trabajo 3D está en `feat/godot-camps-redesign`. El enlace de embarque con P3 y R1 y el vehículo 2D se encuentran en el worktree `tmp/travel-2d-v2` de `feat/travel-2d-v3`. La revisión de ambas ramas está acotada a archivos de la barca y su conexión con el viaje.

## Candidata y pruebas

- Pecio, `test_rowboat_motion.gd`, Godot 4.7.2 Forward+. 245 comprobaciones. Cubre los tres héroes y la matriz de cinco giros por cinco inclinaciones, desde el embarque hasta el asiento y la palada. Incluye la liberación al bajar.
- Pecio, `test_pecio_integrity.gd`. Salida 0. Comprueba tripulación, dos pivotes, colisiones y compatibilidad con los cortes del barco grande.
- Retiro, `test_map_exits.gd`. 128 comprobaciones. Comprueba los retornos por tierra, el acceso marítimo a Pleamar, la separación de accesos y el sistema de mareas.
- Travesía independiente, `verify_boats.gd`. 8 comprobaciones en P3 y R1. Las dos parejas visuales conservan cámara, distancia de ruta, hora, clima y resolución. [Comparativas y capturas nativas](../../output/rowboat-review-20261202/index.html).
- Travesía, reloj de boga. Se comprueba que la fase avanza una vez por fotograma y que al pausar se detienen la palada y la estela.
- Enlace entre escenas y travesía. 13 comprobaciones del embarque en el muelle, la vuelta desde el agua y la disponibilidad por puerto, incluida la construcción del Pecio antes de añadir la escena al árbol.
- Mesa de prueba. P3 de ida y vuelta, con verificación de los puntos de llegada y la disponibilidad por puerto. Un recorrido funcional anterior pasó las 20 comprobaciones de P3 y R1, incluido el regreso desde el Pecio con la tecla contextual. El vehículo 2D se verificó también en la travesía independiente. La repetición de R1 con ambos componentes integrados superó el tiempo de espera del banco al cargar el Pecio. Esa copia presentaba avisos de importación de modelos del arrecife y cubierta.
- El validador del catálogo de personajes devolvió cero errores.
- La prueba en la mesa física del usuario sigue pendiente.
