# Audio del Pecio Rosa de los Vientos · 06/12/2026

## Integración

| Uso | Antes | Candidata |
| --- | --- | --- |
| Entrada al Pecio y mezcla «Pecio · Cubierta» | Oleaje del preset de barco | Grabación de mar en bucle, con el viento, la madera y el control meteorológico del mezclador presente. |
| Mezcla «Pecio · Bodega» | Elección individual de pistas | Goteo y aire grave con madera baja. El DM selecciona la mezcla al bajar y vuelve a Cubierta al salir. |
| Botonera de la escena | Señales generales | Golpe de ola, chillido de arpía, gruñido de gul y dos voces de zombi ahogado. Se conservan en la biblioteca los efectos anteriores. |
| Combate confirmado | Gemido común de zombi y golpe genérico para ataques físicos de arpía y gul | Chillido en las garras de arpía, rugido corto en garras y mordisco del gul, quejido y mordisco diferenciados en el zombi. El canto cautivador y la porra conservan sus señales. |

El director de la Mesa Godot usa las pistas y la botonera existentes del DM, incluido el mando móvil autenticado. El combate nativo reutiliza la cola de presentación y el control de silencio. Los dos usos leen los mismos recursos del Pecio. La bodega es un preset manual para que el ambiente siga el encuadre que el DM decide presentar.

## Fuentes y edición

Licencias individuales verificadas el 06/12/2026. Destino común: [prototypes/godot-pecio/assets/audio/pecio](../../prototypes/godot-pecio/assets/audio/pecio). Los originales descargados se conservan en el área local de preparación. Los siete derivados ocupan **2.000.517 bytes**, en Ogg/Vorbis a 44,1 kHz.

| Derivado | Fuente y licencia | Edición | Duración · pico de muestra decodificado |
| --- | --- | --- | --- |
| breakers.ogg | Rmutt, [oceanwaves-1.wav](https://freesound.org/people/Rmutt/sounds/145213/), [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Archivo público de escucha HQ. | Filtro de graves y agudos, recorte, cierre circular cruzado de 2 s y ajuste de nivel. Estéreo. | 52,900 s · −8,6 dBFS |
| hold.ogg | JaggedStone, [Loopable Dungeon Ambience](https://opengameart.org/content/loopable-dungeon-ambience), CC0 1.0, dungeon_ambient_1.ogg. | Filtrado y nivel. Conserva la duración del bucle. Estéreo. | 94,310 s · −12,2 dBFS |
| wave-splash.ogg | transitking, edición de qubodup, [Water Waves](https://opengameart.org/content/water-waves), CC0 1.0, wave_02_cc0-11505__transitking__wavesound.flac. | Filtrado, fundidos cortos y nivel. Estéreo. | 3,247 s · −10,3 dBFS |
| harpy-screech.ogg | AntumDeluge, [Bat Screeches](https://opengameart.org/content/bat-screeches), CC0 1.0, bat_02.ogg. Grabación de [polymorpheva](https://freesound.org/people/polymorpheva/sounds/104205/), CC0 1.0. | Bajada de tono, filtrado, fundidos y nivel. Mono. | 2,032 s · −8,7 dBFS |
| zombie-moaning.ogg | saturn91, [Zomby sfx pack](https://opengameart.org/content/zomby-sfx-pack), CC0 1.0, 01_zombey.mp3. | Bajada leve de tono, filtrado, fundidos y nivel. Mono. | 1,136 s · −7,5 dBFS |
| zombie-bite.ogg | saturn91, [Zomby sfx pack](https://opengameart.org/content/zomby-sfx-pack), CC0 1.0, 06_zombey.mp3. | Bajada de tono, filtrado, fundidos y nivel. Mono. | 1,458 s · −7,8 dBFS |
| ghoul-snarl.ogg | [StarNinjas](https://opengameart.org/users/starninjas), [16 Monster Growls](https://opengameart.org/content/16-monster-growls), CC0 1.0, monster.7.ogg. | Bajada de tono, filtrado, fundidos y nivel. Mono. | 1,540 s · −8,5 dBFS |

Se descartó Beach Ocean Waves (jasinski/qubodup, CC0) para el bucle principal por sus tomas breves y las voces documentadas de la grabación. Se seleccionó una toma continua de Rmutt. Se reutilizaron el clima, los crujidos y el canto existentes. La edición usó FFmpeg como herramienta local y el juego usa su decodificador Godot.

## Validación

Todos los archivos se decodificaron con FFmpeg para medir duración y pico. La escucha física con los altavoces de mesa y la voz del DM queda pendiente (P3).

- Director de audio aislado en Godot 4.7.2, **23/23**. Decodificación, dos bucles, cambio de mezcla y cinco efectos.
- Mesa Godot ensamblada con 19.830 archivos. Importación completa sin errores. Integración del mando por HTTP en loopback, **51/51**, con Retiro → Campamentos → Pecio, mezcla inicial de cubierta, cambio a bodega y vuelta, y los cinco nuevos disparos autenticados.
- Regresión de PNJ en el Pecio de la candidata, **110/110**, incluidos el encaminamiento y la decodificación de canto, chillido, zombi y gul.
- P3 · Godot informó 39 objetos pendientes al cierre de la prueba de mesa. La base ya registra el mismo aviso al cierre en pruebas de mesa previas, incluido un recorrido con 39 objetos. Director aislado y regresión de PNJ terminaron sin ese aviso. Quedan la escucha física y las mediciones de rendimiento sostenido.
