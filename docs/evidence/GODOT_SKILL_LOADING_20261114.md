# Microescenas nativas de Godot · implementación del 14/11/2026

## Apoyo de los pies en Perspicacia · 07/12/2026

El catálogo V7 de la Mesa reproduce la captura con la pose 69 de Mía y la pose 521 del viajero. En ese encuadre de 1280 × 720, la suela trasera de Mía quedaba unos 4 píxeles por encima del borde de la piedra. La escena desplaza a ambos personajes 8 unidades de su plano hacia dentro del suelo y coloca las sombras de las poses de pie a partir de las dos suelas medidas en el alfa. El cambio conserva los sprites y sus secuencias.

El ajuste se instala en los tres prototipos. `ground_contacts.json` registra los 32 recortes usados en las poses de pie de Perspicacia. `test_loading.gd` comprueba sus regiones y que los apoyos queden dentro del suelo. Se reprodujo el mismo fotograma de Mía antes y después en Godot Forward+.


## Visor de animaciones fotograma a fotograma · 28/11/2026

[Visor de animaciones](../../scripts/godot-tools/REVISAR-ANIMACIONES-GODOT.cmd). Usa las escenas y texturas instaladas en el Pecio. Incluye ambiente, éxito y fallo para cada protagonista, variantes de Percepción, tres velocidades, línea temporal, avance y retroceso a pasos de 1/60 s, salto entre dibujos del protagonista, ampliación y arrastre. Abre en Medicina con Mike y la tirada de éxito seleccionada.

Verificados 162 recorridos, las ocho poses corregidas de Medicina, los pasos individuales, reproducción, teclado, línea temporal y ampliación. En Godot Forward+ se comparó un mismo instante de Medicina antes y después de buscar hacia atrás con resultado de píxeles idéntico.


## Anatomía de Mike en Medicina · 27/11/2026

La revisión anterior pasó por alto la bota duplicada. En una pasada visual separada, los 712 recortes del atlas se examinaron en cuadrículas de ocho columnas y los ocho dibujos de Medicina de Mike se revisaron a resolución original y con ampliación del borde de la túnica y las botas. En estos ocho se confirmó el mismo error de silueta. No se confirmó un defecto equivalente en otros dibujos.

| ID | Propietario y entrada | Antes → revisión | Aceptación |
| --- | --- | --- | --- |
| LA-01 · Mike en Medicina | `sw-mike-loading-medicine-v6`, índices 664–671 de `loading/art/atlas-7.webp` | Tres botas, con una pierna duplicada bajo el lateral izquierdo de la túnica → dos piernas conservadas tras una eliminación localizada del alfa. Misma pose, paciente, taburete, gestos, escala y recorte. | VA-10 y VA-13 · identidad canónica de Mike · revisión nativa interna, aceptación del usuario pendiente |

Los ocho originales se conservan con su hash. La definición enlaza los nuevos derivados y declara el rectángulo de retoque de cada pose. Se usó una [guía de edición integrada](captures/loading-anatomy-20261127/medicine-edit-guide.png) para trazar la eliminación localizada sobre los originales. El empaquetado copia únicamente la reducción de alfa a cada región validada, verifica el WebP sin pérdida y vuelve a medir las sombras de esos ocho apoyos. Quedan intactos los otros 704 recortes y todas las selecciones, trayectorias y duraciones. Las [ocho comparativas en Godot Forward+](../../output/loading-anatomy-20261127/index.html) usan la misma cámara, pose e instante y enlazan las capturas con sus hashes.

Los tres proyectos importaron los ocho recortes revisados y superaron 186 comprobaciones de carga cada uno. En las 16 capturas equivalentes, la diferencia visible se limita a la pierna retirada y su sombra. El visor de comparativas se comprobó con clic, teclado, encuadre estable y ampliación.

El alcance `loading-anatomy-20261127` registra el personaje y la animación corregida. Los scripts `retouch-mike-medicine.mjs` y `patch-godot-loading-anatomy.py` reproducen el retoque a partir de los dibujos originales. El primer script genera los derivados locales; el segundo construye una candidata a partir del atlas de identidad v6 y requiere la revisión del alcance para instalarla.


## Apoyos y fotogramas · 27/11/2026

