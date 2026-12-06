# Barca de Viajes 2D · agarre, planos y línea de agua

[Comparativa interactiva y palada en Godot](../../output/rowboat-contact-20261204/index.html)

La candidata retoma la captura de P3 con Mike a popa, Mía al remo y Trinity a proa. La misma corrección se aplica a R1 mediante `TravelVehicle` y a ambas direcciones de viaje.

| Prioridad | Objeto | Hallazgo | Corrección y criterio |
|---|---|---|---|
| P2 | Tripulación y remos de `retiro_rowboat_01` | La caña cercana pasaba por delante de los pasajeros. El otro remo quedaba detrás del casco casi por completo. | Se abre la separación entre bancadas. En cada tolete se divide el dibujo de la misma caña para que la empuñadura quede tras los sprites de la tripulación y la pala en el lado correspondiente del casco. Se usa el contacto de la mano del fotograma activo. VA-03, VA-07 y VA-14. |
| P2 | Casco, estela y gotas | Gotas y estela seguían la rotación del casco. La palada podía parecer un trazo por encima del agua. | La superficie controla la parte sumergida del casco y la pala. La salpicadura sale del cruce de la pala con esa superficie. Estela, sombra de contacto y reflejo quedan en el plano del mar. VA-07 y VA-15, con REF-07 como referencia de lectura costera. |
| P2 | Dibujo del casco y los pasajeros | El material del bote volvía a multiplicar el color de la textura, oscureciendo las tablas y la ropa. | La rama de la barca usa el color original del sprite y la modulación de escena. Se conserva el tratamiento de luz diurna, nocturna y ambiental. VA-01 y VA-10. |
| P3 | Soporte del farol `FarolDeProa` | El pie del poste quedaba poco integrado en la madera y el farol apenas sobresalía de la proa. | El soporte queda más bajo, con dos abrazaderas remachadas y un brazo más saliente. La cadena, el cristal, la luz y el reflejo siguen el péndulo existente. VA-07 y VA-11. |

Se reutilizan los sprites nativos del casco, el remo, el farol y la tripulación. Los recursos propietarios son `prototypes/godot-travel/core/travel_vehicle.gd`, `core/travel_boat_lantern.gd`, `shaders/travel_oar_contact.gdshader` y `shaders/travel_actor_integration.gdshader`. La revisión no requiere añadir láminas ni cambiar los registros de mano ya existentes.

## Validación

- 364 comprobaciones de boga para tres posibles remeros y las dos direcciones. Incluyen continuidad de mano, tolete y pala, capas de la tripulación, escala, inmersión, efectos reducidos y vuelta al reposo.
- 21 pruebas del farol, 40 del sistema de Viajes, 15 del Bloque 3 y la verificación marítima Forward+ (8/8), todas superadas.
- Capturas Forward+ en P3 ida, P3 vuelta y R1 con temporal. Los pares mantienen cámara, posición, dirección y fase de boga. Se archivan el tamaño y SHA-256 de los originales.
- La revisión es local en Viajes 2D. La aceptación en partida física queda pendiente.
