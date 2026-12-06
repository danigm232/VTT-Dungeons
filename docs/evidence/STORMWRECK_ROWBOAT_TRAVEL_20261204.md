# Auditoría visual de la barca de Viajes 2D

Se reprodujo la salida Retiro → Pleamar del encargo y se revisaron las dos rutas que usan `retiro_rowboat_01`. El casco de roble V3 y los sprites de los tres personajes son los originales del proyecto.

| Prioridad | Hallazgo | Corrección |
| --- | --- | --- |
| P2 | Un mínimo de escala aplicado al tamaño del lienzo agrandaba a Mía al comenzar a remar y acercaba la altura aparente de Trinity a la de Mike. | Las poses sentadas y de boga comparten la estatura del catálogo y la escala del mismo casco de 4,60 m. Se conservan los pivotes de pelvis por pose y rumbo. |
| P2 | La capa única del casco tapaba el interior y la tripulación parecía incrustada en la borda trasera. | El mismo dibujo sitúa el interior detrás de los pasajeros y la borda delantera delante. Se ajustó el apoyo a la bancada. |
| P2 | El remo seguía un arco independiente de la mano y las gotas salían de toda la manga, también durante la recuperación. | Se registraron 48 contactos de mano para las seis vistas de boga. El remo pasa por la mano y el tolete. Las gotas nacen donde la pala corta el agua durante la palada. |
| P3 | El reflejo tenía una segunda inversión vertical que lo hacía parecer una copia desplazada del casco. | Se ancla en la línea de flotación, con distorsión y opacidad más suave, también al cambiar de sentido. |

El casco V3 conserva sus 360 × 114 px nativos. Los PNG y WebP de los personajes conservan los píxeles fuente. El lienzo de viaje ajusta escala, oclusión, filtrado y contacto en Godot. Las coordenadas de las manos se registraron sobre los recursos del [manifiesto de boga](../../campaigns/stormwreck-isle/public/art/characters/rowing-v1/SOURCE_MANIFEST.json), con el [registro de contactos](../../prototypes/godot-travel/assets/art/rowboat-grips.json). Criterios VA-03, VA-10 y VA-14.

## Evidencia

- Godot 4.7.2 verificó 237 comprobaciones de lanchas en una copia aislada. La prueba cubre cada héroe como remero, ambos sentidos, la escala al alternar reposo y boga, el contacto sobre un píxel opaco de la mano, los toletes, la pala, la salpicadura y los efectos reducidos.
- Tres pares Forward+ a 1600 × 900 con el mismo encuadre, punto de ruta y fase de boga. La revisión de imagen cubre P3 de ida, P3 de vuelta al anochecer y R1 con niebla. [Comparativa interactiva y hashes](../../output/rowboat-visual-20261204/index.html).
- Las suites amplias dieron 39/40 y 13/15 tanto con el código anterior como con el corregido. Resultaron iguales las incidencias T40, B3-12 y B3-15 de interfaz LAN y revelado del draco. La comprobación marítima B3-14 pasó en ambas.
- Pendiente la aceptación del usuario en la mesa física.