La auditoría de la candidata actual incluye 712 recortes del atlas y las 54 combinaciones de habilidad y héroe en el reproductor nativo. Las capturas abarcan tres momentos de ambiente, preparación, acción de éxito y fallo, los dos desenlaces de cada combinación y variantes de Percepción. El álbum reúne 1.154 muestras equivalentes por versión y 108 desenlaces de la candidata, con cámara Forward+ de 1280 × 720. Los recortes de la galería son vistas reducidas de esas mismas capturas. La revisión se hizo por fotograma de atlas y por muestras de la secuencia en ejecución.

| ID | Propietario | Antes → candidata | Criterio |
| --- | --- | --- | --- |
| LC-01 · Acrobacias y Atletismo | `loading_stage.gd`, `_motion` | La preparación interpolaba hacia una posición aérea de mitad del recorrido → se mezcla con la primera clave de la acción. El salto empieza al iniciar la acción. | VA-13/15 · apoyo coherente con el escenario |
| LC-02 · Medicina, Juego de manos y Persuasión | `loading_stage.gd`, `ground_contacts.json` | Sombra secundaria a 60 unidades fijas del héroe → medición de ambos apoyos en 88 fotogramas emparejados. En Medicina la pareja se asienta 4 unidades dentro del plano para que lleguen las patas traseras del taburete. | VA-10/11, REF-01/08 · identidad y contacto |
| LC-03 · Trato con animales e Interpretación | `loading_stage.gd`, `ground_contacts.json` | Sombra única y genérica → apoyos de cascos en 12 fotogramas y sombra a lo ancho del grupo de espectadores. | VA-10/11, REF-01 · sombras ancladas |
| LC-04 · Persuasión e Investigación | `loading_stage.gd`, `prop_position` | Mesa y mecanismo con el borde delantero en y=202, patas traseras por encima de la piedra → y=220 y y=216, respectivamente, con sombra desplazada y espacio debajo para el texto. | VA-07/10/11, REF-08 · perspectiva y contacto |
| LC-05 · Percepción | `loading_stage.gd`, `_draw_prop` | Los héroes invitados ignoraban la opacidad declarada → se respeta el fundido del visitante al descubrirlo y al escapar. | VA-10 · continuidad y oclusión |

El arte, las selecciones de fotogramas y los atlas mantienen sus archivos originales. Los defectos reproducidos se corrigieron en colocación, sombras o tiempos. La medición usa el canal alfa del atlas RGBA, guarda región y dos apoyos individuales por índice, y comprueba que los tres proyectos tengan el mismo catálogo y páginas antes de copiarse. Se reprodujo con `scripts/measure-godot-loading-contacts.py --install`. El render utiliza una sombra de reserva si una región se reempaqueta. Esta intervención no crea ni promociona definiciones de recursos.

En el material histórico aún se aprecia que el público invierte su orden al pasar a los aplausos. Es un cambio de orientación de la lámina conjunta, por lo que queda señalado como transición de grupo y no como fotograma aislado para reemplazar.

[Galería, ocho comparativas de encuadre equivalente y manifiesto](../../output/loading-contact-20261127/index.html). Auditoría nativa con `loading/audit_loading_contact.gd` y galería creada con `scripts/build-godot-loading-contact-review.mjs`. `loading/test_loading.gd` pasó **186 comprobaciones en cada proyecto y 195 con Forward+ en Campamentos**. En el visor se verificaron los enlaces, el clic, el teclado, la superposición sin cambio de encuadre y la ampliación de las ocho comparativas. Revisión visual interna de las capturas, aceptación del usuario y prueba física separadas.


## Corrección selectiva instalada · 25/11/2026

Por indicación del usuario se corrigen los fallos confirmados, conservando lo que funciona: **Mike en las 18 habilidades** y **Persuasión con los tres protagonistas**. Las otras **34 combinaciones de Mía/Trinity y habilidad mantienen byte a byte sus selecciones anteriores**. Los objetos y fondos se conservan. La corrección previa de la cuerda y del bandido encapuchado permanece. No se rehacen los 18 escenarios ni se publica toda la exploración ampliada de dibujos.

