# Mesa Stormwreck unificada en Godot · 28/11/2026

La candidata de las dos primeras entregas del maestro se abre con [JUGAR-MESA-GODOT.cmd](../../JUGAR-MESA-GODOT.cmd). El proyecto generado vive en `runtime/godot-table/`. Los tres proyectos editables alimentan un único árbol de escenas con Retiro, Pecio y cinco campamentos. El generador reserva nombres y rutas para los scripts de cada mapa y conserva los originales.

La mesa mantiene en memoria los PG y las mochilas por héroe, la hora y su pausa, las posiciones y puertas por mapa y los datos de escena que ya exponen Campamentos y Pecio. La ventana de proyector comparte el mundo nativo y su cámara pública sigue al encuadre del DM. Las solicitudes se presentan en la ventana principal.

El navegador móvil se conecta por LAN al anfitrión Godot en el puerto 47930. El QR abre el mando. El jugador elige un personaje libre y entra directamente. Cada móvil recibe un token de su personaje. La sesión comprueba el propietario y la versión de escena antes de ejecutar órdenes. El joystick usa el movimiento nativo y su entrada caduca al dejar de recibirse. Las interacciones cercanas y los resultados de dados físicos pasan al DM para revisión.

## Pruebas

- La prueba aislada actual pasó **10/10** con entrada libre, personaje ocupado, autorización por héroe, recuperación de sesión y liberación. En la candidata anterior se comprobó una tirada física registrada en el Retiro, la reconexión del mando y el desplazamiento y detención nativos de Mike.
- La mesa actual aceptó una entrada sin clave desde la dirección LAN. El formulario servido presenta directamente el selector de personajes. En la raíz queda `JUGAR-MESA-GODOT.cmd` como único lanzador de Godot y los accesos de desarrollo se agrupan en `scripts/godot-tools/`.
- La prueba integrada en Godot 4.7.2 superó **32/32** comprobaciones. Recorrió Retiro → Campamento A1 → Pecio → Retiro en el mismo proceso. Conservó hora, PG, mochila individual, la puerta modificada del Retiro y el personaje del mando. Comprobó también el rechazo de órdenes ajenas y la detención por pérdida de entrada. El motor avisó de recursos al cerrar este proceso de pruebas.
- La candidata de uso se abrió con Forward+ en la MX350. El Retiro construyó su cuadrícula y el mando devolvió HTTP 200 en el PC por localhost y por la IP de la red. La revisión en móvil y pantalla de proyección físicos sigue abierta.
- La importación se prepara de manera secuencial tras un cierre de Godot en la importación paralela. La candidata local reutilizó cachés de recursos equivalentes y 78 modelos verificados sin dependencias. Queda por completar una importación desde cero en otro equipo.

El alcance de esta candidata es LAN y sesión en memoria. El guardado de campaña entre arranques y el conjunto de combate, ficha y mochila en el navegador corresponden a la tercera entrega del maestro.

## Reparación del arranque local del 02/12/2026

El ensamblado mezclaba scripts versionados modificados localmente con un inventario limitado al índice de Git. Eso dejaba fuera `player/player_ui_style.gd` y 19 iconos SVG por mapa de la actualización de interfaz del 1 de diciembre. El `preload` ausente impedía compilar las preferencias, el HUD y el controlador principal.

`scripts/build-godot-table.mjs` admite ahora ese script y los SVG de la carpeta de iconos de la UI entre los archivos locales sin versionar. Godot 4.7.2 importó el proyecto generado de 17.782 archivos. Se comprobó el script en los tres mapas, 42 iconos importados por mapa, la firma de importación vigente y la compilación del controlador principal.

La prueba integrada sin LAN y sin ventana pasó 19/19 comprobaciones en el recorrido Retiro, Campamento A1, Pecio y Retiro. La prueba gráfica Forward+ de entrada al Retiro pasó 3/3. El motor notificó instancias pendientes de liberar al cerrar ambas pruebas. No se midió rendimiento ni se probaron dispositivos LAN.

## Acceso desde el móvil en Windows

