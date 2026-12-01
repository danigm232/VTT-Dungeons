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

## Acceso desde el móvil en Windows

Al recibir `ERR_CONNECTION_ABORTED`, el PC conservaba la IP `192.168.9.39` y la Wi‑Fi tenía perfil público. Windows tenía una regla de bloqueo TCP de entrada para el ejecutable de Godot y una regla de permiso para Node.js. El lanzador inicia el mando en la IP de la Wi‑Fi con Node.js y conecta con Godot por `127.0.0.1`. El puerto 47930 y el enlace del mando se conservan. La página puede abrirse mientras Godot prepara el mapa. El proceso del mando se cierra con la mesa.

Se comprobó en el PC que ambos procesos escuchan en sus respectivas direcciones, que la página devuelve HTTP 200 en la IP de la Wi‑Fi y que una entrada sin clave, la consulta del estado y la liberación del personaje llegan a Godot por ese enlace. Queda la confirmación desde el teléfono.
