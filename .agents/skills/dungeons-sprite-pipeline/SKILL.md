---
name: dungeons-sprite-pipeline
description: >-
  Gestiona la creación, validación, integración y promoción de sprites de jugadores, PNJ,
  criaturas, atlas, poses, overlays y equipamiento en Dungeons siguiendo el pipeline obligatorio.
  Úsala antes de modificar cualquier recurso visual de personajes o criaturas.
---

# Dungeons — Pipeline Obligatorio de Sprites y Personajes

## Objetivo

Garantizar la fidelidad visual de cada personaje (rasgos, proporciones, vestimenta, armas,
colores, silueta, escala, perspectiva y estilo) y validar técnicamente los atlas antes de
importarlos o promoverlos en Godot.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md) (§5)
- [docs/CHARACTER_ASSET_PIPELINE.md](../../../docs/CHARACTER_ASSET_PIPELINE.md)
- [docs/evidence/CHARACTER_MODULAR_20261116.md](../../../docs/evidence/CHARACTER_MODULAR_20261116.md)
- [docs/design/STORMWRECK_MOTION_MATRIX_20261118.md](../../../docs/design/STORMWRECK_MOTION_MATRIX_20261118.md)
- [prototypes/godot-shared/sprites/README.md](../../../prototypes/godot-shared/sprites/README.md)

## Herramientas recomendadas

- `scripts/character-pipeline.mjs` (consulta, definición y `validate`).
- `scripts/audit-character-repository.mjs` y `scripts/test-character-pipeline.mjs`.
- `scripts/install-character-sprites.mjs` y `scripts/review-character-sprites.ps1`.
- `scripts/sprite_alpha_components.py` y `scripts/audit-facing-atlases.py`.
- **FFmpeg 9.1** para extracción de fotogramas, montaje de sprite sheets y optimización de previsualizaciones.
- **Godot MCP** para inspección de proyectos y `get_uid` / `update_project_uids` (Godot 4.4+).

## Procedimiento

1. **Localizar originales:** antes de crear o editar cualquier variante, localizar y usar directamente las imágenes originales del mismo personaje. Si faltan referencias, detenerse y comunicarlo.
2. **Consultar y reutilizar:** ejecutar búsquedas con `scripts/character-pipeline.mjs` y revisar `prototypes/godot-shared/characters/` y `sprites/` para evitar duplicados.
3. **Definición y anatomía:** crear o actualizar la definición del personaje conservando los archivos originales intactos.
4. **Reglas de reemplazo:** nunca superponer equipo nuevo sobre equipo pintado sin máscara de reemplazo declarada.
5. **Validación técnica:** ejecutar `validate` con `scripts/character-pipeline.mjs` y `scripts/audit-character-repository.mjs`. Cualquier error bloqueante impide la importación/promoción.
6. **Revisión visual nativa:** abrir el taller/inspector nativo (`scripts/godot-tools/ABRIR_TALLER_PERSONAJES.cmd` o `scripts/review-character-sprites.ps1`) y comprobar escala, pivote, apoyos y coherencia en todas las direcciones.
7. **Registro:** documentar compatibilidades, excepciones fechadas, ahorro WebP frente a PNG y hashes en la evidencia correspondiente.

## Restricciones

- Prohibido rediseñar personajes existentes sin autorización explícita.
- No promover recursos con errores bloqueantes ni declarar terminada infraestructura no ejecutada.
- Proteger originales, referencias y `.uid` de Godot.
- No iniciar producción de ropa/armadura nueva aplazada salvo instrucción explícita.

## Pruebas y criterios de aceptación

- `node scripts/test-character-pipeline.mjs` y validación `validate` en verde (`0` errores bloqueantes).
- Inspección visual completada en inspector nativo sobre las vistas afectadas.
- Verificación de apoyos, alfa limpio y escala coherente entre animaciones y variantes.
