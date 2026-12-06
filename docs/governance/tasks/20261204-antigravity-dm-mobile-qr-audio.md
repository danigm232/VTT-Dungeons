# Tarea: Recuperación de Consola DM Remota (segundo QR), Audio/SFX y controles de mesa
- **Identificador de tarea:** DM-MOBILE-20261204-VFX-SFX
- **Agente responsable:** Codex, a partir del generador de QR y el catálogo de audio iniciados por Antigravity.
- **Rama y worktree:** `feat/godot-camps-redesign` · raíz (respetar cambios locales activos en el árbol de trabajo)
- **Objetivo:** Recuperar de la base Babylon (`apps/web/dm-mobile.html`, `apps/web/dm-mobile.ts`, `apps/web/dm.html`, `apps/server/index.ts`) la consola remota del DM accesible mediante un segundo QR privado en el panel de Conexión, controlando clima, reloj, música, capas de ambiente, biblioteca de SFX y herramientas de mesa/proyector/combate/jugadores en Godot 4.7.2.
- **Estado:** LISTA PARA REVISIÓN en candidata aislada. Pendiente de ensayo físico.
- **Ya creado y estado real:**
  - `godot-table/qr_code.gd`: generador QR puro en GDScript (ISO/IEC 18004 modo Byte, versiones 1–10, ECC-M) para generar en vivo tanto el QR de jugadores como el QR privado del DM con `dm_token` e IP activa. **Verificado** en Godot 4.7.2 headless comparando la matriz v6 (URL DM de 90 caracteres) contra `node_modules/qrcode` (SHA-256 idéntico: `84e62a47a7237b333bcf297cc61886d50e08df534c113576e2f262f827ed32ec`).
  - `godot-table/audio_director.gd`: conectado a la mesa y a las consolas móvil y de escritorio de Retiro, Pecio y Campamentos. Un canal de música, cuatro capas de ambiente, presets y SFX de Stormwreck. El audio continuo duplicado se suprime al ejecutar Retiro y Campamentos dentro de la mesa. Pasos y señales del mapa conservan su audio nativo.
- **Archivos de implementación:**
  - `godot-table/dm_bridge.gd` (estado DM completo `/api/dm/state` y enrutador de comandos `/api/dm/command`)
  - `godot-table/dm_mobile.html` y `godot-table/dm_manifest.json` (interfaz móvil DM en 4 pestañas: Sonido, Clima/Reloj, Mesa/Escena/Proyector, Grupo/Combate/Solicitudes)
  - `godot-table/lan.gd`, `godot-table/table.gd`, `scripts/godot-table-relay.mjs`, `scripts/build-godot-table.mjs`
  - `prototypes/godot-shared/dm_style/appearance.gd` (+ sincronizar con `node scripts/build-godot-dm-style.mjs`)
  - `prototypes/godot-{retiro,pecio,campamentos}/scripts/{vtt_role_ui.gd,vtt_dm_hud.gd}` (conectar mezclador y SFX reales en `Sonido` de escritorio y coordinar con `RetreatWeatherAndAudio` / `CampAudioManager`)
  - `godot-table/test_table.gd` (ampliar pruebas de segundo QR, rechazo sin `dm_token` 401/403, relay, comandos de clima/audio/SFX/reloj/mesa)
- **Dependencias:** `node_modules/qrcode` (para contraste opcional), recursos de audio Stormwreck existentes y `STORMWRECK_AUDIO_CREDITS.md`.
- **Bloqueos:** P1 para promover a mesa habitual, falta probar la apertura por QR desde un móvil real en la Wi‑Fi de la mesa y escuchar el audio. P2 de validación técnica, quedan avisos de liberación de recursos al salir de Godot headless.
- **Último commit:** pendiente (cambios locales sin commit)
- **Fecha de actualización:** 2026-12-04
- **Siguiente paso:** Ejecutar el ensayo físico indicado en la [evidencia de mesa unificada](../../evidence/GODOT_UNIFIED_TABLE_20261128.md#consola-dm-remota-y-mezcla-de-audio--2026-12-04).

## Resultados del relevo

- Los dos QR se construyen en vivo. El QR público abre el mando de jugadores. El QR privado usa un fragmento que la página retira al cargar, guarda la clave en la sesión de esa pestaña y la envía en el encabezado de autorización. Regenerar la clave invalida el QR y las sesiones DM abiertas.
- El relay limita las rutas admitidas y los cuerpos de órdenes a 8192 bytes. Se comprobaron los rechazos 401/403 en ambas rutas DM y la ausencia de la clave en mandos, manifiesto, estado público y respuesta privada.
- Clima, reloj, mapa, solicitudes, combate y audio usan controladores nativos. Los comandos de escena llevan su identificador de versión para rechazar órdenes antiguas al cambiar de mapa. Viajes 2D usa su controlador propio. El flash puntual reutiliza Retiro, campamentos y Viajes 2D y muestra un rechazo donde el mapa carece de ese efecto.
- Se reconstruyó `runtime/godot-table-dm-review` con `--dm-review` y el puerto de ensayo `47937`. La mesa habitual, sus puertos y sus guardados quedaron fuera de la operación. El código de la candidata permanece local.
- Integración con relay **36/36** y estilo nativo **63/63** en cada uno de los tres prototipos. La prueba web con DOM simulado pasó en las cuatro pestañas y verificó la autorización y la limpieza del fragmento del QR. Resultados y pasos físicos en la evidencia enlazada.
