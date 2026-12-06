# Vuelo sostenido de Runara en ocho rumbos

El botón **Despegar con Runara** del DM enlaza el despegue con un aleteo continuo a 7 fps. Al girar la cámara, la vista se resuelve respecto a la orientación de Runara. El reloj del aleteo continúa aunque cambie la vista. El vuelo se mantiene sobre el punto de despegue. La acción **Reponer a Runara en el suelo** recupera su reposo dracónico.

El selector de encuadre que aparece durante el vuelo permite al DM elegir los ocho rumbos directamente. La opción **Cámara de mesa** recupera el encuadre anterior. El vuelo emplea la luz pintada de las texturas para que al girar la cámara sigan leyéndose las escamas y las alas. Al reponer a Runara vuelve la iluminación del reposo.

| Rumbo | Arte |
| --- | --- |
| N | Vista trasera dibujada |
| NE | Reflejo de la diagonal NO |
| E | Perfil derecho dibujado |
| SE | Diagonal frontal derecha dibujada |
| S | Vista frontal dibujada |
| SO | Reflejo de la diagonal SE |
| O | Reflejo del perfil E |
| NO | Diagonal trasera izquierda dibujada |

Hay 40 dibujos originales de producción y 64 posiciones reproducibles. Cada rumbo recorre ocho poses. Se conservaron los recortes RGB y alfa a escala nativa, con 322–397 px de alto por lienzo. Los tres reflejos reutilizan texturas y reflejan también el punto de anclaje. El centro del tronco sirve de referencia para alinear cada pose sin convertir los cambios en la extensión de las alas en cambios de escala. El aleteo parte del reposo dracónico y del último dibujo del despegue como referencias directas. Criterios VA-03, VA-10 y VA-14.

[Láminas originales, prompts y hashes](../../campaigns/stormwreck-isle/public/art/characters/runara-flight-v1/provenance.json) · [Pivotes y escala](../../prototypes/godot-retiro/characters/scopes/runara-flight.json).

## Auditoría

El validador de la biblioteca comprobó 556 definiciones, incluidas las ocho del vuelo, sin errores. La escena nativa Forward+ superó 300 comprobaciones del despegue, bucle, escala, giro, reflejos, iluminación y regreso al reposo. Se capturó la misma fase en ocho rumbos sobre el Retiro. En la vista frontal se corrigió el oscurecimiento causado por girar la normal del sprite junto con la cámara. La vista gráfica final mantiene reconocibles la cara, las escamas y las alas. La aceptación en mesa queda pendiente.

La prueba final sin pantalla pasó 311 comprobaciones, incluidas las ocho opciones del selector del DM y la recuperación del encuadre anterior. Se revisó el diff y se comprobó la inclusión de los 40 PNG en la selección de recursos de la Mesa unificada.
