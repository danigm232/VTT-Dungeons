---
name: dungeons-asset-discovery
description: >-
  Busca, evalúa y registra recursos gratuitos y de código abierto (música, SFX, VFX, shaders,
  texturas, modelos 3D, animaciones o plugins) para Dungeons antes de desarrollar desde cero.
  Úsala siempre que se necesite incorporar un nuevo activo o librería externa.
---

# Dungeons — Descubrimiento y Evaluación de Recursos

## Objetivo

Aplicar la regla de **no reinventar la rueda** siguiendo el orden *reutilizar → adaptar → combinar → desarrollar desde cero*, garantizando licencias limpias (prioridad CC0 / permisivas) y compatibilidad con Godot 4.7.2 Forward+.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md) (§3)
- [docs/governance/DUNGEONS_INSTRUCTIONS.md](../../../docs/governance/DUNGEONS_INSTRUCTIONS.md) (§IV)
- [docs/ASSET_SOURCES.md](../../../docs/ASSET_SOURCES.md)
- [LICENSES_AND_CREDITS.md](../../../LICENSES_AND_CREDITS.md)
- [docs/OPEN_SOURCE_REVIEW.md](../../../docs/OPEN_SOURCE_REVIEW.md)

## Herramientas recomendadas

- Búsqueda en repositorio (`prototypes/godot-shared/`, `godot-table/`, `engine/`, `scripts/`).
- **Blender MCP** (opcional: `search_assets` / `import_asset` únicamente con **Poly Haven CC0** y sin API keys de pago).
- **FFmpeg 9.1** para convertir audio a OGG Vorbis / WAV y verificar duración/códec con `ffprobe`.

## Procedimiento

1. **Buscar primero en el repositorio:** comprobar si ya existe un sistema, textura, audio, shader o script reutilizable.
2. **Revisar fuentes ya disponibles:** consultar [docs/ASSET_SOURCES.md](../../../docs/ASSET_SOURCES.md) (incluidos recursos privados autorizados del usuario).
3. **Investigar hasta 3 candidatos externos gratuitos:** Kenney, Poly Haven, ambientCG, OpenGameArt, Freesound, Pixabay, itch.io, Godot Asset Library, GitHub.
4. **Evaluar con los 10 criterios obligatorios** de `DUNGEONS_INSTRUCTIONS.md` §IV:
   calidad, licencia individual, seguridad/sin telemetría, compatibilidad con Godot 4.7.2 Forward+, rendimiento en MX350 (2 GB VRAM), mantenimiento, modularidad, dependencias transitivas, coste de adaptación y reutilización futura.
5. **Decidir y registrar:** anotar decisión (`ADOPT` / `ADAPT` / `STUDY` / `REJECT` / `GENERATE`) en [docs/OPEN_SOURCE_REVIEW.md](../../../docs/OPEN_SOURCE_REVIEW.md).
6. **Atribución obligatoria:** registrar autor, fuente, licencia, fecha, modificaciones y ruta en [LICENSES_AND_CREDITS.md](../../../LICENSES_AND_CREDITS.md).

## Restricciones

- No contratar servicios de pago ni usar activos con API keys comerciales.
- No descargar paquetes pesados sin comprobar el espacio en disco (`~12 GB` libres en `C:`).
- Nunca relicenciar ni redistribuir material privado/comercial ni capturas comerciales de referencia.

## Pruebas y criterios de aceptación

- Licencia individual comprobada y documentada en `LICENSES_AND_CREDITS.md`.
- Decisión registrada en `OPEN_SOURCE_REVIEW.md`.
- Activo probado en Godot o `ffprobe` sin errores ni dependencias innecesarias.
