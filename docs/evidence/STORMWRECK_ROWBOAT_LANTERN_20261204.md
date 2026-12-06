# Farol colgante de la barca de Viajes 2D

Se revisó el farol de `retiro_rowboat_01` en la barca de P3 y R1. Se reutilizó el sprite original `rowboat_lantern.png` y se añadió en Godot un poste de madera con riostra, herrajes y una cadena articulada.

| Prioridad | Hallazgo | Corrección |
| --- | --- | --- |
| P2 | El farol se dibujaba dentro de la proa, fijo al casco. | El soporte se fija a la borda de proa y el farol cuelga hacia fuera. Al invertir el rumbo se refleja el soporte y se conserva la fase de oscilación. |
| P2 | El movimiento de la lámpara copiaba directamente el casco. | La cadena responde al cabeceo y a la aceleración de las olas con inercia y amortiguación. El muelle y el modo de efectos reducidos atenúan el movimiento. |
| P2 | La luz inundaba el casco y la tripulación con un tinte casi uniforme. | La luz y el halo siguen el cristal. La proa y el pasajero más cercano reciben más iluminación y el agua recoge un brillo ámbar fragmentado por las ondas. |

El cristal conserva su resolución original. La luz se enciende al oscurecer o con niebla densa y se atenúa al volver la luz del día. Criterios VA-10, VA-11 y VA-12.

## Evidencia

- 21 comprobaciones específicas en Godot 4.7.2 para la fijación, las dos direcciones, el balanceo en calma y temporal, la atenuación, el reflejo y el encendido. La suite del bote pasó otras 237.
- Tres pares Forward+ a 1600 × 900 con el mismo punto de ruta, fase de boga y encuadre. Se revisó la ida de día, la vuelta al anochecer y el temporal de R1. El montaje animado muestra el péndulo y su luz en la captura nativa. [Comparativa y grabación](../../output/rowboat-lantern-20261204/index.html).
- Pendiente la aceptación del usuario en la mesa física.
