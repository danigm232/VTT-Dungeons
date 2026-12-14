# Direcciones de los monstruos del Pecio

- **Agente** · Codex.
- **Rama** · `codex/pecio-monstruos-20261206`.
- **Criterios visuales** · REF-01 y VA-03, VA-07, VA-10 y VA-14.
- **Alcance** · Gul de C8, arpía de la cofa de C10 y refuerzo de C2.
- **Fuente y candidata** · Originales del mismo personaje y sus ciclos existentes, con adaptación ImageGen. Definiciones y procedencia por ID en el ámbito `pecio-monstruos-direcciones` de la biblioteca de personajes.
- **Estado** · Candidata aislada con catálogo revisado.
- **Verificación** · Godot 4.7.2 pasó 148 comprobaciones de las nuevas direcciones, más 149 de regresión del gul, 61 de virajes y aterrizaje y 90 del taller nativo. En Forward+ con MX350 pasaron 177 comprobaciones y se capturaron 14 pares de 1280 × 720 con cámara coincidente.
- **Límites** · Aceptación artística y prueba en mesa física pendientes. La barandilla de C10 y el mástil roto de C2 ocluyen parte del personaje desde algunos ángulos. La porra sigue pintada en el sprite y no tiene un anclaje modular independiente.
- **Mantenimiento Nivel A** · Revisión de diffs, recortes y duplicados. Copias de instalación separadas de los PNG fuente. Sin mediciones nuevas de rendimiento.
- **Mesa unificada** · Ensamblado de revisión con 19.209 archivos. La comprobación de los tres actores dentro del proyecto ensamblado pasó 148 de 148. En esa copia con caché, algunos modelos históricos avisaron de UID y se resolvieron por ruta de recurso.

## Repertorio direccional completo

El gul dispone de ocho direcciones dibujadas para reposo, marcha, carrera, acecho, giro, garras, mordisco, reacción al golpe, arrastre y caída. Las arpías de C10 y C2 comparten ocho direcciones de vuelo, canto, despegue, viraje y aterrizaje. El despegue reutiliza las poses de aterrizaje en orden inverso y enlaza con el vuelo al esprintar. Las dos arpías comparten el perfil y las texturas.

Godot 4.7.2 pasó 612 comprobaciones del taller, 559 de la mesa unificada y 756 en Forward+ con MX350. Las regresiones de direcciones, gul y aterrizaje pasaron 148, 149 y 61 comprobaciones. Se revisaron 98 pares de 1280 × 720 con cámara coincidente. La extracción registró 68 láminas y 544 fotogramas WebP sin pérdida. Ocupan 52,32 MiB frente a 75,74 MiB en PNG equivalente. Quedan la aceptación artística y la prueba en mesa física.

- **Catálogo revisado** · `pecio-monstruos-repertorio`, revisión `2b69457c196bb33eb2eda5bb86aae772aa56c0b7ae7c1a83637950149c05b8b7`.
- **Nivel A** · Revisión de diffs, auditoría de huellas y referencias, WebP reversible y regresión de movimiento y combate. Las dos arpías comparten el perfil para evitar duplicar texturas en memoria. El tamaño en disco no sustituye una medición de rendimiento.
- **P3** · La mesa unificada muestra avisos históricos de UID de modelos de cubierta. Godot carga esos recursos por ruta.
- **Entrega** · Rama aislada `codex/pecio-monstruos-20261206`.
