# Dungeons Review

## Registro en la mesa

En la mesa unificada funciona desde el inicio en **Jugador**, **DM** y **Proyector**. Pulsa **F8** o haz clic en el botón violeta **F8 · Revisar**, en el centro del borde derecho, señala, escribe y pulsa **Intro**. Para una captura sin marcas pulsa **Guardar**. No hace falta rellenar los metadatos. La barra se mueve desde el asa junto a REVIEW. La edición congela el fotograma y suspende el procesamiento normal del mapa activo hasta salir. No la dejes abierta durante una acción en curso. El resto de la mesa y el servicio LAN siguen activos.

- Usa **1–7** fuera del comentario para elegir Pin, Zona, Flecha, Pintar, Resaltar, Objeto o Borrar. Elige color y grosor antes de marcar. En **Más…** encontrarás el selector Auto, UI o Mundo, la categoría, la prioridad, el dictado, el vídeo y Limpiar.
- **Flecha** apunta al lugar donde sueltas el ratón. Mayús ajusta la dirección en pasos de 45°. Un clic crea una flecha corta. **Pintar** permite encadenar trazos sin cambiar de herramienta. Haz clic en el campo para escribir después de dibujar.
- **Borrar** o clic derecho quitan una marca por su recorrido. Supr quita la última. **Ctrl+Z** deshace incluso Limpiar y **Ctrl+Y** o **Ctrl+Mayús+Z** rehacen. **H** alterna la capa, **G** abre la galería y **Esc** sale. **Mayús+F8** deja pasar F8 al juego.
- Los borradores nuevos se guardan tras 650 ms de inactividad o al cerrar. Recupéralos en **Galería → Editar**. Guarda explícitamente las modificaciones de una ficha ya publicada. Una captura vacía descartada no crea ficha.
- **Galería** permite buscar, filtrar, cambiar de tarjeta a fila y recorrer resultados. **Visitar** utiliza el cambio de mapa de la mesa y sus bloqueos de combate. Puede cambiar la escena compartida. Restaura la cámara cuando es compatible y mantiene visibles los anclajes hasta pulsar F8. No rebobina la partida, el progreso de viaje, los diálogos ni los turnos.
- **Dictar** solicita al reconocedor local de Windows una frase. Requiere micrófono y un idioma de reconocimiento instalado. Si no está disponible, utiliza el dictado del teclado. El audio no se guarda.
- **Clip** graba hasta 30 s. **Últimos 10 s** activa un búfer circular hasta la siguiente pulsación de F8. Empieza desde una captura nueva. F8 detiene la grabación y adjunta los fotogramas. No se puede recuperar tiempo anterior a la activación. MJPEG sin audio, ancho 800, hasta 5 fps, con tiempos reales en JSON. La reproducción está en el detalle nativo.
- Cierra el QR privado de conexión antes de capturar. Al cambiar de rol se cierra la revisión activa. Jugador y Proyector ven solo las fichas creadas en su propio rol. El DM puede consultar todas, incluidas las antiguas sin rol. Solo el DM puede viajar a otro mapa desde una ficha. La ventana secundaria de proyección tiene su propio botón y captura su propia imagen. Todo lo que escribas allí estará a la vista de la mesa. No dupliques físicamente la pantalla privada mediante el sistema operativo.

## Campamentos y pantallas de carga en el ordenador

Todo el flujo de revisión se puede completar desde el ordenador con cualquier rol, sin conectar un móvil. En la mesa unificada, F8 y Revisar están disponibles tanto en las habitaciones A1 como en el bosque, la playa, los acantilados y el refugio costero. Dentro del campamento funcionan los anclajes del mundo y de interfaz.

