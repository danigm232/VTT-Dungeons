---
name: dungeons-level-design
description: >-
  Mejora la composición visual, construcción artística, siluetas, encuadre, puntos de
  interés (POI), narrativa ambiental, colocación de props y vegetación de escenarios 3D
  y 2D en Dungeons sin romper colisiones, navegación ni identidad del mapa. Úsala al
  vestir, equilibrar o refinar una zona como el templo del Retiro del Dragón.
---

# Dungeons — Composición y Diseño Artístico de Escenarios

## Objetivo

Elevar la calidad de composición, atmósfera y lectura espacial de cada mapa de Dungeons
conservando intactas su distribución, escala, jugabilidad, navegación y narrativa aprobada.

## Fuentes de verdad obligatorias

- [AGENTS.md](../../../AGENTS.md) (§4)
- [docs/design/VISUAL_ART_DIRECTION.md](../../../docs/design/VISUAL_ART_DIRECTION.md)
- [docs/VISUAL_ROADMAP.md](../../../docs/VISUAL_ROADMAP.md)
- [docs/audits/VISUAL_GAP_AUDIT_20261101.md](../../../docs/audits/VISUAL_GAP_AUDIT_20261101.md)

## Herramientas recomendadas

- **Godot `4.7.2` + Godot MCP** para inspeccionar nodos, apoyos, colisiones y cámaras reales.
- **Blender `4.5.10 LTS` + Blender MCP** (si se ajustan o exportan props `.glb`).
- **dungeons-asset-discovery** antes de crear props nuevos desde cero.
- **dungeons-visual-audit** y **dungeons-visual-comparison** para validar cada pasada.

## Procedimiento

1. **Estudiar la zona vigente:** identificar POI principal, líneas guía de cámara, rutas transitables (`WalkableGrid`/colisiones), apoyos físicos y recortes de techo/muros.
2. **Muestra piloto:** intervenir primero una sola zona focal (ej. entrada/altar del templo) antes de extender cambios al resto del mapa.
3. **Capas de composición HD-2D:**
   - **Macro (arquitectura/silueta):** enmarcar el POI sin tapar personajes ni cámara en ángulo oblicuo/cenital.
   - **Meso (narrativa ambiental):** agrupar props en clústeres lógicos (velas, ofrendas, escombros, estandartes, raíces) evitando distribución uniforme o artificial.
   - **Micro (anclaje):** verificar contacto exacto con el suelo (sin objetos flotando ni atravesando muros), escala coherente respecto a los sprites 2D y variación sutil de rotación/escala.
4. **Legibilidad jugable:** dejar despejados accesos, escaleras, puertas, zonas de combate y siluetas de jugadores/PNJ.
5. **Reutilización y rendimiento:** usar `MultiMesh`/mallas compartidas cuando sea posible y vigilar draw calls y VRAM (**2 GB MX350**).

## Restricciones

- No reconstruir el escenario desde cero ni volver a versiones antiguas del mapa.
- No romper `WalkableGrid`, colisiones, spawns, triggers narrativos ni archivos `.uid` de Godot.
- No tapar información del DM/jugadores ni bloquear la vista del proyector.

## Pruebas y criterios de aceptación

- Ningún prop flotando, atravesando geometría ni bloqueando pasos/escaleras.
- Pruebas de navegación/escena afectadas en verde (`dungeons-godot-testing`).
- Comparativa interactiva `Antes / Después` (`dungeons-visual-comparison`) con cámara y estado idénticos.
