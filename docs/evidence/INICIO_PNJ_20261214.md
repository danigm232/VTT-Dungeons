# Inicio de mesa y catálogo de PNJ · 14/12/2026

El lanzador `JUGAR-MESA-GODOT.cmd` ensambla las fuentes al abrirse. En la mesa local, `godot-table/start_screen.gd` utiliza los nueve destinos de `StormwreckTable.MAPS`. Se inicia en Jugador y Retiro. El botón Entrar solicita una sola carga. La vista local no sustituye la autenticación del mando LAN.

## Uso en los mapas 3D

1. En DM, abrir PNJ y escribir parte del nombre, por ejemplo «arpia».
2. Elegir la variante y pulsar Colocar o Intro. Hacer clic sobre una superficie libre. Esc cancela.
3. La ficha queda seleccionada. El menú contextual permite trasladarla. El panel gestiona visibilidad, PG y enfoque.

`godot-table/npc_library.gd` consulta las definiciones de personajes existentes (40 en la copia revisada, menos los tres PJ). No carga todas las texturas al abrir el buscador. Las instancias tienen identificador propio. Se conserva por mapa una instantánea en memoria de posición, PG y visibilidad al viajar. No se escribe un guardado en disco. Los PNJ sin perfil de combate se distinguen como ficha básica (10 PG, CA 10, velocidad 9, sin ataques específicos). Añadir una copia no inicia rutinas ni acontecimientos narrativos.

## Auditoría dirigida

- **P1**. El Pecio y los campamentos podían publicar su rol predeterminado al construir la interfaz. Reciben el rol de la mesa antes de entrar al árbol.
- **P1**. El menú contextual alternaba el nodo sin actualizar la ficha. Ahora delega en el mismo control de visibilidad del panel. Se sincronizan física y colisión de los refuerzos. Se bloquean superposiciones inmediatas al revelar.
- **P2**. La selección de colocación se cancela al cambiar de rol y los clics sobre controles se excluyen. La búsqueda ignora tildes y mayúsculas.
- **P3**. Godot advirtió de instancias ObjectDB al cerrar pruebas headless. Origen sin aislar.

## Reproducción

Con un proyecto de revisión ya importado, ejecutar `node scripts/build-godot-table.mjs --dm-review --scripts-only` y después `godot --headless --path runtime/godot-table-dm-review --script res://table/test_start_npcs.gd -- --table-test --loading-reduced`. Por defecto abre Retiro. Añadir `--test-player` para playa o `--test-pecio` para el Pecio. Se utiliza el manejador de clic con eventos sintéticos y colisiones reales.

Menú nuevo revisado en Godot 4.7.2 Forward+ a 960 × 540. Captura local `output/inicio-pnj-20261214/inicio.png`, SHA-256 `E323686E7E50A038B19D2293B3DF6ADCBF49A111FED6DABC38054C8DA53DB711`. No existía una pantalla previa equivalente. Sin validación física de proyector, móvil, viaje de ida y vuelta ni aceptación del usuario.

### Resultados observados durante la corrección

| Entrada inicial | Comprobaciones correctas | Fallos finales | Avisos ObjectDB al salir, en instancias |
| --- | ---: | ---: | ---: |
| Retiro · DM | 16 | 0 | 8 |
| Playa · Jugador, después DM | 17 | 0 | 7 |
| Pecio · DM | 16 | 0 | 23 |

Las tres ejecuciones terminaron con código 0 tras corregir las incidencias de cada escenario. Se probaron búsqueda sin tilde, clic, textura, 38 PG, visibilidad, colisión, rechazo de punto ocupado, instantánea, Runara, búsqueda vacía y bloqueo del jugador. La playa se verificó antes del refuerzo de distancia para fichas recién reveladas. El Pecio se verificó tras condicionar la asignación de cámara a que el token tenga la propiedad. No se han probado individualmente las 37 definiciones ni los nueve destinos. Informes locales en `output/inicio-pnj-20261214/`.

Panel DM revisado en Forward+ a 1280 × 720 con la ventana de PNJ desplegada y Jugadores oculta. La búsqueda arpia muestra Arpía y el botón Colocar junto a ella. Captura local de DM en output/inicio-pnj-20261214/pnj-retiro.png, SHA-256 076B6E271067B4CAA85515A2FC88349127ED6879284AABD788AABF25190358BD.
