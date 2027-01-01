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

## Actualización local de la colonia

Molen y Kraz empezaban sobre el lecho del estanque. Ahora parten de (41,23) y (48,24). El control de mapa con Godot 4.7.2 comprobó las siete rutas a B4 y la llegada a siete destinos distintos. El primer fallo de ruta descrito arriba queda corregido. Quedan por revisar cruces de trayectorias durante la marcha y bloqueos dinámicos.

La rutina de B2 alterna el cuidado del cultivo y el desplazamiento corto. Los brotes de B3 interrumpen la recogida al entrar la partida en la sala. En B4 se mantienen las cuatro posturas de unión al cambiar la actitud. Se ha conectado la protección de los brotes, el aviso por esporas, los cuidados con colmenilla rubí y la transición de actitud por los tres hongos y el cristal. Pendiente comprobar la secuencia completa en mesa.

Cinco hojas entregadas por el usuario en pleamar-colony-v1/masters, con las variantes spread, tend, ruby, rapport, pacify y protect. El generador scripts/bake-pleamar-fauna.mjs --colony conserva el material original. Pruebas de carga en scripts/test-pleamar-fauna.gd --colony y de recorrido en scripts/test-pleamar-colony-map.gd. Candidata sin promoción.
Ampliación de B3 y Sinensa con flee.png y sovereign.png. Se separan alarma y carrera. Sinensa recuperado escucha y emite esporas de comprensión o alucinógenas. Estas acciones nuevas usan cinco vistas y tres reflejos. Revisar la lateralidad de los adornos y los cambios de silueta antes de promover. El importador valida 199 definiciones.

## Pleamar · Lote de sprites revisado el 1 de enero de 2027

El lote pleamar-plates conserva 20 hojas de juego y 5 miniaturas históricas. Las nuevas 03 y 03b son dos adultos entrando en la unión. La recuperación de Sinensa mantiene su animación anterior. Cada clip direccional usa cinco poses y cinco variaciones de movimiento. Las vistas oeste son reflejos. El editor carga la candidata, sin promoción para distribución.

En la terraza de B2, Hipsiz parte de (41,16) y Rugoso de (49,16). El control de mapa verifica suelo firme, rutas de protección y siete llegadas a B4. Las partículas elementales se redujeron para despejar las siluetas. El vuelo usa el pivote de la especie. Craterel y Pleuro mantienen la postura sentada y los otros dos adultos conservan sus gestos de unión. El aviso visual a media hora de sol directo es una decisión de presentación. No añade una condición ni daño.

Pruebas locales con Godot 4.7.2, scripts/test-pleamar-plates.gd y scripts/test-pleamar-colony-map.gd. 1000 fotogramas, 160 combinaciones direccionales y cero fallos de rutas. Capturas de revisión en output/pleamar-fauna. Sin validación física en mesa.

### Recuperación del soberano y despegues

La nueva hoja sinensa-04 sustituye la transición temporal descrita arriba. Cinco direcciones y tres reflejos para la fase sentada, seguidas de la rodilla y la incorporación del ciclo anterior. Duración total de 2,1 segundos. Sin cambios en las reglas de campaña. scripts/review-pleamar-recovery.gd permite revisar B5. Las capturas locales sinensa-before y sinensa-after se conservan en output/pleamar-fauna junto a sinensa.html. Pruebas de interrupción, apoyo y recuperación en las ocho vistas, despegue de estirges desde el primer fotograma, regreso y despegue del draco. El mapa pasó tras inicializar los datos del posadero antes de preparar el controlador de fauna. El lote tiene 105 secuencias, 1050 fotogramas y 168 combinaciones de acción y orientación. Candidata local sin promoción.

### Serpiente, estirges y compañeros · Sprites de Pleamar

El paquete pleamar-embers contiene 22 clips de la serpiente y cinco por personaje. La serpiente tiene cinco vistas para mordisco, coletazo, retroceso y enfriamiento. Para desplazarse usa dos vistas extendidas y sus reflejos, manteniendo el movimiento anterior en las restantes. Los tres jugadores usan tres cuartos reflejables para los dos impactos, liberarse, retirar la estirge a otro y ayudar a levantarlo. Cada secuencia parte de cinco poses con movimiento secundario, diez fotogramas a 10 FPS de base.

Se mantiene la ficha de combate. snake-tail queda como evento visual disponible. La retirada y la ayuda requieren que la lógica emita el resultado correspondiente antes de llamar a assist_pose. El drenaje por sí solo no confirma una liberación. La prueba scripts/test-pleamar-embers.gd carga los 370 fotogramas y revisa sus hashes y transparencia. Galería local en output/pleamar-fauna/serpiente-rescate.html. No se ha simulado la partida ni auditado el sonido o los efectos de combate.