| ID / propietario | Anterior → candidata instalada | Conservación y revisión |
| --- | --- | --- |
| `LS-01`, `actors.mike` en `loading/catalog.json` | Familias antiguas `wizard-v2/v3/v5` → reposo y locomoción canónicos del VTT, más poses con equipo integrado y referencias del Mike actual | Mismo rostro, pelo, túnica, guantes y botas; se declara cuándo se guarda el libro. La locomoción existente se reutiliza. VA-10; referencia principal: identidad vigente, no un rediseño externo. |
| `LS-04`, `persuasion`, los tres protagonistas | Comerciante separado que cambia al aparecer la pareja → una misma pareja pintada para conversación, rechazo y apretón | Contacto de manos y estaturas revisados; el personaje no se sustituye al llegar al desenlace. Ropa/equipo están en el dibujo, sin accesorios superpuestos. VA-10/13. |
| `LS-05`, apoyo/reproducción | Se mantienen los apoyos corregidos; reloj por rol → reloj por clip y respeto a `loop=false` | Los desenlaces no vuelven al primer fotograma. Pies/pivotes anclados; prueba específica de reproducción única y cíclica. |
| Medicina, texto de desenlace | «Se pone de pie» → comprueba el brazo y da las gracias sentado | El texto describe la pose visible; descripción didáctica, CD y reglas sin cambios. |
| Dado de Antigravity | Hexágono textual → `loading_d20_button.gd`, veinte caras proyectadas, giro y resultado natural | Se incluye su trabajo solicitado por el usuario: reinicio por entrada, movimiento reducido y controles personales existentes. No se cambia el reparto proyector/jugador. |

Se seleccionan **11 láminas y 88 fotogramas nuevos**, extraídos sin ampliar a partir de sus originales y registrados en el pipeline. La candidata reutiliza otros 48 recortes del VTT; tres páginas adicionales de atlas contienen el conjunto y las seis páginas anteriores permanecen intactas. Las poses de historia, medicina y desenlace son bibliotecas de poses sostenidas, no se presentan como nuevos ciclos de locomoción. Los ciclos usados para interpretar y correr con sombrero tienen seis fases distintas; la marcha con pergamino tiene ocho.

La primera propuesta de ocho grupos por protagonista se redujo tras la aclaración del usuario. Las pruebas exploratorias no seleccionadas quedan fuera de la instalación y de la promoción. Los originales con fondo incorrecto o márgenes insuficientes no se importaron: las revisiones seleccionadas superan la extracción. Alfa menor de 24 se elimina durante el recorte para evitar residuos de borde; los WebP sin pérdida se reabren y comparan en RGBA. Anatomía, ropa pintada, equipo guardado y compatibilidad se declaran en cada definición.

Registro central: `prototypes/godot-shared/characters/definitions/animations/sw-*-loading-*-v6.json`; importación y promoción limitada a **14 recursos** (tres personajes existentes y once animaciones) en `characters/scopes/loading-identities-v6.json`. La revisión exacta `2a2750f073a575e1167a4c7b68341515867a42d5e936b9973c29475fe581d329` pasó el validador y el informe nativo. El catálogo general y los recursos de otros trabajos no se promueven por este encargo. Se conservan tres advertencias de adaptadores heredados; aceptación artística del usuario y prueba física pendientes.

**Verificación actual:** 11.304 comprobaciones de identidad, procedencia, parejas y conservación; 27 pruebas del pipeline; **183/183** en cada proyecto Godot y **192/192** en Campamentos con Vulkan Forward+ MX350, incluidas nueve comparaciones de atlas importados. Hay **103 capturas nativas**: cinco estados de las veinte combinaciones cambiadas y tres del dado. Los avisos de lectura cruda de imágenes proceden de la prueba de caché, no del cargador del juego. El editor avisó de que no podía guardar preferencias globales en AppData; los recursos y las suites de carga sí se importaron y verificaron. No se alteraron esas preferencias ni la seguridad del equipo.

[Ocho comparaciones superpuestas y dado nativo](captures/loading-identities-20261125/index.html), con teclado, ampliación, originales, huellas y prompts finales. `scripts/build-loading-identities-v6.ts` genera primero una candidata; `check-loading-identities-v6.mjs` protege las 34 combinaciones conservadas y rechaza recursos ajenos/no declarados; `install-loading-identities-v6.mjs` exige la promoción exacta y verifica que ningún otro trabajo haya cambiado el catálogo. La instalación afecta únicamente a la capa de carga de Pecio, Retiro y Campamentos.

