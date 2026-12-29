---
name: dungeons-shader-vfx
description: >-
  Diseña, implementa, optimiza y valida shaders (.gdshader), materiales PBR, efectos
  de iluminación, partículas (GPUParticles3D/2D), agua, niebla atmosférica y VFX en
  Godot 4.7.2 Forward+ (GeForce MX350 · 2 GB VRAM). Úsala al ejecutar mejoras gráficas
  técnicas en escenarios, habilidades, clima o postprocesado de Dungeons.
---

# Dungeons — Shaders, Materiales y VFX

## Objetivo

Ejecutar mejoras gráficas técnicas en Godot `4.7.2 Forward+` con estética HD-2D / 2.5D,
priorizando legibilidad, coherencia tonal y bajo coste en **GeForce MX350 (2 GB VRAM)**.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md) (§3–§4, §9)
- [docs/design/VISUAL_ART_DIRECTION.md](../../../docs/design/VISUAL_ART_DIRECTION.md)
- [docs/governance/PERFORMANCE_PROFILING_GUIDE.md](../../../docs/governance/PERFORMANCE_PROFILING_GUIDE.md)

## Herramientas recomendadas

- **Godot `4.7.2` + Godot MCP** para edición, compilación y pruebas en Forward+.
- **Context7 MCP** para consultar APIs exactas de shaders/render en Godot 4.7.
- **RenderDoc `v1.47`** bajo demanda para detectar overdraw, coste de fragment shaders o draw calls.
- **dungeons-performance** (medir antes y después) y **dungeons-visual-comparison** (`Antes / Después`).

## Procedimiento

1. **Reutilizar primero:** buscar shaders y materiales existentes en `prototypes/godot-shared/` y el mapa actual antes de crear uno nuevo.
2. **Línea base:** registrar FPS, frame time, draw calls y captura `Antes` con cámara/hora/clima fijos.
3. **Implementar muestra acotada:** aplicar el cambio primero en un único objeto o zona representativa (ej. altar, antorcha o pared del templo).
4. **Control técnico Forward+ / MX350:**
   - Evitar lecturas innecesarias de `SCREEN_TEXTURE` / `DEPTH_TEXTURE` en múltiples capas superpuestas.
   - Limitar `GPUParticles3D` y transparencias grandes con alto overdraw.
   - Unificar `roughness`, `metallic`, normales y temperatura de color con la familia de materiales existente.
5. **Verificar sin errores:** comprobar en `get_debug_output` que no hay errores ni avisos de compilación de shader.
6. **Comparar y medir:** validar resultado con `dungeons-visual-comparison` y delta de rendimiento con `dungeons-performance`.

## Restricciones

- No introducir efectos que reduzcan la legibilidad de sprites 2D, siluetas o interfaz.
- No descargar librerías externas sin revisar licencia (`dungeons-asset-discovery`).
- No modificar geometría jugable, colisiones ni navegación al ajustar materiales o VFX.
- ComfyUI local está descartado en este equipo.

## Pruebas y criterios de aceptación

- `0` errores de shader/script en Godot `4.7.2 Forward+`.
- Capturas `Antes / Después` equivalentes con SHA-256.
- Rendimiento medido en condiciones iguales sin regresión relevante en MX350.
