---
name: dungeons-animation
description: >-
  Crea, audita, convierte y verifica ciclos de animación 2D/HD-2D de personajes, PNJ,
  criaturas, cargas de habilidad y VFX en Dungeons. Úsala al ajustar fases, fotogramas,
  contactos de pies, orientación direccional o secuencias exportadas con FFmpeg.
---

# Dungeons — Animación 2D / HD-2D y Contactos

## Objetivo

Producir y validar ciclos de animación fluidos, direccionalmente coherentes y con apoyos de pies
estables para Godot 4.7.2, evitando artefactos, deslizamientos y saltos de escala.

## Fuentes de verdad obligatorias

- [docs/CHARACTER_ASSET_PIPELINE.md](../../../docs/CHARACTER_ASSET_PIPELINE.md)
- [docs/design/STORMWRECK_MOTION_MATRIX_20261118.md](../../../docs/design/STORMWRECK_MOTION_MATRIX_20261118.md)
- [docs/design/GODOT_SKILL_LOADING_20261114.md](../../../docs/design/GODOT_SKILL_LOADING_20261114.md)
- [prototypes/godot-shared/sprites/README.md](../../../prototypes/godot-shared/sprites/README.md)

## Herramientas recomendadas

- `scripts/audit-stormwreck-motion.mjs`, `scripts/audit-player-walks.py`, `scripts/measure-godot-loading-contacts.py`.
- `scripts/godot-tools/REVISAR-ANIMACIONES-GODOT.cmd` y `scripts/godot-tools/REVISAR-REPOSOS-STORMWRECK.cmd`.
- **FFmpeg 9.1 / ffprobe** para:
  - Extraer fotogramas (`ffmpeg -i input.mp4 frames/f_%02d.png`).
  - Montar sprite sheets (`ffmpeg -i frames/f_%02d.png -filter_complex "tile=4x2" -frames:v 1 sheet.png`).
  - Generar GIFs de revisión (`palettegen` + `paletteuse`).
  - Convertir clips de verificación a MP4 (`libx264`) o WebM (`libvpx-vp9`).
- **Blender 4.5.14 LTS + Blender MCP** (solo si se requieren referencias de movimiento o renders auxiliares temporales).

## Procedimiento

1. **Verificar contrato de fotogramas:** consultar [docs/CHARACTER_ASSET_PIPELINE.md](../../../docs/CHARACTER_ASSET_PIPELINE.md) (mínimo 8 fases en general; excepción Stormwreck fechada: mínimo 6 en locomoción con objetivo 8, y 1 pose fija en reposos sobre lecho cuando baste).
2. **Revisar dirección y pivote:** confirmar que las vistas (N, NE, E, SE, S, SO, O, NO) conservan altura, proporciones, fase y línea base de pies; distinguir espejo permitido frente a pose propia requerida.
3. **Medir contactos:** ejecutar scripts de contacto (`measure-godot-loading-contacts.py` o auditorías de marcha) antes de integrar.
4. **Inspección en movimiento:** revisar en el visor nativo fotograma a fotograma y a velocidad real (y, si aplica, exportar GIF/WebM con FFmpeg para la evidencia).
5. **Cargas de habilidad:** comprobar `prototypes/godot-retiro/loading/loading_stage.gd` y la identidad de personajes/parejas antes de dar por buena la carga.

## Restricciones

- No rediseñar la apariencia del personaje entre fotogramas.
- No aplicar shaders de viento/movimiento a mallas rígidas ni alterar escalas globales sin revisar todas las direcciones.
- Conservar fotogramas originales sin pérdida; documentar compresión WebP lossless vs PNG.

## Pruebas y criterios de aceptación

- `0` saltos bruscos de escala, flotación o deslizamiento evidente de pies.
- Fases completas según la matriz de movimiento vigente.
- Revisión nativa en Godot Forward+ y artefactos visuales comparables si hay cambios.
