# Inmersión del remo en Viajes 2D

[Palada completa y comparativas en ruta](../../output/boat-oar-water/index.html)

| Prioridad | Objeto | Hallazgo | Corrección |
|---|---|---|---|
| P2 | Pala del remo activo | La punta cruzaba poco la superficie y la pala podía leerse como madera superpuesta al agua. | La tracción baja la pala y la recuperación la levanta. El material atenúa contraste y opacidad bajo la superficie. El mismo remo atraviesa los puntos registrados de mano y tolete. |
| P2 | Agua en el punto de contacto | Se emitían gotas durante buena parte de la palada, con poca diferencia entre entrada, tracción y salida. | La entrada levanta gotas y una onda. La tracción deja marcas cortas de espuma ancladas en el mar. La salida genera una onda menor y gotas de menor velocidad. |

El efecto se usa en P3 y R1. Se reutilizan las texturas originales de pala y partículas y el registro de agarre de los tres héroes. El sombreado local vive en `travel_oar_contact.gdshader`. La duración, tamaño y posición de espuma y ondas se resuelven en `travel_oar_water.gd`, con un máximo de 16 marcas. En efectos reducidos se conserva la inmersión de la pala. Criterios VA-07 y VA-15.

La suite específica superó 486 comprobaciones de las seis combinaciones de remero y rumbo, incluyendo profundidad, agarre, apoyo, entrada, salida y desvanecimiento de las marcas. También pasaron las 21 pruebas del farol, las 15 del Bloque 3 y las 40 del sistema de Viajes. Godot 4.7.2 Forward+ capturó P3 ida, P3 vuelta y R1 en temporal con igual cámara y fase por par. Queda la revisión en mesa física.
