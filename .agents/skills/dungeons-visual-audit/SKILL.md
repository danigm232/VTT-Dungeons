---
name: dungeons-visual-audit
description: >-
  Audita calidad visual, materiales, iluminación, escala, composición y coherencia
  estética HD-2D / 2.5D de cualquier mapa o interfaz de Dungeons en Godot 4.7.2 Forward+.
  Úsala al revisar escenas, detectar defectos visuales (VA-01–VA-18), evaluar capturas o
  proponer mejoras artísticas sin reconstruir el escenario.
---

# Dungeons — Auditoría Visual HD-2D / 2.5D

## Objetivo

Evaluar de forma técnica y artística escenas, materiales, iluminación, vegetación, mobiliario,
agua, personajes e interfaces de Dungeons respetando la identidad retro RPG HD-2D y el mapa vigente.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md)
- [docs/design/VISUAL_ART_DIRECTION.md](../../../docs/design/VISUAL_ART_DIRECTION.md)
- [docs/VISUAL_ROADMAP.md](../../../docs/VISUAL_ROADMAP.md)
- [docs/design/VISUAL_REFERENCE_LIBRARY.md](../../../docs/design/VISUAL_REFERENCE_LIBRARY.md)
- [docs/audits/VISUAL_GAP_AUDIT_20261101.md](../../../docs/audits/VISUAL_GAP_AUDIT_20261101.md)

## Herramientas recomendadas

- **Godot MCP** (`get_project_info`, `run_project`, `get_debug_output`) para inspección y ejecución no destructiva.
- **RenderDoc** (ver [docs/governance/PERFORMANCE_PROFILING_GUIDE.md](../../../docs/governance/PERFORMANCE_PROFILING_GUIDE.md)) para inspeccionar passes, overdraw y shaders en Vulkan Forward+.
- **Playwright MCP / Chrome DevTools** para interfaces web y mandos móviles (`godot-table/mobile.html`, `dm_mobile.html`).
- **Dungeons Review** (`node scripts/dungeons-review.mjs list`) para notas visuales de la mesa.

## Procedimiento

1. **Contexto previo:** leer rama, `git status` y la ficha local de la campaña (`Retiro`, `Pecio`, `Campamentos` o `Viajes 2D`).
2. **Referentes oficiales:** contrastar con *Octopath Traveler I y II*, *Triangle Strategy*, *Divinity: Original Sin 2*, *Pillars of Eternity I y II* y *Baldur's Gate 3*, más las referencias aprobadas locales.
3. **Auditoría por categorías (`VA-01–VA-18`) y criterios avanzados HD-2D:**
   - **Iluminación:** direccionalidad clara de luz clave vs relleno, temperatura coherente por hora (día, atardecer, noche), faroles/antorchas locales con caída creíble y exposición sin quemar altas luces ni empastar sombras.
   - **Materiales:** familia PBR coherente (roughness, specular, albedo y normales), variación anti-tiling y lectura limpia a distancia de mesa/cámara oblicua.
   - **Sombras:** sombras de contacto en pies, pilares y props, bias correcto (sin *shadow acne* ni *peter-panning*) y longitud/dirección coherente con la fuente de luz.
   - **Composición:** jerarquía figura-fondo clara, siluetas legibles, foco en el punto de interés (POI) y equilibrio visual sin ruido en bordes ni obstrucciones de cámara.
   - **Profundidad:** separación nítida de primer plano, plano medio y fondo, niebla atmosférica sutil y desenfoque de profundidad moderado que nunca borre sprites ni interfaz.
   - **Shaders y VFX:** integración cromática con la paleta del mapa, animación suave, sin artefactos/parpadeos y bajo overdraw en Vulkan Forward+.
   - **Coherencia artística:** unidad estilística entre geometría 3D, sprites 2D, vegetación, mobiliario y UI; apoyos físicos, colisiones y recortes de techo/muros intactos.
   - **Presupuesto de rendimiento:** verificar que las mejoras no degraden FPS, frame time, draw calls ni superen el margen de **2 GB VRAM** de la GeForce MX350.
4. **Registro por ID:** documentar cada hallazgo con ID de objeto/material, archivo propietario, valor actual, cambio candidato, VA/referencia asociada, prioridad (**P0–P3**) y criterio de aceptación.
5. **Muestra previa:** validar el cambio en una sola zona representativa antes de extenderlo.
6. **Comparativa:** si hay cambios, delegar el informe Antes/Después a la skill `dungeons-visual-comparison`.

## Restricciones

- No reconstruir el mapa ni volver a versiones antiguas.
- No reabrir fases cerradas ni alterar navegación, colisiones o narrativa sin autorización.
- Las capturas comerciales son solo material de estudio atribuido, nunca recursos del juego.
- Separar explícitamente: *construido*, *verificado técnicamente*, *revisado visualmente*, *aceptado por el usuario* y *probado físicamente*.

## Pruebas y criterios de aceptación

- Capturas en la misma cámara, resolución y estado comparable en Godot 4.7.2 Forward+.
- Sin errores nuevos de script ni de shader en `get_debug_output`.
- Hallazgos priorizados (**P0–P3**) y trazabilidad completa por ID y archivo propietario.