## Auditoría de identidad, apoyos y PNJ · 24/11/2026

Encargo actual: auditar personajes que difieren de sus originales, objetos flotantes y sustituciones de PNJ durante la acción. Revisado el adaptador existente y las definiciones/anatomías actuales; búsqueda de reutilización mediante `character-pipeline.mjs reuse --query mike`. No se generan poses ni se importan/promueven recursos de personaje en esta entrega. La muestra visual de referencia es el reposo actual `base-v1/{mike,mia,maria}/idle-01.png`, junto a las láminas de carga originales; no se compara una referencia artística con una captura como si fueran el mismo encuadre.

**Resultado:** las láminas históricas no garantizan la identidad de los tres protagonistas. En Mike es especialmente visible: rostro/proporciones, peinado y ropa varían; desaparecen guantes y libro habitual sin una sustitución declarada. Compartir el ID `wizard` no acredita que el arte sea fiel. Mía y Trinity también necesitan continuidad de equipo y proporciones entre familias. No se declara corregido este problema artístico por aprobar pruebas técnicas.

**Cambios reproducidos y corregidos en los tres proyectos Godot:**

- `LS-05`, Acrobacias: `loading_stage.gd` forzaba la cuerda al suelo `y=202`, aunque el personaje recorre `y=169`. Corregida la posición del objeto y retirada su sombra genérica en el vacío; postes y cuerda vuelven a compartir apoyo con el personaje. Valor anterior → candidato: 202 → altura declarada 169 (66 px de diferencia en esta cámara). Referencia: contacto funcional, VA-13/15.
- `LS-03`, Intimidación: al huir se cambiaba del bandido encapuchado (`people`, fila 2) a un hombre con gorra (`npcs`, fila 1). Se reutilizan sus poses originales `people[14]` y `people[15]`, conservando capucha/capa. **Límite:** hay una sola pose auténtica de carrera; falta un ciclo completo, no se presenta como ocho dibujos nuevos. Fuente y atlas permanecen intactos; cambia únicamente la selección del reproductor. Referencia: continuidad de actores, VA-10.

**Pendientes concretos de arte:** `LS-01/02`, identidad de protagonistas; `LS-04`, comerciante de conversación frente a comerciante de la pareja de apretón; `LS-06`, revisión de continuidad entre familias de guardia/público; `LS-07`, apoyos separados de los dos cuerpos/manos en imágenes conjuntas de Medicina y Juego de manos. No se eliminan acciones ni se añade equipo postizo para esconder los problemas. El borrador `characters/drafts/loading-party-continuity-audit.json` registra el rechazo artístico del adaptador histórico de Mike; es un registro de auditoría no importable, no una animación nueva ni una promoción modular.

En mesa, mecanismo, altar, emblema y cartel no se ha reproducido una separación del suelo en las muestras actuales (`LS-08`). Esto no certifica todos los instantes del ciclo. Cristal, vuelo del ave, notas, humo y otros efectos tienen suspensión intencional; no se clasifican automáticamente como fallos de apoyo. El informe conserva el material para localizar casos adicionales.

**Evidencia actual y límites:** 18 habilidades × tres actores × ambiente/éxito/fallo = **162 capturas nativas antes y 162 después**, en Forward+ MX350, 1280×720, reloj 400 ms y tiempo de acción 4 s. Las hojas de clips añaden **324 muestras** de ambiente, dos momentos de éxito, desenlace de éxito, fallo y desenlace de fallo. `scripts/export-godot-skill-loading.ts --audit-only` verifica la correspondencia de **576 IDs** con el resolvedor actual y registra originales/recortes sin reempaquetar los atlas. No aparece un intercambio general de índices entre protagonistas; la incoherencia está también en los propios dibujos. Una muestra por fase no equivale a inspección completa de cada ciclo.