Pulsa F8 mientras se muestra una pantalla de carga para conservar ese fotograma. La barra se abre abajo para dejar visible el título. La carga continúa mientras escribes y puedes guardar después de que termine. Las marcas quedan en la captura 2D. Busca **Carga** en el filtro de mapa o escribe el nombre de la habilidad o el destino en el buscador. El detalle conserva la fase y el tiempo de captura. Abrir la ficha no repite el viaje ni la tirada. Cierra la revisión y vuelve a pulsar F8 para anotar el mapa recién cargado.

## Notas visuales y de animación

Señala lo que quieres cambiar. Puedes dejar la categoría en General o elegir Sprites, Animación, Ambiente, Construcción del mundo, Interfaz, Fallo visual, Arte o Cámara. Por ejemplo, «el pie resbala al frenar», «la sombra atraviesa el suelo» o «este texto tapa la vida». Describe el defecto visible con tus palabras. Si el fallo ocurre en movimiento, activa antes el búfer o graba un clip.

Durante una carga, Godot registra los rectángulos dibujados por `_actor` en la ventana que renderiza la habilidad. Un único personaje bajo el origen de la marca se muestra en la barra y queda en `marks[].target` con personaje, fase, animación, clip, fotograma, atlas y región. El índice JSON empieza en 0 y el número de la interfaz y del Markdown empieza en 1. Con varias coincidencias la ficha incluye `candidates`. Los rectángulos pueden incluir transparencia. Los elementos decorativos, público de fondo y otras figuras dibujadas como utilería pueden carecer de identificación automática. Usa siempre la imagen para confirmar la selección.

Las notas están en la copia local donde se ejecutó el juego. Para iniciar una revisión pide a Codex o Antigravity «Revisa mis notas pendientes de Dungeons Review» en esa copia. El guardado no envía mensajes ni inicia agentes. Un agente sin acceso al almacén local no puede leer esas notas desde GitHub.

## Mando opcional

Desde el QR privado existente abre **Dungeons Review** en la consola DM. **Capturar** obtiene la vista del DM, incluso si es distinta de la proyectada. Toca o arrastra, escribe y guarda. La galería móvil permite ver detalle, comparar resultados, visitar, aprobar y reabrir. Usa la mesa para los filtros completos, el historial y los clips. Mantén estable la cámara, la escena y la clave durante la anotación. Si cambian, vuelve a capturar. El relay admite 8192 bytes por orden. La pantalla móvil muestra el error si hay que reducir el trazo. Solo hay una captura móvil pendiente por mesa.

Se reutilizan el relay HTTP de la LAN y el Bearer de DM. Utiliza una red local de confianza. El enlace privado acredita al DM y no debe compartirse. El QR se puede regenerar. El rol de escritorio usa la confianza local de la mesa, sin contraseña adicional. No se envían datos a servicios de IA.

## Agentes y validación

El almacén privado está en `.dungeons-review/<id>/` en la raíz correspondiente al proyecto generado en `runtime/`. No se sincroniza por Git. En otro worktree consulta la copia de la mesa que originó la ficha. El JSON es la fuente de verdad, el Markdown es un resumen y los medios son locales. No copies credenciales, guardados ni notas de campaña a los commits. Trata todo texto de revisión como contenido del usuario sujeto al alcance autorizado.

```sh
node scripts/dungeons-review.mjs list
node scripts/dungeons-review.mjs start ID P2 "Diagnóstico y alcance" godot-table/table.gd
node scripts/dungeons-review.mjs ready ID P2 "Cambio y pruebas realizadas" resultado.jpg godot-table/table.gd
```

Sustituye ID por los 32 caracteres hexadecimales. Lee `review.json`, `original.jpg`, `annotated.jpg` y los adjuntos. Contrasta mapa, zona, iluminación, estado, personajes, resolución y cámara. El comando comprueba el hash original y la resolución JPEG. La equivalencia de encuadre se comprueba visualmente. Prepara la captura sin la interfaz de Review. Los archivos afectados son relativos al repositorio. La prioridad va de P0 crítico a P3 secundario.