Al recibir `ERR_CONNECTION_ABORTED`, el PC conservaba la IP `192.168.9.39` y la Wi‑Fi tenía perfil público. Windows tenía una regla de bloqueo TCP de entrada para el ejecutable de Godot y una regla de permiso para Node.js. El lanzador inicia el mando en la IP de la Wi‑Fi con Node.js y conecta con Godot por `127.0.0.1`. El puerto 47930 y el enlace del mando se conservan. La página puede abrirse mientras Godot prepara el mapa. El proceso del mando se cierra con la mesa.

Se comprobó en el PC que ambos procesos escuchan en sus respectivas direcciones, que la página devuelve HTTP 200 en la IP de la Wi‑Fi y que una entrada sin clave, la consulta del estado y la liberación del personaje llegan a Godot por ese enlace. Queda la confirmación desde el teléfono.

### Puerto del mando ocupado

Si el relay no puede abrir el puerto LAN, el lanzador muestra el error y abre Godot en modo local. Godot omite el servidor móvil y el QR en ese arranque. El lanzador espera la confirmación de escucha del relay antes de iniciar Godot con el mando habilitado.

Se reprodujo `EADDRINUSE` en un puerto temporal con el relay real y un sustituto de Godot que registró los argumentos. El lanzador pasó el modo local cuando el puerto estaba ocupado y el otro proceso siguió escuchando. Con el puerto libre, el lanzador mantuvo los argumentos habituales.

Godot 4.7.2 cargó Retiro en modo local sin ventana y pasó 3/3 comprobaciones, además de verificar que el servidor móvil y el QR estaban desactivados. Se repitieron los avisos de liberación de recursos al cierre.

## Consola DM remota y mezcla de audio — 2026-12-04

El panel **Conexión y proyector** genera un QR de jugadores y otro privado para el DM. El QR privado se puede copiar y regenerar. La consola de cuatro pestañas utiliza el mismo estado nativo que el escritorio. El mando de jugadores sigue abierto en LAN y la consola DM exige una clave de sesión generada por Godot.

| Comprobación | Evidencia |
| --- | --- |
| Construcción | Estilo compartido sincronizado a Retiro, Pecio y Campamentos. Compilación aislada en `runtime/godot-table-dm-review` con `47937`, sin desplegar sobre el ejecutable habitual. |
| Seguridad y flujo de mesa | **36/36** en Godot 4.7.2 con el relay Node real. `test_table.gd --table-dm-relay --table-dm-integration` comprobó ambos QR, 401/403, revocación, rutas permitidas, música y ambiente cargables, SFX, lluvia, relámpago, reloj, suspensión de cámara, tiradas, combate, cambio a A1 y avance de una hora tras descanso corto. |
| Interfaz web | Las cuatro pestañas renderizaron con un DOM simulado en Node. Se comprobó que la clave viaja en el encabezado y se retira de la URL visible al abrir el mando. |
| Diseño nativo | **63/63** en cada prototipo, **189/189** en total con `test_dm_style.gd`. Sin errores de compilación o carga en esta ejecución. Godot dejó avisos de liberación de recursos al salir. |
| Rendimiento y mantenimiento | Se revisaron las rutas servidas, el límite de cuerpo, la duplicación de capas de audio y los recursos reutilizados. La vista previa de Nivel B alcanzó el inventario pero se detuvo al enumerar una ruta de caché histórica de Godot. No se aplicó limpieza. |

### Ensayo físico pendiente

1. En la candidata, abrir **Conexión y proyector**. En la misma Wi‑Fi, escanear el QR de jugadores y el QR privado desde pestañas distintas. Regenerar la clave y comprobar que el mando DM anterior pierde acceso y el jugador conserva su sesión.
2. Desactivar y reactivar compartir cámara. Confirmar que el proyector conserva el último encuadre al desactivar y vuelve a seguir la cámara de mesa al activar.
3. Escuchar en el PC de mesa la música, cada capa, sus repeticiones y los SFX. Comprobar que los deslizadores del escritorio y del móvil actúan sobre la misma mezcla, sin una segunda pista ambiental de fondo.
4. Probar una ruta de ida y vuelta de Viajes 2D y sus ajustes de clima, marea y reloj desde el teléfono. Comprobar una puerta o salida, una solicitud de escena y una iniciativa real desde la vista móvil.
