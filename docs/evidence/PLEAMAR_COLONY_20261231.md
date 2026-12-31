# Pleamar · Colonia · 2026-12-31

Candidata de inspección local, sin promoción. Fuente de reglas consultada en privado, capítulo 2 B2–B5 y apéndice B de la aventura de la Isla de las Tempestades. La dirección artística parte de los originales de la campaña. Referencia HD-2D de Triangle Strategy para lectura de silueta y apoyo.

| ID | Anterior | Candidata a 10 FPS | Estado |
|---|---|---|---|
| sw-myconid-adult | base-v1 e idle, meld, healer | 5 vistas con reflejo, puñetazo, marcha, impacto, caída, unión e intervención de los cuidadores | Inspección |
| sw-myconid-sprout | base-v1 e idle, compost | 5 vistas con reflejo, mismas acciones básicas, transporte y recolección | Inspección |
| sw-sinensa | base-v1 e ill, recovered | 8 orientaciones, hojas izquierdas propias para reposo, marcha y golpe. Reacciones, enfermedad y despertar reutilizan vistas reflejadas | Inspección |
| mike, mia, maria | guard-se | toxin, reacción corta | Inspección |

Arte en campaigns/stormwreck-isle/public/art/characters/pleamar-colony-v1, originales preservados. Siete hojas en masters. Generación con scripts/bake-pleamar-fauna.mjs --colony. Propietarios de escena en prototypes/godot-retiro/scripts/pleamar/pleamar_npcs_builder.gd y pleamar_fauna_actions.gd. Fichas y resolución en combat_controller.gd y combat_rules.gd. Las cifras de alcance y daño se comprueban en scripts/test-pleamar-colony-definitions.gd. No se asigna una condición reglamentaria a la unión de B4.

Primera versión. Importación de 129 definiciones válida, seis avisos heredados de cuerpos aplanados. Godot 4.7.2 sin pantalla cargó 123 clips, 1978 fotogramas, 168 combinaciones en scripts/test-pleamar-fauna.gd --colony. scripts/test-pleamar-colony-roles.gd verificó 16 entradas y transición de despertar. Revisión de muestra en output/pleamar-fauna/colony.png y colonia.mp4, sin escala relativa de mesa.

P1 pendiente de prueba funcional en combate por instrucción del usuario. P2 pendientes de revisión integrada con cámara, inspector nativo, rendimiento y aceptación. Visibilidad, comprensión, aviso de auxilio, exposición solar y mañana siguiente quedan a criterio del DM. Sin cambios en guardados, datos reales o publicación.

## Integración del 31 de diciembre

La versión posterior sustituye el reparto manual anterior de auxilio, comprensión, exposición solar y despertar por automatizaciones en `pleamar_colony.gd`. La validación funcional sigue abierta. Los anillos y la consulta de estado son del DM. Se distingue la nube inicial de 3, 6 o 9 m del alcance de conversación de 9 m. La exposición refractada de B6 y el sol directo exterior se contabilizan por separado. La franja de luz de 06:00 a 18:00 y la recuperación a las 06:00 del día siguiente son convenciones de implementación por revisar.

La candidata de inspección de la colonia contiene 144 definiciones, 138 clips, 2068 fotogramas y 192 combinaciones direccionales comprobadas en Godot. Diez paletas adultas y diez de brotes, con cinco brotes colocados y cuatro poses de unión. El archivo `masters/union.png` procede del adulto original del proyecto mediante ImageGen. Los colores se aplican por material. No hay promoción automática al paquete de distribución.

### Trabajo pendiente

- **P1** Corregir la salida de Molen (42,23) y Kraz (47,24) hacia B4. La prueba `scripts/test-pleamar-colony-map.gd` dio dos fallos de ruta. Verificar primero el tipo de casilla de partida, la diferencia de altura y los pasos válidos junto al estanque. Conservar el resto de rutas y comprobar que no haya destinos ocupados ni atajos a través de paredes.
- **P1** Verificar la protección prioritaria de los brotes por Hipsiz y Rugoso ante los hongos violetas, el auxilio a 72 m, los turnos, la pausa del DM y el movimiento fuera de combate.
- **P1** Verificar telepatía y sus exclusiones, caducidad de una hora, cambios de mapa, guardado, restauración y privacidad. Comprobar la desventaja por sol, la muerte tras superar una hora directa, las interrupciones de exposición, el cambio de día y la recuperación de Sinensa.
- **P1** Probar las tiradas físicas de puñetazo, veneno, ataque múltiple, salvaciones sucesivas y sincronización del reloj. Las simulaciones de combate siguen aplazadas.
- **P2** Revisar las veinte variantes y las cuatro poses de unión en el inspector y con la cámara del mapa, ajustar efectos de esporas, comprobar mandos del DM, medir rendimiento y solicitar aceptación antes de promover.
- **P2** Retomar la [revisión de cargas](../governance/tasks/20261227-codex-cargas.md) y las comprobaciones físicas de Exploración que siguen abiertas en sus fichas.

### Integración técnica

Se conservaron los historiales de los tres worktrees. Cargas coincidía en sus 344 rutas con la base ya integrada. De los 28 conflictos de Revisión, diez coincidían con la base 2106cf63. En el resto se conservaron el reproductor de Cargas con su poste de acrobacias, el constructor con recursos de Revisión, la colocación con varias alturas, los ataques libres ampliados y la escena de Pleamar posterior a la fase 1. El árbol de la fusión 45292253 coincide con 603c5952. Comprobados once scripts de Retiro con Godot 4.7.2 y la sintaxis de los dos scripts de Node de construcción y animación. Sin partida real ni validación visual de mesa.
