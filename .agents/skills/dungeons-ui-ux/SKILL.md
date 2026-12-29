---
name: dungeons-ui-ux
description: >-
  Diseña, audita, pule y verifica interfaces UI/UX en Godot 4.7.2 (mesa DM, jugador,
  proyector, Dungeons Review, HUD de viaje 2D) y mandos web/móvil de Dungeons. Úsala
  al corregir desbordamientos, jerarquía visual, legibilidad, contraste, focus/input,
  layout responsive (portrait/landscape) o interacción táctil/teclado.
---

# Dungeons — UI/UX (Godot + Web/Móvil)

## Objetivo

Garantizar interfaces claras, medieval-elegantes, legibles y responsivas en **Godot `4.7.2`**
y en los **mandos web/móvil**, respetando la paleta, iconografía y autoridad de rol (DM / Jugador / Proyector).

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md) (§1, §4, §9)
- [docs/design/VISUAL_ART_DIRECTION.md](../../../docs/design/VISUAL_ART_DIRECTION.md)
- [docs/DUNGEONS_REVIEW.md](../../../docs/DUNGEONS_REVIEW.md) (si afecta a Review)

## Herramientas recomendadas

- **Godot `4.7.2` + Godot MCP** para inspeccionar `Control`, anchors, contenedores y capturas a varias resoluciones.
- **Playwright MCP** para pruebas de interfaz web/móvil (`portrait`/`landscape`, táctil, WebSocket/DOM).
- **Chrome DevTools skills** solo para profiling web/LCP/accesibilidad si procede.
- **dungeons-visual-comparison** para informes `Antes / Después`.

## Procedimiento

1. **Auditar componentes reutilizables:** localizar estilos/temas compartidos (ej. `vtt_ui_theme.gd`) antes de duplicar controles o StyleBox.
2. **Layout y cero recortes:** revisar anchors, `Container`, `size_flags`, `clip_text`, scroll interno, `FOCUS_NONE` en botones de HUD y separación respecto a bordes/barras.
3. **Jerarquía y legibilidad:**
   - Diferenciar claramente acciones principales, secundarias, activas y destructivas.
   - Asegurar contraste suficiente y tipografía legible en desktop y móvil.
   - En móvil: `100dvh`, `overflow: hidden`, `touch-action: none` en joystick, barra inferior opaca con `env(safe-area-inset-bottom)`.
4. **Autoridad de mesa y estados:** no exponer información privada del DM a Jugador/Proyector; guardar preferencias de paneles sin perder estado al plegar/desplegar.
5. **Validación multirresolución:** comprobar visualmente en Godot `1280×720`, `1366×768`, `1920×1080` y `2560×1440` (y móvil `portrait` + `landscape` cuando sea web).

## Restricciones

- No rediseñar la identidad visual aprobada ni romper mecánicas o eventos de red/WebSocket.
- No añadir dependencias UI externas pesadas sin justificación y revisión de licencia.

## Pruebas y criterios de aceptación

- `0` textos/botones cortados o solapados en todas las resoluciones comprobadas.
- Capturas `Antes / Después` equivalentes con SHA-256 (`dungeons-visual-comparison`).
- Sin errores de consola ni pérdida de foco de cámara/teclado en juego.
