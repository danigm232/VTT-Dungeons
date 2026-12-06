# Agarre y apoyo de los tres remeros en Viajes 2D

[Seis ciclos capturados en Godot y comparativas en ruta](../../output/boat-grip-recheck/index.html)

| Prioridad | Objeto | Hallazgo | Corrección |
|---|---|---|---|
| P2 | Remo activo | Los seis ciclos registran un agarre pintado por fotograma. El segundo remo usaba una proyección independiente del dibujo. | Un remo activo a través de la mano registrada y el tolete original del casco. El segundo queda guardado dentro de la barca. En reposo se recogen los dos. |
| P2 | Bancada | El pivote de pelvis servía para posicionar al pasajero, pero dejaba algunos cuerpos con una separación visible respecto a la madera. | Se registró el punto inferior de apoyo de los seis dibujos sentados y los seis ciclos de boga. El punto transformado coincide con la bancada al palear, al girar y al volver al reposo. |
| P3 | Candidatas de la mesa | Se comprobó qué casco y qué archivos leían las compilaciones ya preparadas. | Ambas contienen el casco de la corrección anterior y coinciden por hash con los 54 PNG y WebP usados en el ajuste. Los cambios nuevos entran por el ensamblado habitual de Viajes 2D. |

Registro de contacto en `prototypes/godot-travel/assets/art/rowboat-grips.json` y reproductor en `prototypes/godot-travel/core/travel_vehicle.gd`. Se reutilizan las definiciones `sw-mia-*`, `sw-mike-*` y `sw-maria-*` y sus texturas a resolución nativa del catálogo compartido. Referencias de lectura VA-03, VA-07 y VA-14.

La prueba específica comprueba 48 fases de boga y seis vistas de reposo. Verifica contacto con el píxel de la mano, apoyo sobre el dibujo, coincidencia con el tolete, escala, inmersión, efectos reducidos y retorno al reposo. El banco nativo muestra los tres héroes en ambos sentidos. La escena real se comprobó en P3 ida, P3 vuelta y R1 con temporal. Se conservan cámara, barco, avance y fase equivalentes por par. Los hashes de las capturas se registran en el informe. Pendiente la revisión física.
