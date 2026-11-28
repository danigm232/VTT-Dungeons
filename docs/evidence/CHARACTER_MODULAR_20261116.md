# Personajes modulares y pipeline permanente — 16/11/2026

## Corrección selectiva de cargas — 25/11/2026

Once definiciones `sw-*-loading-*-v6` y 88 fotogramas con identidad/equipo integrados, escala, pivote y excepciones declaradas. Importados y promovidos en el alcance central `loading-identities-v6` (tres personajes existentes + once animaciones), sin promover los recursos de trabajos paralelos. Revisión exacta `2a2750f073a575e1167a4c7b68341515867a42d5e936b9973c29475fe581d329`, con informe nativo y tres advertencias heredadas conservadas. Las láminas exploratorias descartadas no se instalan. [Evidencia, recursos, pruebas y aceptación pendiente](GODOT_SKILL_LOADING_20261114.md#corrección-selectiva-instalada--25112026).

Encargo autorizado: [texto completo del usuario](CHARACTER_MODULAR_REQUEST_20261116.md). Esta ficha mantiene evidencia y criterios locales; la prioridad global sigue en `ROADMAP_V1.md`.

## Estado actual del trabajo

### Oficios, carga y limpieza del Retiro — 25/11/2026

Once secuencias y 84 fotogramas WebP con anclajes de mano por fase. Hay ocho fotogramas para cada secuencia de marcha, carga y oficios, y seis para barrer y limpiar. Se conserva el material de origen por huella. [Integración, evidencia y vistas pendientes](RETIRO_RUTINAS_CARACTERISTICAS_20261125.md#herramientas-carga-y-limpieza).

### Lectura y pesca del Retiro — 25/11/2026

Dieciocho WebP sin pérdida incorporados al catálogo de inspección del Retiro. La lectura de Runara tiene dos poses sostenidas en cinco vistas, con pivote de pelvis, apoyo de sandalias y contacto de mano con el manuscrito de A4. Tarak y Blepp tienen cuatro poses laterales por habitante con el agarre de la caña medido en cada dibujo. Los PNG originales y sus huellas se conservan. [Recursos, pruebas y alcance por ángulo](RETIRO_RUTINAS_CARACTERISTICAS_20261125.md#acabado-de-la-lectura-y-la-pesca).

### Mantas para el descanso del Retiro — 24/11/2026

Once bustos nuevos de un fotograma con identidad y alfa revisados. Los WebP conservan los píxeles RGBA y las dos láminas PNG quedan registradas por huella. Kilnip usa seis fases del original archivado. El volumen de lana compartido limita el ancho y el largo al lecho y simula respiración en el pecho. **Corrección 25/11:** se amplía la red de rutas al petate occidental y la prueba headless pasa 159/159, incluido el acceso de Runara. **Pendiente:** repetir la prueba nativa tras el cambio; los registros nativos anteriores conservan el fallo, por lo que el `capture-register.json` y el informe final aún no se han generado. Se conserva la candidata sin afirmar su aprobación global.

### Reposo de Kilnip en hamaca — 24/11/2026

La definición `sw-kilnip-hammock-rest` añade ocho fases WebP a `rest_on_prop`. Las fases conservan el tamaño nativo, una tarjeta común y los puntos de cabeza y pies. Se reutiliza la malla de descanso y la alineación física de la hamaca. Queda abierta la revisión de esta solución con los demás residentes. [Registro con huellas e importación](../../output/retreat-hammock-20261124/capture-register.json).

### Gestos traseros del Retiro — 24/11/2026

Doce definiciones de animación con ocho fases por habitante. Los WebP verificados en RGBA se instalan junto a los demás recursos mediante el catálogo del Retiro. La extracción mantiene el punto de apoyo y declara la altura erguida de referencia, incluida la de Varnoth y Rix al inclinarse. El catálogo candidato y la galería conservan la procedencia y las huellas de originales y fotogramas. [Registro por recurso](../../output/retreat-gesture-views-20261124/capture-register.json).

### Marchas y rutinas del Retiro — 24/11/2026

Se añadieron 125 definiciones al catálogo candidato del Retiro. Son 24 ciclos de marcha de frente y espalda, cinco secuencias de trabajo y 96 poses de reposo o trabajo sostenidas. Las secuencias duran ocho fotogramas y las poses quedan identificadas como fijas. La extracción conserva el tamaño nativo de los píxeles y registra la altura de referencia, el apoyo y la huella del original. Se conservaron los diseños base. La inspección integrada sigue el rumbo del PNJ al cambiar de vista y mantiene las poses sin añadir equipo. [Registro por imagen y objeto](../../output/retreat-routines-20261124/capture-register.json).

### Habitantes del Retiro — 24/11/2026

El registro del Retiro usa las doce apariencias con reposo ya existentes. Se añadieron ocho clips de ocho fases para el saludo, estudio y meditación de Runara, herbolaria de Tarak, mantenimiento de Varnoth, taller de Myla y Laylee y ofrenda de Rix. El recorte registra las suelas, mantiene el PNG original por hash y conserva una vista pintada por gesto. Almacena poses, referencias y compatibilidades en `characters/definitions/animations/sw-*.json`. [Registro por recurso y capturas nativas](../../output/retreat-residents-20261124/index.html).

La siguiente entrega incorpora doce marchas de perfil y el perfil opuesto pintado de Varnoth, para conservar su prótesis derecha. Agga, Blepp, Kilnip y Tarak tienen cuatro gestos propios adicionales. Son 136 dibujos en 17 clips. Se comprobaron los originales, las siluetas recortadas, las fases, la escala y los apoyos. Se verificó la carga en escena de cada clip y se capturó la marcha de Runara y la preparación del guiso de Tarak. La candidata está instalada para inspección en el Retiro. Las marchas hacia la cámara y de espaldas siguen pendientes. [Comparativas y registro por recurso](../../output/retreat-life-20261124/index.html).

### Campamentos · postura tumbada con manta — 18/11/2026

Las definiciones `sw-mia-rest-on-bed`, `sw-mike-rest-on-bed` y `sw-maria-rest-on-bed` declaran el relieve proporcional y los acabados de la manta. Se reutilizan los PNG y la textura de lana ya instalada. Godot extrae el contorno al cargar la pose. El cuerpo visible recibe luz y admite el overlay de estado. La tela se ajusta al ancho y longitud útil del lecho con una malla y un material propios. [Capturas nativas y registro por recurso](../../output/stormwreck-bed-rest/volume/index.html).

El usuario observó geometría facetada y pérdida de identidad. La revisión reemplaza la superficie anterior por secciones cerradas con normales suaves. Las tres definiciones registran ojos, nariz, mandíbula e inclinación sobre sus originales. La malla conserva el dibujo en el centro de la cara y envuelve los laterales con mayor densidad de textura. La muestra de perfil de Trinity motivó extender la curva de la barbilla y ajustar el muestreo del cabello antes de revisar el conjunto. Aplicación de VA-03/10/13 y REF-01/03 al contraste de rasgos, los apoyos y el giro. [Revisión del busto, comparativas y registro por ID](../../output/stormwreck-bed-rest/sculpt/index.html). Candidata local para el reposo en cama y petate. La aceptación artística corresponde al usuario.

Godot Forward+ con D3D12 completó 399 comprobaciones, incluidas 72 vistas nuevas y 12 capturas de la versión anterior en el mismo encuadre. La prueba en modo sin pantalla completó 315 comprobaciones y el pipeline 27 pruebas. Se probaron el botón contextual, el apoyo de la pose, la rotación, la escarcha y la liberación del lecho para los tres actores. Los primeros planos son ampliaciones de inspección. Parte de la órbita de A1 recorta la roca para exponer la cama.

### Estudio cinético y contrato para overlays — 18/11/2026

Encargo posterior: estudiar todos los miembros del catálogo de Stormwreck, elegir movimientos según anatomía/función y admitir seis fotogramas como mínimo, ocho como objetivo y más si mejora la acción. Se revisan las tres fichas de jugador con render de página completa y el PDF de la aventura, se ejecuta un inventario de perfiles con Godot y se deja una [matriz de producción por ID](../design/STORMWRECK_MOTION_MATRIX_20261118.md) y un [catálogo navegable](../../output/stormwreck-motion-20261118/index.html).

**Implementado en herramientas de producción:** contrato `characters/motion-contracts/stormwreck-isle.json`, 37 apariencias / 24 perfiles cinéticos, ciclos necesarios/contextuales, velocidades de referencia, inmunidades y excepciones de Myla/Runara. `scripts/lib/character-motion.mjs` y el validador admiten seis fases distintas para Stormwreck y detectan vuelo/excavación incompatibles; una capacidad concedida debe declarar fuente. Las imágenes duplicadas no cumplen el mínimo. Se conservan los contratos de ocho fotogramas y la política general de otras campañas. **26 pruebas actuales del pipeline superadas**, informe TAP en `output/stormwreck-motion-20261118/pipeline-tests.tap`.

**Inventario ejecutado:** ocho apariencias con locomoción registrada y 29 con reposo en la candidata nativa instalada. El recuento técnico de direcciones puede incluir reutilización/espejos y no acredita su corrección artística. Los originales del gul y otros recursos siguen disponibles para reutilizar. 75 entradas de pendiente distinguen locomoción ausente, correcciones anatómicas por fotograma sin revisar y anclajes concretos por preparar; no son 75 fallos visuales reproducidos.

**Preparación de estados:** identidad del fotograma, alfa/zonas, pivote y estatura de referencia, anclajes visibles/ocultos, contactos, capas delanteras/traseras y respuestas a condiciones definidas en el contrato. Hongo: cuatro tentáculos; Varnoth: prótesis derecha; cuadrúpedos/dragones: apoyo explícito donde falta. No se fabricaron coordenadas aproximadas, máscaras o nuevos overlays para declarar este ajuste terminado. Material, pose y restricciones mecánicas se mantienen separados.

**Alcance técnico:** no se importa/reinstala una nueva candidata gráfica. El inventario está ligado al registro instalado `89c0a6ed…`; la política fuente nueva tiene su propia revisión en `output/stormwreck-motion-20261118/pipeline-validation.json`. Las pruebas previas de 296 renders acreditan su revisión, no una importación futura. Arte, reglas, mapas, D8 y producción de vestimenta conservados; aceptación visual de movimientos/overlays aún separada.

Prueba adicional del reproductor: secuencia de seis fases, avance y cierre del bucle a 7 fps, con fixture temporal en memoria y sin importar arte. Primer intento fallido por aplicar el perfil antes de `_ready`; se corrigió la inicialización de la prueba y se conservó el log fallido, sin contabilizarlo como éxito ni cambiar código nativo. Verificación por hash: los 296 fotogramas anteriores permanecen intactos. Resumen de cierre en `output/stormwreck-motion-20261118/verification.json`.

### Reanudación enfocada a Stormwreck — 17/11/2026

El usuario cambia el foco a **Mía, Mike, Trinity/María y los PNJ/monstruos de Stormwreck**; D8 queda aplazado. Pide primero todas las bases faltantes y un ciclo de reposo de **ocho fotogramas consecutivos**, manteniendo una vista. Aprueba la [muestra animada de Runara](../../output/stormwreck-characters-20261117/preview/index.html) con «perfecto, continua». Esta aceptación no aprueba por extensión los demás cuerpos, estados o equipo.

La candidata reúne **37 ciclos y 296 PNG distintos**: 28 bases nuevas de aventura, gul, tres jugadores y cinco ciclos reutilizados de cuatro zombis y arpía. Los 15 micónidos secundarios conservan nombres y comparten el adulto o brote correspondiente; las dos arpías conservan su apariencia/variantes existentes. Fuente canónica: PDF local de 64 páginas, SHA-256 `26a700407a3878f27428755e40fdb8d8a933a9bbd2aeaa9461e33fc6fae2fc69`, extracción y páginas registradas en `output/stormwreck-characters-20261117/`. Las alturas individuales nuevas son estimaciones de presentación, no números canónicos inventados. Runara humana y dragona son formas de la misma identidad.

Se corrigieron el ojo izquierdo y la prótesis derecha de Varnoth, fondos/halos de varios cuerpos, ropa copiada por error en los dragones y márgenes del gul. Los originales y propuestas descartadas permanecen separados de los derivados. La inspección de apoyo detectó deriva lateral en los ciclos reutilizados y un píxel vertical en arpía; se corrigieron con registro por traslación y un recorte común, sin repintar ni cambiar proporciones. Las pruebas nativas también detectaron píxeles de alfa débil bajo tres criaturas opacas; su limpieza y revalidación están registradas por archivo.

Entregables y trazabilidad: [visor de los 37 reposos](../../output/stormwreck-characters-20261117/index.html), [registro de cambios por recurso, VA y aceptación](../../output/stormwreck-characters-20261117/art-change-register.json), [estado detallado de revisión](../../output/stormwreck-characters-20261117/REVIEW_STATUS.md), `loop-exports.json`, informes `imports/*.json`, `*-support-registration.json` y `*-alpha-matte.json`. Producción pintada con la herramienta integrada de imágenes; recorte, registro y exportación deterministas. No se usó otra API de generación ni se fabricaron prendas intercambiables.

Código del hito: importador `scripts/import-stormwreck-idle.py`, fuente de registro/visor en `prototypes/godot-shared/characters/`, filtro `stormwreck_roster.gd`, captura y prueba del animador `capture_stormwreck.gd`, exportación de GIF y galería con el comparador compartido. `scripts/godot-tools/REVISAR-REPOSOS-STORMWRECK.cmd` abre la inspección nativa filtrada. Los jugadores y monstruos ya existentes reciben los ciclos mediante el registro central; los PNJ nuevos quedan registrados para su inspección/uso futuro, sin inventar apariciones ni mover el escenario. La apertura automática de archivos `file:` en el navegador fue bloqueada por su política; la galería puede abrirse manualmente y sus rutas/controles se auditan por archivo.

**Cierre técnico del hito:** revisión `89c0a6ede6aca458e98330f8a8e52391d1ba1dd89f409ca9a43d00a75379184f`, 37 ciclos / 296 renders distintos / cero fallos, ocho fases y vuelta a cero con el animador real, apoyo verificado. Tanda completa reejecutada después de la última corrección; la revisión `0faa5110…` es histórica. 14 pruebas del pipeline reejecutadas y superadas, registradas en `pipeline-tests-current.json`. Servicio de apariencia: diez actores con aplicación inmediata del ciclo, cuerpo correcto y conservación de posición/estatura/movimiento; zombis, arpía y dos PNJ nuevos también conservan la fase al alternar reposo normal y de combate. Se sustituyen los alias de la fila antigua por el ciclo registrado y se evita reiniciar una animación idéntica. Taller: 37 apariencias, seis selecciones, control de las ocho fases y limitación honesta de direcciones. Render, servicio y taller ejecutados en Pecio; biblioteca de la misma revisión instalada en Pecio, Retiro y campamentos. Ocho pares comparables nativos con capturas congeladas, superposición, teclado y ampliación. Las tentativas fallidas y correcciones constan en `REVIEW_STATUS.md`; no se contabilizan como pruebas positivas.

**Límites de este hito:** una vista base por ciclo nuevo; conserva las demás direcciones/acciones existentes. Revisión artística del resto, nuevas direcciones, ataques/interacciones adicionales, colocación de futuros PNJ, estados/overlays, red y dispositivos físicos siguen separados. La validación vigente se registra en `pipeline-validation.json` y `native/idle-verified.json`; no trasladar a ella los contadores históricos del apartado siguiente. Candidata instalada en Pecio, Retiro y campamentos; sin despliegue web ni promoción global, porque el encargo de overlays/equipo conserva sus pendientes.

**Histórico del corte anterior, 16/11: el acabado de estados y sujeciones no estaba conseguido.** La creación y el ajuste de prendas/equipo quedan **aplazados por instrucción posterior expresa**. Las pruebas de vestimenta ya generadas se conservan, con `productionEnabled=false`, fuera del equipo disponible en partida. No se sigue la propuesta inicial de cerrar ahora el piloto de vestimenta.

[Galería de las capturas reales y resumen por fases](../../output/npc-sprites-20261115/modular-progress-20261116/index.html). Contiene 72 muestras de estados y sujeciones sobre Mike, Anteros y la vaca; permite alternar sin efecto/con efecto en el mismo rectángulo, ampliar y revisar los originales. No son capturas de una campaña ni una comparación entre versiones. Los originales, SHA-256, cámara y estado constan en `originals.json` dentro de la galería.

### Qué está hecho y qué acredita

| Fases | Implementación real | Evidencia y límite |
| --- | --- | --- |
| 1 | Inventario ejecutado: 5.898 imágenes relacionadas, 562 archivos de código relacionados, 37 atlas y 2.368 fotogramas. | `output/character-modular-20261116/repository-audit.json`; clasificación por fuente/familia. La inspección artística exhaustiva de cada imagen no está cerrada. La primera auditoría se conserva como `repository-audit-initial.json`. |
| 2 | Seis perfiles anatómicos, anclajes relativos, correcciones por fotograma y componente visual separado de física/reglas. Once adaptadores conservan sprites existentes. | Código en `prototypes/godot-shared/characters/`. Los puntos de plantilla siguen siendo semillas; no certifican ajuste de todas las extremidades en cada pose. |
| 3–4 | 17 tratamientos corporales sobre el alfa del fotograma y seis sujeciones procedurales. Intensidad, retirada y causa de restricción separadas de la condición mecánica. | Capturas nativas de tres pilotos. **Sin aceptación artística:** veneno demasiado dependiente del contorno; piedra poco convincente; raíces parecidas a cuerdas; redes y agarres necesitan mejor forma, lectura y ajuste. |
| 5 | Prototipos anteriores conservados sin habilitarlos en partida. | **Aplazada por el usuario.** No presentar la ropa como entrega ni continuar generando prendas ahora. |
| 6–7 | Definiciones, plantillas, borradores, importación, validación, visor nativo y arrastre de anclajes. Regla permanente añadida a `AGENTS.md`. | 14 pruebas de validación superadas. Visor ejecutado con tres pilotos y prueba de arrastre. Menú del editor creado, pendiente de comprobar su manejo completo. No se ha ejecutado CI remoto. |
| 8–9 | Adaptadores de Mike, Anteros, vaca, Trinity/María, Silverfarben, Mía, cuatro zombis y arpía. Variante de muestra `mike-arcane-patina`, reutilizando cuerpo y material, sin ropa nueva ni regla nueva. Guardado/restauración locales conectados. | Retiro y campamentos: 21 comprobaciones de integración sin fallos cada uno en la revisión actual. No equivale a migración artística completa de toda la biblioteca. |
| 10 | Lectura nativa y comprobación de imágenes/scripts; pruebas de oclusión/cámara y transporte de apariencia. Caché de geometría para evitar reconstrucciones con una pose sin cambios. | Revisión actual: 4.951 comprobaciones nativas, cero errores; 2.368 fotogramas decodificados. Ejecuciones anteriores: 348 comprobaciones del componente; 152 del contrato gráfico; 28 de integración con HTTP real por localhost. Se conservan sus revisiones, sin trasladar automáticamente sus resultados a una candidata nueva. |
| 11 | Aceptación pendiente. | No se ha promovido esta candidata a biblioteca revisada. No se declara calidad final ni cierre de todo el encargo. |

Revisión histórica estructural y del decodificador del 16/11: `890cc67054e68685c279bbe50a2bac5c5d71bd61174819c05ffb38c25f8e832a`. Los informes de integración de Retiro y campamentos de esa tanda coinciden con ella. El informe de HTTP de Pecio pertenece a `48c65d5f88f5b6f358f9865d7fed90b818b91e5a5866b4dda001da933321a47f`; acredita esa ejecución, no una repetición sobre la candidata de reposos del 17/11.

La medición del banco aislado con 12 miniaturas, veneno y raíces pasó de 34,436 a 16,676 ms de mediana después de reutilizar geometría de poses sin cambios; el percentil 95 final fue 28,367 ms. Límite de 60 FPS, 1280×720, Forward+, MX350, cero SubViewport por personaje. Son mediciones de desarrollo de revisiones anteriores, **no un presupuesto acreditado del mapa completo ni de una versión final**. Fuentes: `performance-first.json` y `performance.json` en la carpeta de evidencia.

### Registro inicial, conservado como histórico

La captura inicial de Mike con casco cónico y placas rectangulares quedó rechazada. La geometría de esa captura es una candidata visual fallida, no la entrega de la fase 5. Se conserva como evidencia del fallo. La instrucción posterior aplaza la vestimenta. El usuario pide informar por fase y justificar cada cierre con evidencia real.

En implementación. El usuario **rechaza las tres opciones anteriores de overlays**: carecen de personalidad, contraste y anclaje correcto al fotograma. No se arrastra una aceptación artística anterior ni se presenta su batería técnica como aceptación del nuevo sistema.

Auditoría automatizada ejecutada sobre las campañas fuente, los tres proyectos Godot actuales, módulos compartidos y herramientas: 5.874 archivos gráficos relacionados, 251 archivos de código relacionados, 37 atlas / 2.368 fotogramas y 1.293 grupos de archivos con SHA-256 idéntico. Esos grupos incluyen copias instaladas deliberadas; no son automáticamente desperdicio eliminable. Inventario: `output/character-modular-20261116/repository-audit.json`, `asset-inventory.json`, `animation-inventory.json`, `classification.json`. Los encabezados de imágenes y los hashes no prueban transparencia real de píxel, calidad o anatomía; las verificaciones del decodificador y visuales deben acreditarse por separado.

Fuentes actuales: `prototypes/godot-shared/sprites`, `inventory`, `combat`, `character_sheet`; reproductores propios de Pecio/Retiro/campamentos. Godot 4.7.2 Forward+, Sprite3D, cámara relativa y atlas actuales se conservan. La mochila ya prepara sacar/guardar y antorcha; se extenderá su puente de equipo. El guardado de combate es local. El TCP/HTTP nativo actual transporta pantallas de carga, no una partida multijugador completa.

## Hallazgos que guían la implementación

- Los overlays actuales son billboards independientes con proporciones de cuerpo; no siguen realmente cada píxel del sprite en movimiento. Se sustituyen por máscaras de silueta sincronizadas y elementos físicos ligados a anclajes por fotograma.
- La ropa, armamento y algunos accesorios ya están pintados en los cuerpos. Cada ranura debe declarar si está incorporada. Reemplazarla sin máscara o base revisada será un error bloqueante, no una capa aproximada encima.
- Las anatomías iniciales corresponden a recursos reales: humanoide alto, pequeño, enano, alado, cuadrúpedo y planta. No se imponen manos a vacas/plantas.
- Primera muestra: Mike, Anteros y la vaca de Margaret. Se conservan sus originales. La vaca empieza con sus poses de reposo existentes; los cuatro pasos históricos no se presentan como una animación nueva de ocho fases.
- Variante de prueba del pipeline: Mike viajero, usando el cuerpo actual y objetos compatibles de espalda/cintura. No crea un personaje de combate nuevo ni concede inventario.
- Los CapsuleShape de las escenas son subrecursos compartidos y cada token cambia su altura; se debe aislar la forma por instancia y verificar que cambiar un personaje no modifique la colisión de otro.
- La sincronización visual debe extender el transporte existente o el modelo real encontrado, conservando la distinción con la autoridad/guardados web. No se declarará conectada una partida completa por replicar apariencia.

## Construcción iniciada

Definiciones de datos creadas antes de producir los recursos nuevos en `prototypes/godot-shared/characters/`: seis anatomías, tres personajes piloto, una variante, seis objetos equipables, seis overlays corporales, seis restricciones físicas y plantillas. Los anclajes de plantilla son semillas editables, no puntos anatómicos ya aprobados. CLI de validación/importación en `scripts/character-pipeline.mjs`; todavía se deben ejecutar las pruebas negativas, el decodificador nativo y el recorrido visual/integrado para acreditarlo.

No hay aún aceptación de la arquitectura completa, del equipo, de los nuevos efectos ni del pipeline. Esta sección se actualizará con ejecuciones, capturas, costes y límites efectivos; no se cerrará por existir los archivos.