[Informe de auditoría y seis comparativas superpuestas](../../output/loading-sprite-audit-20261124/index.html), `findings.json` por ID/propietario/estado, `frame-sources.json` y `manifest.json` con originales y hashes. Reproducción: `scripts/build-loading-sprite-audit.mjs` y `loading/audit_loading_sprites.gd` en Campamentos. Comprobadas muestras integradas de Mike, suelo/cuerda, objetos y la corrección del bandido. Suites actuales en Pecio, Retiro y Campamentos: **176 aprobadas, 0 fallos en cada proyecto**. El informe se comprobó en navegador: enlaces de imagen, seis superposiciones con encuadre estable, teclado, ampliación y 775 hashes coincidentes (`report-checks.json`). Validación de definiciones existentes: sin errores, **40 advertencias** conservadas; no valida/promueve el borrador de rechazo ni acredita aceptación artística. Los cambios quedan sujetos a aceptación del usuario y pruebas físicas.

## Resultado y alcance

Port implementado en `prototypes/godot-pecio/loading` y sincronizado en `prototypes/godot-retiro/loading`. Las 18 habilidades usan un reproductor 2D nativo, el catálogo original y 576 recortes de sprites existentes, empaquetados en seis atlas. No se incrusta el visor HTML en el proyector ni se rediseñan los personajes. Se conservan escala, pivotes de pies, objetos integrados y secuencias conjuntas de contacto.

Los dos proyectos arrancan mediante `loading_boot.tscn`. Se presenta la carga antes de pedir el mapa, se preparan sus recursos en segundo plano y se espera a su instancia y primeros fotogramas antes de habilitar la entrada. En Retiro, el gestor `MapTransition` delega también sus cambios reales de mapa en el coordinador persistente, conservando rutas, aparición y orientación. Las puertas/escaleras del mismo Pecio siguen su funcionamiento anterior.

La escena aparece en modo Proyector. El propietario del personaje representado recibe d20, lanzamiento y Continuar compacto en su control personal. Los observadores reciben fundido, indicador y Continuar. El proyector no exige una segunda confirmación grande de entrada después de que el grupo haya confirmado. Sin participantes se mantiene una carga neutra hasta que alguien se conecta; no se inventa a Mía como protagonista.

Los controles se sirven desde el propio Godot mediante un adaptador HTTP local y una sesión de demostración autorizada. La asignación y las tiradas se validan en Godot, no solamente ocultando botones. Credenciales aleatorias por conexión, un propietario por personaje, una tirada por entrada, recuperación de la tirada al recargar el control, rechazo de observadores/entradas antiguas/repeticiones y retirada de conexiones ausentes. La sesión se separa del estado de campaña y no modifica PG, botín, recursos ni historia.

Dos modalidades enfrentadas funcionan con los recursos actuales: equilibrio sobre apoyos y duelo musical. En un cambio de mapa con al menos dos presentes puede elegirse una de ellas; cada participante tira desde su dispositivo y el proyector espera ambos resultados. Se compara el total y se representa también el empate. El pulso requiere nuevas poses conjuntas y sigue pendiente; no se presenta como ya dibujado.

## Fuentes, propietarios y valores

| ID / conjunto | Propietario | Base → candidata | VA / criterio | Aceptación |
| --- | --- | --- | --- | --- |
| `frames:0..575`, `atlas:0..5` | exportador + `loading_stage.gd` | Catálogos v2/v3/v5 → aislamiento alfa y seis atlas 2048², WebP 94/alfa 100 | VA-05/07/10; mismas identidades/pies/alturas | Render integrado revisado; usuario pendiente |
| `scene:<skill-id>` × 18 | `catalog.json`, resolvedor TS reutilizado | Datos originales → catálogo nativo con clips deduplicados y fases muestreadas a 1/128 | VA-10/16; ambiente distinto por habilidad, desenlace persistente | Cobertura técnica, usuario pendiente |
| props, visitantes, sombras y VFX | `loading_stage.gd` | Atlas originales y trazos Canvas → texturas/primitivas 2D nativas | VA-06/07/10/16; apoyos y lectura, sin transparencia entre poses | Candidata inspeccionada |
| `boot`, `map-entry`, `Continue` | `loading_coordinator.gd`, `MapTransition` | Arranque directo/fundido previo → carga paralela con compuerta real y confirmaciones | Recursos preparados y apariciones conservadas | Ida/vuelta comprobada; prueba física pendiente |
| `owner-d20`, `observer` | `loading_session.gd`, `loading_http.gd`, `mobile.html` | Demostración individual web → reparto por presencia y propietario | Ausentes excluidos, también en Percepción; una tirada por entrada | Dos navegadores conectados a Godot real |
| `rolling-d20` | `die.js`, generado del `SkillD20` original | Icosaedro proyectado original → mismo código en el control personal | Veinte caras, rotación, movimiento reducido | Geometría variable y 20 caras comprobadas |
| `performance-tone` | `performance_tones.gd` | Frecuencias/envolventes originales de `skill-performance-sound.ts` → audio nativo triangular | Audio original, sin melodías externas | Recurso nativo validado; escucha física pendiente |
| `contest-balance`, `contest-performance` | mismo reproductor y ledger | Poses disponibles → dos actores y dos tiradas coordinadas | Apoyos de madera, escalas y equipos integrados | Pilotos nativos, refinamiento artístico pendiente |