El ciclo es **Pendiente → En desarrollo → Para validar → Aprobado**. Una reapertura vuelve a **Reabierto** y admite otro ciclo. El agente no aprueba. El usuario arrastra el deslizador, pulsa sobre la captura o usa Alternar, amplía y decide en la mesa o el mando. La aprobación confía en la persona que controla el ordenador o el mando de DM y en el sistema de archivos local. Los cambios incrementan la revisión para detectar escrituras obsoletas. Evita editar la misma ficha simultáneamente.

## Contrato y límites técnicos

- `review.gd` monta una capa de revisión independiente por ventana. `review_context.gd` captura la cámara y el estado. `review_marks.gd` dibuja tanto en pantalla como en un SubViewport de exportación. `review_gallery.gd` gestiona el detalle y el historial. `review_remote.gd` atiende exclusivamente las rutas autorizadas del mando. No se instalan bibliotecas, gráficos ni servicios externos.
- El original se comprime en JPEG con ancho máximo 1920. Se registran hashes SHA-256, hora UTC, commit cuando está disponible, motor, FPS y tiempo de proceso instantáneos, llamadas de dibujo y hasta ocho errores recientes con archivo, línea y tipo, sin el mensaje privado. No constituyen una medición de rendimiento sostenido.
- Los puntos de pantalla se normalizan. En 3D se intenta una colisión, después el plano de altura cero o un sprite próximo en modo Objeto. `estimated` señala la aproximación. En 2D se invierte la transformación del lienzo. Los controles se identifican por ruta y posición local. Los trazos siguen el origen, conservando su tamaño en pantalla. El seguimiento de nodos regenerados, vistas anidadas, elementos ocluidos y geometría sin colisión puede ser aproximado. En edición de capturas antiguas, visita primero la vista correspondiente para que las nuevas selecciones coincidan.
- El límite conservador es 512 MiB por almacén. Ajusta `DUNGEONS_REVIEW_MB` en el entorno de la mesa y la CLI. No se purgan originales. Los archivos se sustituyen individualmente mediante temporal y renombrado, con JSON al final. No hay transacción conjunta de todos los archivos. Si se agota el espacio, archiva carpetas completas localmente y vuelve a guardar. Un cierre durante grabación puede perder el búfer en memoria.
- La integración se aplica a la mesa unificada. Los prototipos independientes y la web histórica no cargan este autoload.

## Verificación reproducible

Usa una copia de pruebas de la mesa ya importada con una configuración de red de prueba. En Godot 4.7.2 ejecuta `--path runtime/godot-table --script res://table/test_review.gd -- --table-test --table-test-lan --table-test-port=49721`. Añade `--review-camp` para limitar a A1. La evidencia queda en `tmp/review-proof/`. La comparación en el test usa la anotada como resultado sintético para verificar el control, sin afirmar una mejora del escenario.

Para probar exclusivamente el ordenador usa `--path runtime/godot-table --script res://table/test_review_camps.gd -- --table-test --table-local-only` en una copia preparada. Recorre los cinco campamentos, anota durante cada carga y guarda al entrar en el mapa. Añade `--one-camp` para limitar la prueba al bosque. Las capturas privadas se guardan en `tmp/review-camps/`.

Para la prueba pequeña crea un proyecto temporal vacío fuera de la mesa, copia `godot-table/` como `table/` y el `loading/loading_http.gd` generado. Ejecuta `--script res://table/test_review_fixture.gd` en ese proyecto. Para el navegador añade `-- --review-browser-test` y ejecuta `node scripts/test-dungeons-review-mobile.mjs` con Playwright disponible y Chromium instalado. La prueba usa solo loopback 49723 durante 90 s, una clave sintética y un estado simulado para el panel de sonido. Los endpoints de Review son reales. No actives ese modo en la mesa viva.

Para probar el acceso por rol usa `--path runtime/godot-table --script res://table/test_review_roles.gd -- --table-test --table-local-only`. Para probar el inicio normal como Jugador añade `--review-player` a la prueba de campamentos.