### 2027-01-01 · Sprites de fauna, grupo, agua y barca
Godot 4.7.2, scripts/test-pleamar-shores.gd con y sin --water. Carga aislada de 79 secuencias de combate y fauna y 135 de agua y barca, diez fotogramas por secuencia. scripts/preview-pleamar-shores.mjs comprueba las huellas y monta la galería con otros 96 recursos reutilizados. Trinity usa el identificador maria. La tanda de agua está importada como candidata. Pendientes los disparadores y apoyos en el mapa, simulaciones y auditoría tras terminar los sprites.

### 2027-01-01 · Tandas 3 y 4 propuestas para exploración y cuidados
La numeración se ha interpretado a partir de las interacciones disponibles. La tercera reúne 75 clips de Mike, Mía y Trinity en cinco vistas. Estudiar el suelo, buscar muestras, recoger el hongo, examinar el cristal y golpear. La cuarta reúne 45 clips de adulto, brote y Sinensa en cinco vistas. Atención, preparación y ofrecimiento, refugio, observación y celebración, recepción, alivio e incorporación. El remedio es una interpretación visual pendiente de revisión narrativa. No modifica ninguna regla ni requisito de recuperación.
Cada clip combina poses clave con movimiento secundario a 10 FPS. Candidatas locales en pleamar-cave y pleamar-care. Generar e importar cada ámbito por separado con scripts/bake-pleamar-shores.mjs y character-pipeline.mjs. Para la carga aislada usar scripts/test-pleamar-shores.gd con --cave o --care. Para la galería usar node scripts/preview-pleamar-shores.mjs --next. Pendientes los disparadores automáticos, las transiciones integradas y la revisión en juego tras completar los sprites.

### Prioridad del VTT · acción, resolución y presentación
Conexiones identificadas en código local, pendientes de prueba de partida. La presentación no concede acciones, cambia resultados ni modifica el inventario.

| Evento | Resultado que autoriza la pose | Recurso o decisión |
| --- | --- | --- |
| Buscar y Estudiar en combate | Evento basic resuelto | sample y study, con alternativa genérica |
| Hongo de corazón | Tirada superada o fallida | gather o sample respectivamente |
| Hongos marchitos y nido | Inspección resuelta | study |
| Cristales morados, cristal naranja, obsidiana | Examinar, romper o recoger respectivamente | mineral, fracture, sample |
| Ataque de fauna | Impacto con daño, objetivo en pie | combat_visuals y FaunaActions.react. El fallo tiene su propia rama |
| Estirge | Drenaje confirmado | drain. Pendiente definir enganche persistente, retirada propia y por aliado, coste y fin de estado antes de activar unhook y freeally |
| Serpiente | Mordisco disponible en la ficha local | fanghit. El catálogo local no ofrece snake-tail. Contrastar la ficha antes de habilitar una acción adicional |
| Ayudar y estabilizar | Resolución básica | No equiparar ayuda con liberación ni estabilización con volver a levantarse |
| Agua y colonia | Pendiente del controlador correspondiente | No añadir botones para secuencias de transición |

P1 resolver primero reglas y eventos de combate. P2 dibujar nuevas perspectivas solo donde falte lectura de una acción alcanzable. Simulación y auditoría aplazadas por el usuario.

### Combate táctico · previsión y oportunidad
La rueda conserva el dado físico y la confirmación. Al apuntar a una criatura en combate, combat_overlay consulta combat_rules.forecast en un contexto separado de declaración sin submit. La vista del proyector se excluye y el porcentaje requiere conocer la defensa. Daño base sin crítico, resistencias ni componente secundario. El coste mostrado de movimiento es el del terreno actual, sin prometer ruta. Los ataques de oportunidad comprueban alcance del arma y visibilidad antes de abandonar la zona.
Criterio local provisional de Pleamar en pleamar_npcs_builder.combat_sight para ataques a enemigos. Tres líneas horizontales contra ROCK_WALL. Dos obstruidas dan +2, tres bloquean. No se incluyen altura, objetos pequeños ni trazado de áreas.
Godot 4.7.2, scripts/test-tactical-forecast.gd, 21/21. 968 líneas horizontales despejadas y 3 bloqueadas en la prueba de dos casillas. Verificación técnica sin simulación de partida ni revisión visual. P1 pendiente integración de estirges. P2 comprobar tamaño de la tarjeta y controles táctiles en mesa.