Procedencia y hashes de entradas: `loading/SOURCE_MANIFEST.json`; recortes, referencias de altura y regiones: `loading/catalog.json`. Los PNG originales, prompts y derechos se conservan en los registros del VTT. No se añaden imágenes comerciales ni arte nuevo de terceros. Las fuentes Godot/JS de la carga se sincronizan con `scripts/sync-godot-skill-loading.mjs`, sin borrar extensiones locales de Retiro.

Los atlas se liberan al entrar al mapa y se recuperan en la siguiente entrada. Los controles de móvil descargan HTML y el d20, no los atlas de personajes. La exportación de datos se reproduce con `scripts/export-godot-skill-loading.ts`; después hay que importar los recursos en ambos proyectos Godot. El lanzador del visor realiza esa importación para evitar utilizar una caché de texturas antigua.

## Verificación de esta candidata

- **Godot 4.7.2 Forward+, NVIDIA MX350:** 178 comprobaciones aprobadas con render real, incluyendo seis comparaciones de los atlas importados frente a sus píxeles de origen. Se detectó y corrigió una caché anterior que daba regiones equivocadas tras reempaquetar el arte; no se acepta un catálogo correcto con texturas importadas desactualizadas.
- **18 × 3 × 2 = 108 combinaciones** de habilidad, protagonista y resultado. Comprobación del modelo de presencia/propiedad, ausencia de Mía con Trinity+Mike, tiradas únicas, empate y pilotos de equilibrio/música. 56 capturas nativas: 18 ambientes, 36 desenlaces y dos duelos.
- **24 comprobaciones de arranque/ida/vuelta** en Retiro: mapa principal → Cuevas de Pleamar → mapa principal, con `MapTransition` real. Entrada única, ID nuevo, rechazo de tirada antigua, espera de preparación/Continue, fundido, coordenadas de aparición y orientación configurada en la salida. No se modifica la orientación actual `sw` para ajustarla a un resultado histórico.
- **Dos controles táctiles de navegador, 390×700, conectados al Godot Forward+ real:** Trinity propietario y Mike observador; Mía excluida, d20 de veinte caras que cambia de geometría al rodar, rechazo HTTP de tirada del observador y repetición, reconexión conservando resultado y salida compartida tras ambos Continuar. El mapa se instancia y renderiza realmente; no se sustituye la preparación por una espera artificial.
- Capturas `startup-ready.png` y `entered-map.png` proceden del arranque de la aplicación, además de las capturas aisladas del catálogo. `mobile-tests.json` conserva las comprobaciones de los controles. Las pruebas de navegador no equivalen a probar dos teléfonos y un proyector físicos.
- Informe `output/godot-skill-loading-20261114/index.html`: tres comparaciones superpuestas web/Godot y galería nativa. Para los pilotos: misma ventana 1280×720, cámara lateral, Mía y ambiente a 400 ms. La tipografía y la retirada del dado del proyector son cambios deliberados de interfaz; no se afirma equivalencia píxel a píxel. `manifest.json` conserva originales y SHA-256; se reutiliza `scripts/lib/visual-comparison.mjs` con clic/toque, teclado y ampliación. Comprobado en navegador: todas las imágenes cargan, alternancia y teclado funcionan, el rectángulo no cambia al superponer, la ampliación permite zoom y los 70 hashes coinciden. Los módulos productor/consumidor coinciden byte a byte, excluyendo los metadatos de importación y la prueba adicional de Retiro.

