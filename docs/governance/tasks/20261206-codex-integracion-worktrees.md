# Integración de worktrees — 2026-12-06

- **Agente:** Codex.
- **Rama de integración:** `codex/integracion-worktrees-20261206`, worktree aislado `retiro-marcha-diagonal`.
- **Objetivo:** reunir la marcha diagonal y las líneas paralelas de viaje y mesa sin modificar sus worktrees de origen.
- **Origen confirmado:** `codex/retiro-marcha-diagonal` (`5d53a2ed`) y `feat/travel-2d-v3-1` (`b6369a55`). La rama de sprites se publicó separadamente.
- **Instantáneas locales de cambios sin confirmar:** `codex/snapshot-raiz-20261206` (`09811be3`) y `codex/snapshot-viajes-20261206` (`b14e2513`). Preservan los estados originales sin alterarlos.
- **Candidata:** conflictos de mesa, roles, rutas y bote resueltos localmente; se conservan la boga dibujada y el regreso marítimo del Pecio. Corregida la sobrescritura de fases reflejadas de Kilnip y la espera de física para los residentes y las cuadrículas durante cambios rápidos de mapa. Los estados de las instantáneas permanecen disponibles en el historial.
- **Verificación ejecutada en copia:** suites de viaje 40/40, 12/12, 14/14, 6/6 y 15/15; bote visual 486/486, farol 21/21 y movimiento y boga del Pecio 512/512. La mesa de revisión se ha construido.
- **Mesa integrada:** 26/26 con LAN local aislada, P1/P3/R1 y llegada al Pecio C9; tras corregir la espera, sin avisos de los 12 residentes ni cuadrículas vacías en la repetición. Marcha de Retiro 588/588 y regresión de desfase reflejado 20/20; la misma regresión fallaba 16 comprobaciones antes de corregir.
- **Alcance:** no se modificaron la mesa original, sus puertos ni sus guardados.
- **Límites de validación:** pruebas actuales sin pantalla; la importación completa de la mesa quedó interrumpida y se utilizó una caché copiada para la prueba. Revisión visual integrada, aceptación del usuario y prueba física siguen pendientes. Al salir, la prueba de marcha registró un CanvasItem y dos objetos sin liberar.
- **Mantenimiento Nivel A:** revisados diffs, regresiones, copias de la cuadrícula, recursos protegidos y estado de los worktrees; sin pruebas nuevas de rendimiento. El contador central señalaba ocho bloques desde Nivel B y la auditoría profunda de distribución continúa pendiente; no se ejecutó ni se declara realizada.
- **Alcance de privacidad:** en nombres de objetos nuevos del historial no se encontraron las rutas protegidas ni extensiones prohibidas; en 450 archivos de texto modificados no aparecieron patrones examinados de claves privadas y tokens. Esta búsqueda no constituye revisión exhaustiva del contenido.

## Verificación para la publicación

La publicación se preparó como avance directo de main y feat/godot-camps-redesign desde la rama de integración. La comparación por contenido de los seis worktrees no encontró trabajo de esta integración que faltara incorporar. Se ensamblaron 19.117 archivos y se completó la importación de Godot 4.7.2 sin caché previa ni errores en el registro. Mesa 34/34 con LAN en la compilación limpia, consola DM 36/36 y viaje 30/30 en la copia de revisión, con R1 de ida y vuelta. El catálogo de personajes se validó sin errores y su pipeline pasó 27/27. La mochila pasó 163/163. Retiro pasó 588/588 sin pantalla y 600/600 en Forward+ (MX350), con revisión de muestras de marcha y carga. Se corrigió el contenedor huérfano de la mochila en las cuatro copias. La prueba aislada de Retiro cerró sin avisos de objetos sin liberar.

La aceptación visual global y la prueba con teléfono y proyector físicos siguen pendientes. P3: al cerrar la prueba de mesa limpia, Godot avisó de 39 instancias sin liberar. El recorrido terminó con las 34 comprobaciones aprobadas. El inventario de mantenimiento no propuso retiradas. Sigue pendiente el perfilado de la distribución durante una partida física.