Registros de ejecución: `tmp/godot-loading-capture.log`, `tmp/godot-loading-roundtrip.log` y `tmp/godot-loading-forward-boot*.log`. La comprobación de caché lee los WebP originales exclusivamente en la prueba de desarrollo; sus avisos sobre exportar lecturas crudas no proceden del renderer de producción, que carga recursos importados.

## Uso y límites

Abrir **`scripts/godot-tools/PROBAR-CARGAS-GODOT.cmd`** desde la raíz para revisar las 18 animaciones y los dos duelos. Para la sesión compartida, abrir el modo Proyector de `scripts/godot-tools/JUGAR-GODOT.cmd`: abajo aparece la dirección que deben abrir los móviles en la misma red. [Instrucciones del módulo](../../prototypes/godot-pecio/loading/README.md).

La conexión es la sesión local de carga del prototipo Godot. No se han migrado las cuentas, guardados ni todo el HUD móvil del servidor web Socket.IO. Solo se incluyen los personajes con recursos en el catálogo Godot de esta campaña; el exportador usa el roster y sus URLs/alturas, mientras el renderer y la selección funcionan por ID. Otros personajes/campañas requieren incorporar sus recursos reales, sin inventar modificadores ni mostrar visitantes ausentes. Los modificadores oficiales todavía no se conectan a este adaptador: las tiradas son naturales.

Los VFX se han traducido a primitivas nativas: conservan su intención, no una equivalencia exacta de rasterizado con Canvas. El juicio artístico, la escucha en mesa y la prueba física siguen pendientes. No se ha instalado una actualización del VTT web ni se han cambiado geometría, cámaras o colisiones de los mapas.

Punto de conservación independiente: rama `codex/godot-skill-loading-20261114`, limitada al módulo de cargas, sus herramientas, lanzador y fichas propias. Se genera con un índice temporal sin cambiar el índice, HEAD o archivos del espacio compartido. Las modificaciones puntuales de integración permanecen en los proyectos actuales; `scripts/install-godot-skill-loading.mjs` las reproduce de forma idempotente y verifica que no sobrescribe un arranque ajeno. La rama no pretende apropiarse de los proyectos Godot completos, desarrollados en paralelo, ni sustituirlos por una versión anterior.

La suite heredada `test_map_exits.gd` se intentó ejecutar, pero espera un nodo llamado `IndicatorRoot`; el proyecto actual lo llama `DiscreetExitIndicator`. Esa suite no se declara aprobada. La nueva prueba de ida/vuelta valida las transiciones y la compuerta de carga sin modificar el indicador ni las pruebas de otro trabajo.


## Corrección de Interpretación · 19/11/2026

El público del éxito miraba hacia la derecha, alejándose del músico situado a su izquierda. Se refleja únicamente la fila histórica de aplausos en `loading_stage.gd` de Pecio, Retiro y Campamentos; ambiente, retirada al fallar, alturas y pivotes conservan sus valores. ID `loading-audience`, fuente `catalog.json:groups.npcs`, fila 2; adaptación de orientación, sin modificar originales ni generar/importar atlas. Perfil humano y ropa pintada conservados; definición de adaptador en `prototypes/godot-shared/characters/drafts/loading-audience.json`. No se declara promoción modular de este recurso histórico. Referencia inmediata: captura del usuario y contacto visual músico–público (VA-10, legibilidad de actores).

Validación actual: pipeline sin errores bloqueantes y `loading/test_loading.gd` en Campamentos **172 aprobadas, 0 fallos**. Capturados los ocho fotogramas del aplauso para cada uno de los tres protagonistas antes/después en Godot Forward+ (24 pares, misma cámara 1280×720 y fase). Inspeccionada la muestra integrada de Mike: público orientado al músico. [Comparaciones y originales](../../output/performance-facing-20261119/index.html); hashes en `manifest.json`. Aceptación del usuario y prueba física pendientes. El render emitió aviso de caché de shaders no escribible por permisos; completó las 48 capturas.
